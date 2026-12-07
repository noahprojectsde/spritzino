-- Spritzino – Supabase-Schema
-- Im Supabase-Dashboard unter "SQL Editor" komplett ausführen (oder per `supabase db push`).
-- Grundsatz: Clients sehen nur ihre eigenen Rohdaten. Ranglisten, Gruppen und
-- Live-Zähler laufen ausschließlich über SECURITY-DEFINER-Funktionen, die nur
-- aggregierte Daten herausgeben.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- Profile
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id              uuid primary key references auth.users(id) on delete cascade,
  username        text not null
                  check (char_length(username) between 3 and 20
                         and username ~ '^[A-Za-z0-9_.ÄÖÜäöüß-]+$'),
  show_in_global  boolean not null default true,
  notify_cheers   boolean not null default true,
  fcm_token       text,
  created_at      timestamptz not null default now()
);
create unique index if not exists profiles_username_lower_idx on public.profiles (lower(username));

alter table public.profiles enable row level security;
drop policy if exists "profiles: own read" on public.profiles;
create policy "profiles: own read"   on public.profiles for select using (auth.uid() = id);
drop policy if exists "profiles: own insert" on public.profiles;
create policy "profiles: own insert" on public.profiles for insert with check (auth.uid() = id);
drop policy if exists "profiles: own update" on public.profiles;
create policy "profiles: own update" on public.profiles for update using (auth.uid() = id) with check (auth.uid() = id);

-- ---------------------------------------------------------------------------
-- Drinks (ein Eintrag pro Spritz)
-- spritz_day = logischer Tag laut Client (Tagesgrenze z. B. 5 Uhr, lokale Zeitzone)
-- ---------------------------------------------------------------------------
create table if not exists public.drinks (
  id          uuid primary key,
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  drunk_at    timestamptz not null,
  spritz_day  date not null,
  created_at  timestamptz not null default now()
);
create index if not exists drinks_user_day_idx on public.drinks (user_id, spritz_day);
create index if not exists drinks_user_time_idx on public.drinks (user_id, drunk_at);
create index if not exists drinks_time_idx on public.drinks (drunk_at);

alter table public.drinks enable row level security;
drop policy if exists "drinks: own read" on public.drinks;
create policy "drinks: own read"   on public.drinks for select using (auth.uid() = user_id);
drop policy if exists "drinks: own insert" on public.drinks;
create policy "drinks: own insert" on public.drinks for insert with check (auth.uid() = user_id);
drop policy if exists "drinks: own delete" on public.drinks;
create policy "drinks: own delete" on public.drinks for delete using (auth.uid() = user_id);

-- Plausibilitätsprüfung
create or replace function public.drinks_validate()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  near_count int;
  recent_inserts int;
begin
  new.user_id := auth.uid();
  new.created_at := now();

  if new.drunk_at > now() + interval '5 minutes' then
    raise exception 'SPRITZ_FUTURE' using errcode = 'P0001';
  end if;
  -- Nachträge nur bis 3 Tage zurück
  if new.drunk_at < now() - interval '3 days' then
    raise exception 'SPRITZ_TOO_OLD' using errcode = 'P0001';
  end if;
  if abs(new.spritz_day - (new.drunk_at at time zone 'UTC')::date) > 1 then
    raise exception 'SPRITZ_BAD_DAY' using errcode = 'P0001';
  end if;
  -- max. 2 Spritz pro 5 Minuten (gleiche Regel wie in der App)
  select count(*) into near_count from public.drinks
   where user_id = new.user_id
     and drunk_at > new.drunk_at - interval '5 minutes'
     and drunk_at < new.drunk_at + interval '5 minutes';
  if near_count >= 2 then
    raise exception 'SPRITZ_RATE_LIMIT' using errcode = 'P0001';
  end if;
  -- Spam-Schutz für Massen-Uploads
  select count(*) into recent_inserts from public.drinks
   where user_id = new.user_id and created_at > now() - interval '1 minute';
  if recent_inserts >= 30 then
    raise exception 'SPRITZ_SPAM' using errcode = 'P0001';
  end if;
  return new;
end $$;

