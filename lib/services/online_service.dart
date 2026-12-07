import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../data/models.dart';
import '../logic/day_utils.dart';

class Profile {
  final String username;
  final bool showInGlobal;
  final bool notifyCheers;
  const Profile(this.username, this.showInGlobal, this.notifyCheers);
}

class LeaderboardEntry {
  final int rank;
  final String name;
  final String? subtitle;
  final int total;
  final bool isMe;
  final String? userId;
  final bool drinkingNow;
  const LeaderboardEntry({
    required this.rank,
    required this.name,
    required this.total,
    required this.isMe,
    this.subtitle,
    this.userId,
    this.drinkingNow = false,
  });
}

class GroupInfo {
  final String id;
  final String name;
  final String inviteCode;
  final int memberCount;
  final bool isOwner;
  final String? myAlias;
  const GroupInfo(this.id, this.name, this.inviteCode, this.memberCount,
      this.isOwner, this.myAlias);
}

class FriendNow {
  final String userId;
  final String name;
  final DateTime lastDrinkAt;
  const FriendNow(this.userId, this.name, this.lastDrinkAt);
}

enum PushResult { synced, rejected, failed }

/// Verständliche Fehlermeldung aus Server-Fehlern
String friendlyError(Object e) {
  final msg = e is PostgrestException
      ? e.message
      : e is AuthException
          ? e.message
          : e.toString();
  const map = {
    'INVALID_CODE': 'Diesen Einladungscode gibt es nicht.',
    'GROUP_FULL': 'Die Gruppe ist voll (max. 50 Mitglieder).',
    'TOO_MANY_GROUPS': 'Du bist schon in 20 Gruppen.',
    'NO_PROFILE': 'Lege zuerst einen Nutzernamen an.',
    'NOT_OWNER': 'Nur der Gruppen-Ersteller kann das.',
    'CHEERS_RATE_LIMIT': 'Du hast gerade erst angestoßen – kurz warten!',
    'NOT_FRIENDS': 'Ihr seid in keiner gemeinsamen Gruppe.',
    'SPRITZ_RATE_LIMIT': 'Maximal 2 Spritz in 5 Minuten.',
    'profiles_username_lower_idx': 'Dieser Nutzername ist schon vergeben.',
    'duplicate key': 'Dieser Nutzername ist schon vergeben.',
    'profiles_username_check': 'Nutzername: 3–20 Zeichen, nur Buchstaben, Zahlen, _ . -',
    'SocketException': 'Keine Internetverbindung.',
    'Failed host lookup': 'Keine Internetverbindung.',
    'ClientException': 'Keine Internetverbindung.',
  };
  for (final e in map.entries) {
    if (msg.contains(e.key)) return e.value;
  }
  return 'Etwas ist schiefgelaufen: $msg';
}

/// Alles, was mit Supabase spricht.
class OnlineService {
  bool _ready = false;
  bool get available => AppConfig.onlineConfigured && _ready;

  SupabaseClient get _c => Supabase.instance.client;

