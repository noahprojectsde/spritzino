-- Durchspielen der Server-Logik: Profile, Plausibilitätsprüfung, RLS, Ranglisten,
-- Gruppen mit Alias, Live-Funktionen, Prost und Konto löschen.
-- Läuft als Superuser; Nutzerwechsel über set_config + set role.
\set ON_ERROR_STOP 1

insert into auth.users (id) values
  ('00000000-0000-0000-0000-00000000000a'),
  ('00000000-0000-0000-0000-00000000000b'),
  ('00000000-0000-0000-0000-00000000000c');

create or replace function pg_temp.as_user(uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid, false);
end $$;

-- erwartet einen Fehler mit bestimmtem Text
create or replace function pg_temp.expect_error(stmt text, expected text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when others then
    if sqlerrm not like '%' || expected || '%' then
      raise exception 'Erwartet "%", bekommen "%"', expected, sqlerrm;
    end if;
    return;
  end;
  raise exception 'Erwarteter Fehler "%" blieb aus: %', expected, stmt;
end $$;

-- ---------------------------------------------------------------- Alice
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
set role authenticated;

insert into profiles (id, username) values ('00000000-0000-0000-0000-00000000000a', 'alice');
select pg_temp.expect_error(
  $q$insert into profiles (id, username) values ('00000000-0000-0000-0000-00000000000b', 'mallory')$q$,
  'row-level security');

insert into drinks (id, drunk_at, spritz_day)
  values (gen_random_uuid(), now() - interval '2 minutes', (now() at time zone 'UTC')::date);
insert into drinks (id, drunk_at, spritz_day)
  values (gen_random_uuid(), now() - interval '1 minute', (now() at time zone 'UTC')::date);
-- dritter Spritz innerhalb von 5 Minuten -> abgelehnt
select pg_temp.expect_error(
  $q$insert into drinks (id, drunk_at, spritz_day) values (gen_random_uuid(), now(), (now() at time zone 'UTC')::date)$q$,
  'SPRITZ_RATE_LIMIT');
select pg_temp.expect_error(
  $q$insert into drinks (id, drunk_at, spritz_day) values (gen_random_uuid(), now() - interval '4 days', ((now() - interval '4 days') at time zone 'UTC')::date)$q$,
  'SPRITZ_TOO_OLD');
select pg_temp.expect_error(
  $q$insert into drinks (id, drunk_at, spritz_day) values (gen_random_uuid(), now() + interval '1 hour', (now() at time zone 'UTC')::date)$q$,
  'SPRITZ_FUTURE');
-- Nachtrag von gestern ist erlaubt
insert into drinks (id, drunk_at, spritz_day)
  values (gen_random_uuid(), now() - interval '1 day', ((now() - interval '1 day') at time zone 'UTC')::date);

do $$ declare g record; begin
  select * into g from create_group('Spritz-Crew');
  if length(g.invite_code) <> 6 then raise exception 'Einladungscode hat falsche Länge'; end if;
  perform set_config('test.code', g.invite_code, false);
  perform set_config('test.group', g.id::text, false);
end $$;
select set_group_alias(current_setting('test.group')::uuid, 'Spritz-Queen');

-- ---------------------------------------------------------------- Bob
reset role;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
set role authenticated;

select pg_temp.expect_error($q$select join_group('XXXXXX')$q$, 'NO_PROFILE');
insert into profiles (id, username) values ('00000000-0000-0000-0000-00000000000b', 'bob');
select pg_temp.expect_error($q$select join_group('XXXXXX')$q$, 'INVALID_CODE');
select join_group(lower(current_setting('test.code')));
insert into drinks (id, drunk_at, spritz_day)
  values (gen_random_uuid(), now() - interval '10 minutes', (now() at time zone 'UTC')::date);

do $$ declare n int; begin
  -- RLS: Bob sieht nur seine eigenen Einträge
  select count(*) into n from drinks;
  if n <> 1 then raise exception 'RLS drinks: Bob sieht % statt 1 Einträge', n; end if;
  select count(*) into n from group_members;
  if n <> 2 then raise exception 'group_members: % statt 2', n; end if;
  select count(*) into n from profiles;
  if n <> 1 then raise exception 'RLS profiles: Bob sieht % Profile', n; end if;
end $$;

do $$ declare r record; n int := 0; begin
  for r in select * from group_leaderboard(current_setting('test.group')::uuid, extract(year from now())::int) loop
    n := n + 1;
    if r.username = 'alice' and (r.alias is distinct from 'Spritz-Queen' or r.total <> 3 or r.rank <> 1 or not r.drinking_now) then
      raise exception 'Gruppen-Rangliste Alice falsch: %', r;
    end if;
    if r.username = 'bob' and (r.total <> 1 or not r.is_me) then
      raise exception 'Gruppen-Rangliste Bob falsch: %', r;
    end if;
  end loop;
  if n <> 2 then raise exception 'Gruppen-Rangliste: % statt 2 Zeilen', n; end if;
end $$;

do $$ declare n bigint; begin
  select count(*) into n from leaderboard_global(extract(year from now())::int, 100);
  if n <> 2 then raise exception 'Globale Rangliste: % statt 2', n; end if;
  select drinking_now_count() into n;
  -- Bob selbst zählt nicht mit, nur Alice
  if n <> 1 then raise exception 'drinking_now_count: % statt 1', n; end if;
  select count(*) into n from friends_drinking_now() where display_name = 'Spritz-Queen';
  if n <> 1 then raise exception 'friends_drinking_now findet Alias nicht'; end if;
  if username_available('ALICE') then raise exception 'username_available ignoriert Groß/Klein'; end if;
  if not username_available('charlie') then raise exception 'username_available: charlie sollte frei sein'; end if;
end $$;

select send_cheers('00000000-0000-0000-0000-00000000000a');
select pg_temp.expect_error($q$select send_cheers('00000000-0000-0000-0000-00000000000a')$q$, 'CHEERS_RATE_LIMIT');
select pg_temp.expect_error($q$select send_cheers('00000000-0000-0000-0000-00000000000c')$q$, 'NOT_FRIENDS');
select pg_temp.expect_error($q$select regenerate_invite_code(current_setting('test.group')::uuid)$q$, 'NOT_OWNER');

-- ---------------------------------------------------------------- Alice: Prost empfangen, Gruppe verlassen
reset role;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
set role authenticated;

do $$ declare n int; begin
  select count(*) into n from recent_cheers(now() - interval '1 hour') where from_name = 'bob';
  if n <> 1 then raise exception 'recent_cheers: % statt 1', n; end if;
  -- Alice ist ausgeblendet aus globaler Rangliste, sieht sich aber selbst
  update profiles set show_in_global = false where id = auth.uid();
end $$;
select regenerate_invite_code(current_setting('test.group')::uuid);
select leave_group(current_setting('test.group')::uuid);

-- ---------------------------------------------------------------- Bob: Owner geerbt, Konto löschen
reset role;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
set role authenticated;

do $$ declare r record; n bigint; begin
  select * into r from my_groups();
  if not r.is_owner or r.member_count <> 1 then raise exception 'Owner-Übergabe fehlgeschlagen: %', r; end if;
  select count(*) into n from leaderboard_global(null, 100) where username = 'alice';
  if n <> 0 then raise exception 'show_in_global=false wird ignoriert'; end if;
end $$;
select delete_my_account();

reset role;
do $$ declare n int; begin
  select count(*) into n from auth.users where id = '00000000-0000-0000-0000-00000000000b';
  if n <> 0 then raise exception 'Konto nicht gelöscht'; end if;
  select count(*) into n from public.drinks where user_id = '00000000-0000-0000-0000-00000000000b';
  if n <> 0 then raise exception 'Drinks nicht mitgelöscht'; end if;
  select count(*) into n from public.groups;
  if n <> 0 then raise exception 'Leere Gruppe nicht entfernt'; end if;
end $$;

\echo 'Alle Datenbank-Tests bestanden ✔'