drop trigger if exists drinks_validate_trg on public.drinks;
create trigger drinks_validate_trg before insert on public.drinks
  for each row execute function public.drinks_validate();

-- ---------------------------------------------------------------------------
-- Gruppen
-- ---------------------------------------------------------------------------
create table if not exists public.groups (
  id           uuid primary key default gen_random_uuid(),
  name         text not null check (char_length(btrim(name)) between 1 and 40),
  invite_code  text not null unique,
  owner_id     uuid references auth.users(id) on delete set null,
  created_at   timestamptz not null default now()
);

create table if not exists public.group_members (
  group_id   uuid not null references public.groups(id) on delete cascade,
  user_id    uuid not null references auth.users(id) on delete cascade,
  alias      text check (alias is null or char_length(btrim(alias)) between 1 and 24),
  joined_at  timestamptz not null default now(),
  primary key (group_id, user_id)
);
create index if not exists group_members_user_idx on public.group_members (user_id);

create or replace function public.is_group_member(p_group uuid)
returns boolean language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.group_members where group_id = p_group and user_id = auth.uid());
$$;

alter table public.groups enable row level security;
alter table public.group_members enable row level security;
drop policy if exists "groups: member read" on public.groups;
create policy "groups: member read" on public.groups for select using (public.is_group_member(id));
drop policy if exists "group_members: member read" on public.group_members;
create policy "group_members: member read" on public.group_members for select using (public.is_group_member(group_id));
-- Schreiben ausschließlich über die RPCs unten.

create or replace function public.gen_invite_code()
returns text language plpgsql as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  code text;
begin
  loop
    code := '';
    for i in 1..6 loop
      code := code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    exit when not exists (select 1 from public.groups where invite_code = code);
  end loop;
  return code;
end $$;

create or replace function public.create_group(p_name text)
returns public.groups language plpgsql security definer set search_path = public as $$
declare g public.groups;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  if not exists (select 1 from public.profiles where id = auth.uid()) then
    raise exception 'NO_PROFILE';
  end if;
  if (select count(*) from public.group_members where user_id = auth.uid()) >= 20 then
    raise exception 'TOO_MANY_GROUPS';
  end if;
  insert into public.groups (name, invite_code, owner_id)
    values (btrim(p_name), public.gen_invite_code(), auth.uid())
    returning * into g;
  insert into public.group_members (group_id, user_id) values (g.id, auth.uid());
  return g;
end $$;

create or replace function public.join_group(p_code text)
returns uuid language plpgsql security definer set search_path = public as $$
declare gid uuid;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  if not exists (select 1 from public.profiles where id = auth.uid()) then
    raise exception 'NO_PROFILE';
  end if;
  select id into gid from public.groups where invite_code = upper(btrim(p_code));
  if gid is null then raise exception 'INVALID_CODE'; end if;
  if exists (select 1 from public.group_members where group_id = gid and user_id = auth.uid()) then
    return gid;
  end if;
  if (select count(*) from public.group_members where group_id = gid) >= 50 then
    raise exception 'GROUP_FULL';
  end if;
  if (select count(*) from public.group_members where user_id = auth.uid()) >= 20 then
    raise exception 'TOO_MANY_GROUPS';
  end if;
  insert into public.group_members (group_id, user_id) values (gid, auth.uid());
  return gid;
end $$;

create or replace function public.leave_group(p_group uuid)
returns void language plpgsql security definer set search_path = public as $$
declare next_owner uuid;
begin
  delete from public.group_members where group_id = p_group and user_id = auth.uid();
  if not exists (select 1 from public.group_members where group_id = p_group) then
    delete from public.groups where id = p_group;
  elsif (select owner_id from public.groups where id = p_group) = auth.uid() then
    select user_id into next_owner from public.group_members
      where group_id = p_group order by joined_at limit 1;
    update public.groups set owner_id = next_owner where id = p_group;
  end if;
end $$;

create or replace function public.set_group_alias(p_group uuid, p_alias text)
returns void language plpgsql security definer set search_path = public as $$
begin
  update public.group_members
     set alias = nullif(btrim(coalesce(p_alias, '')), '')
   where group_id = p_group and user_id = auth.uid();