  Future<void> init() async {
    if (!AppConfig.onlineConfigured) return;
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabaseAnonKey,
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  User? get user => available ? _c.auth.currentUser : null;
  String? get userId => user?.id;
  bool get signedIn => user != null;
  bool get isAnonymous => user?.isAnonymous ?? true;
  String? get email => user?.email;

  Stream<AuthState>? get authChanges =>
      available ? _c.auth.onAuthStateChange : null;

  Future<void> ensureSession() async {
    if (!available || _c.auth.currentSession != null) return;
    await _c.auth.signInAnonymously();
  }

  /// Konto mit Google verknüpfen (Anonym -> dauerhaft)
  Future<void> linkGoogle() async {
    await _c.auth.linkIdentity(OAuthProvider.google,
        redirectTo: AppConfig.oauthRedirect);
  }

  /// Auf neuem Gerät mit bestehendem Google-Konto anmelden
  Future<void> signInWithGoogle() async {
    await _c.auth.signInWithOAuth(OAuthProvider.google,
        redirectTo: AppConfig.oauthRedirect);
  }

  Future<void> signOut() async {
    if (!available) return;
    await _c.auth.signOut();
  }

  // ------------------------------------------------------------- Profil
  Future<Profile?> fetchProfile() async {
    final uid = userId;
    if (uid == null) return null;
    final r = await _c
        .from('profiles')
        .select('username, show_in_global, notify_cheers')
        .eq('id', uid)
        .maybeSingle();
    if (r == null) return null;
    return Profile(r['username'] as String, r['show_in_global'] as bool,
        r['notify_cheers'] as bool);
  }

  Future<bool> usernameAvailable(String name) async {
    final r = await _c.rpc('username_available', params: {'p_name': name});
    return r == true;
  }

  Future<void> createProfile(String username) async {
    await ensureSession();
    await _c.from('profiles').insert({'id': userId, 'username': username});
  }

  Future<void> updateProfile(
      {String? username, bool? showInGlobal, bool? notifyCheers}) async {
    final data = <String, Object?>{
      'username': ?username,
      'show_in_global': ?showInGlobal,
      'notify_cheers': ?notifyCheers,
    };
    if (data.isEmpty) return;
    await _c.from('profiles').update(data).eq('id', userId!);
  }

  Future<void> saveFcmToken(String? token) async {
    if (userId == null) return;
    await _c.from('profiles').update({'fcm_token': token}).eq('id', userId!);
  }

  // ------------------------------------------------------------- Drinks
  Future<PushResult> pushDrink(Drink d) async {
    try {
      await _c.from('drinks').insert({
        'id': d.id,
        'drunk_at': d.drunkAt.toUtc().toIso8601String(),
        'spritz_day': d.day.key,
      });
      return PushResult.synced;
    } on PostgrestException catch (e) {
      if (e.code == '23505') return PushResult.synced; // schon vorhanden
      if (e.message.contains('SPRITZ_')) return PushResult.rejected;
      return PushResult.failed;
    } catch (_) {
      return PushResult.failed;
    }
  }

  Future<bool> deleteDrink(String id) async {
    try {
      await _c.from('drinks').delete().eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Alle eigenen Einträge vom Server (z. B. nach Anmeldung auf neuem Gerät)
  Future<List<Drink>> fetchMyDrinks() async {
    final out = <Drink>[];
    const page = 1000;
    var from = 0;
    while (true) {
      final rows = await _c
          .from('drinks')
          .select('id, drunk_at, spritz_day, created_at')
          .order('drunk_at')
          .range(from, from + page - 1);
      for (final r in rows) {
        out.add(Drink(
          id: r['id'] as String,
          drunkAt: DateTime.parse(r['drunk_at'] as String).toLocal(),
          day: Day.parse(r['spritz_day'] as String),
          createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
          syncState: SyncState.synced,
        ));
      }
      if (rows.length < page) break;
      from += page;
    }
    return out;
  }

  // ------------------------------------------------------------- Live
  Future<int> drinkingNowCount() async {
    final r = await _c.rpc('drinking_now_count');
    return (r as num?)?.toInt() ?? 0;
  }

  Future<List<FriendNow>> friendsDrinkingNow() async {
    final rows = await _c.rpc('friends_drinking_now') as List;
    return rows
        .map((r) => FriendNow(r['user_id'] as String, r['display_name'] as String,
            DateTime.parse(r['last_drink_at'] as String).toLocal()))
        .toList();
  }

  Future<void> sendCheers(String toUserId) =>
      _c.rpc('send_cheers', params: {'p_to': toUserId});

  Future<List<String>> recentCheers(DateTime since) async {
    final rows = await _c.rpc('recent_cheers',
        params: {'p_since': since.toUtc().toIso8601String()}) as List;
    return rows.map((r) => r['from_name'] as String).toList();
  }

  // ------------------------------------------------------------- Ranglisten
  Future<List<LeaderboardEntry>> globalLeaderboard(int? year) async {
    final rows = await _c.rpc('leaderboard_global',
        params: {'p_year': year, 'p_limit': 100}) as List;
    return rows
        .map((r) => LeaderboardEntry(
              rank: (r['rank'] as num).toInt(),
              name: r['username'] as String,
              total: (r['total'] as num).toInt(),
              isMe: r['is_me'] as bool,
            ))
        .toList();
  }

  Future<List<LeaderboardEntry>> groupLeaderboard(
      String groupId, int? year) async {
    final rows = await _c.rpc('group_leaderboard',
        params: {'p_group': groupId, 'p_year': year}) as List;
    return rows.map((r) {
      final alias = r['alias'] as String?;
      final username = r['username'] as String;
      return LeaderboardEntry(
        rank: (r['rank'] as num).toInt(),
        name: alias ?? username,
        subtitle: alias != null ? '@$username' : null,
        total: (r['total'] as num).toInt(),
        isMe: r['is_me'] as bool,
        userId: r['user_id'] as String,
        drinkingNow: r['drinking_now'] as bool? ?? false,
      );
    }).toList();
  }

  // ------------------------------------------------------------- Gruppen
  Future<List<GroupInfo>> myGroups() async {
    final rows = await _c.rpc('my_groups') as List;
    return rows
        .map((r) => GroupInfo(
              r['id'] as String,
              r['name'] as String,
              r['invite_code'] as String,
              (r['member_count'] as num).toInt(),
              r['is_owner'] as bool,
              r['my_alias'] as String?,
            ))
        .toList();
  }

  Future<String> createGroup(String name) async {
    final r = await _c.rpc('create_group', params: {'p_name': name});
    return (r as Map)['id'] as String;
  }

  Future<String> joinGroup(String code) async {
    final r = await _c.rpc('join_group', params: {'p_code': code});
    return r as String;
  }

  Future<void> leaveGroup(String id) =>
      _c.rpc('leave_group', params: {'p_group': id});

  Future<void> setAlias(String groupId, String? alias) => _c.rpc(
      'set_group_alias', params: {'p_group': groupId, 'p_alias': alias});

  Future<void> renameGroup(String groupId, String name) =>
      _c.rpc('rename_group', params: {'p_group': groupId, 'p_name': name});

  Future<String> regenerateInviteCode(String groupId) async {
    final r =
        await _c.rpc('regenerate_invite_code', params: {'p_group': groupId});
    return r as String;
  }

  Future<void> deleteAccount() async {
    await _c.rpc('delete_my_account');
    await _c.auth.signOut();
  }
}