end $$;

create or replace function public.rename_group(p_group uuid, p_name text)
returns void language plpgsql security definer set search_path = public as $$
begin
  update public.groups set name = btrim(p_name)
   where id = p_group and owner_id = auth.uid();
end $$;

create or replace function public.regenerate_invite_code(p_group uuid)
returns text language plpgsql security definer set search_path = public as $$
declare code text;
begin
  if (select owner_id from public.groups where id = p_group) is distinct from auth.uid() then
    raise exception 'NOT_OWNER';
  end if;
  code := public.gen_invite_code();
  update public.groups set invite_code = code where id = p_group;
  return code;
end $$;

create or replace function public.my_groups()
returns table (id uuid, name text, invite_code text, member_count bigint, is_owner boolean, my_alias text)
language sql security definer stable set search_path = public as $$
  select g.id, g.name, g.invite_code,
         (select count(*) from public.group_members m2 where m2.group_id = g.id),
         g.owner_id = auth.uid(),
         m.alias
    from public.groups g
    join public.group_members m on m.group_id = g.id and m.user_id = auth.uid()
   order by g.created_at;
$$;

-- ---------------------------------------------------------------------------
-- Ranglisten & Live-Daten
-- ---------------------------------------------------------------------------
create or replace function public.leaderboard_global(p_year int default null, p_limit int default 100)
returns table (rank bigint, username text, total bigint, is_me boolean)
language sql security definer stable set search_path = public as $$
  with t as (
    select d.user_id, count(*) as total
      from public.drinks d
      join public.profiles p on p.id = d.user_id
     where (p.show_in_global or d.user_id = auth.uid())
       and (p_year is null or extract(year from d.spritz_day)::int = p_year)
     group by d.user_id
  ), r as (
    select user_id, total, rank() over (order by total desc) as rk from t
  )
  select r.rk, p.username, r.total, r.user_id = auth.uid()
    from r join public.profiles p on p.id = r.user_id
   where r.rk <= least(greatest(p_limit, 1), 500) or r.user_id = auth.uid()
   order by r.rk, p.username;
$$;

create or replace function public.group_leaderboard(p_group uuid, p_year int default null)
returns table (rank bigint, user_id uuid, username text, alias text, total bigint,
               last_drink_at timestamptz, drinking_now boolean, is_me boolean)
language plpgsql security definer stable set search_path = public as $$
#variable_conflict use_column
begin
  if not public.is_group_member(p_group) then raise exception 'NOT_MEMBER'; end if;
  return query
  with t as (
    select m.user_id, m.alias,
           count(d.id) filter (where p_year is null or extract(year from d.spritz_day)::int = p_year) as total,
           max(d.drunk_at) as last_at
      from public.group_members m
      left join public.drinks d on d.user_id = m.user_id
     where m.group_id = p_group
     group by m.user_id, m.alias
  )
  select rank() over (order by t.total desc), t.user_id, p.username, t.alias, t.total,
         t.last_at, coalesce(t.last_at > now() - interval '60 minutes', false),
         t.user_id = auth.uid()
    from t join public.profiles p on p.id = t.user_id
   order by 1, p.username;
end $$;

-- Wie viele Leute haben in den letzten 60 Minuten einen Spritz eingetragen?
create or replace function public.drinking_now_count()
returns bigint language sql security definer stable set search_path = public as $$
  -- ohne den Aufrufer selbst: „Gerade trinken X andere“
  select count(distinct user_id) from public.drinks
   where drunk_at > now() - interval '60 minutes'
     and user_id is distinct from auth.uid();
$$;

-- Gruppenmitglieder (aller meiner Gruppen), die gerade trinken
create or replace function public.friends_drinking_now()
returns table (user_id uuid, display_name text, last_drink_at timestamptz)
language sql security definer stable set search_path = public as $$
  with mates as (
    select distinct on (m2.user_id) m2.user_id, coalesce(m2.alias, p.username) as display_name
      from public.group_members m1
      join public.group_members m2 on m2.group_id = m1.group_id and m2.user_id <> m1.user_id
      join public.profiles p on p.id = m2.user_id
     where m1.user_id = auth.uid()
     order by m2.user_id, m2.alias nulls last
  )
  select mates.user_id, mates.display_name, max(d.drunk_at)
    from mates join public.drinks d on d.user_id = mates.user_id
   where d.drunk_at > now() - interval '60 minutes'
   group by mates.user_id, mates.display_name
   order by 3 desc;
$$;

create or replace function public.username_available(p_name text)
returns boolean language sql security definer stable set search_path = public as $$
  select not exists (select 1 from public.profiles
                      where lower(username) = lower(btrim(p_name)) and id <> coalesce(auth.uid(), '00000000-0000-0000-0000-000000000000'::uuid));
$$;

-- ---------------------------------------------------------------------------
-- Prost! (Cheers)
-- ---------------------------------------------------------------------------
create table if not exists public.cheers (
  id          uuid primary key default gen_random_uuid(),
  from_user   uuid not null references auth.users(id) on delete cascade,
  to_user     uuid not null references auth.users(id) on delete cascade,
  created_at  timestamptz not null default now()
);
create index if not exists cheers_to_idx on public.cheers (to_user, created_at desc);
alter table public.cheers enable row level security;
drop policy if exists "cheers: own read" on public.cheers;
create policy "cheers: own read" on public.cheers for select using (auth.uid() = to_user or auth.uid() = from_user);

create or replace function public.send_cheers(p_to uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_to = auth.uid() then raise exception 'SELF_CHEERS'; end if;
  if not exists (
    select 1 from public.group_members a
      join public.group_members b on b.group_id = a.group_id
     where a.user_id = auth.uid() and b.user_id = p_to) then
    raise exception 'NOT_FRIENDS';
  end if;
  if exists (select 1 from public.cheers where from_user = auth.uid() and to_user = p_to
              and created_at > now() - interval '10 minutes') then
    raise exception 'CHEERS_RATE_LIMIT';
  end if;
  insert into public.cheers (from_user, to_user) values (auth.uid(), p_to);
end $$;

create or replace function public.recent_cheers(p_since timestamptz)
returns table (from_name text, created_at timestamptz)
language sql security definer stable set search_path = public as $$
  select p.username, c.created_at
    from public.cheers c join public.profiles p on p.id = c.from_user
   where c.to_user = auth.uid() and c.created_at > p_since
   order by c.created_at desc limit 20;
$$;

-- ---------------------------------------------------------------------------
-- Konto löschen (DSGVO)
-- ---------------------------------------------------------------------------
create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = public, auth as $$
declare
  uid uuid := auth.uid();
  gid uuid;
begin
  if uid is null then raise exception 'NOT_AUTHENTICATED'; end if;
  -- Gruppen-Ownership weitergeben / leere Gruppen entfernen
  for gid in select group_id from public.group_members where user_id = uid loop
    perform public.leave_group(gid);
  end loop;
  delete from auth.users where id = uid;  -- kaskadiert auf profiles, drinks, cheers
end $$;

-- ---------------------------------------------------------------------------
-- Rechte
-- ---------------------------------------------------------------------------
-- Tabellenrechte explizit vergeben: neue Supabase-Projekte geben neue Tabellen nicht
-- mehr automatisch für die Data API frei. RLS schränkt zusätzlich auf eigene Zeilen ein.
grant usage on schema public to anon, authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select, insert, delete on public.drinks to authenticated;
grant select on public.groups, public.group_members, public.cheers to authenticated;

revoke all on function public.gen_invite_code() from public, anon, authenticated;
revoke all on function public.drinks_validate() from public, anon, authenticated;
grant execute on function
  public.create_group(text), public.join_group(text), public.leave_group(uuid),
  public.set_group_alias(uuid, text), public.rename_group(uuid, text),
  public.regenerate_invite_code(uuid), public.my_groups(),
  public.leaderboard_global(int, int), public.group_leaderboard(uuid, int),
  public.drinking_now_count(), public.friends_drinking_now(),
  public.username_available(text), public.send_cheers(uuid),
  public.recent_cheers(timestamptz), public.delete_my_account(),
  public.is_group_member(uuid)
  to authenticated;
