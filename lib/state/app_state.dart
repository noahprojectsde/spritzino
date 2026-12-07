import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;
import 'package:uuid/uuid.dart';

import '../config.dart';
import '../data/database.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../logic/badges.dart' as b;
import '../logic/day_utils.dart';
import '../logic/stats.dart';
import '../services/csv_service.dart';
import '../services/location_service.dart';
import '../services/native_bridge.dart';
import '../services/online_service.dart';
import '../services/push_service.dart';

sealed class AppEvent {}

class BadgeUnlocked extends AppEvent {
  final b.Badge badge;
  BadgeUnlocked(this.badge);
}

class AppMessage extends AppEvent {
  final String text;
  AppMessage(this.text);
}

enum AddOutcome { added, rateLimited, tooOld, future }

class AddResult {
  final AddOutcome outcome;
  final Drink? drink;
  const AddResult(this.outcome, [this.drink]);
}

/// Zentraler Zustand der App.
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState({
    required this.settings,
    required this.db,
    required this.online,
    required this.push,
    required this.location,
  });

  final Settings settings;
  final SpritzDatabase db;
  final OnlineService online;
  final PushService push;
  final LocationService location;

  final _events = StreamController<AppEvent>.broadcast();
  Stream<AppEvent> get events => _events.stream;

  List<Drink> _drinks = [];
  List<Drink> get drinks => _drinks;
  late SpritzStats stats;

  Profile? profile;
  int? drinkingNow;
  List<FriendNow> friendsNow = const [];
  bool syncing = false;
  String? lastSyncError;
  int rejectedCount = 0;

  Timer? _liveTimer;
  StreamSubscription? _authSub;
  StreamSubscription? _pushSubA;
  StreamSubscription? _pushSubB;
  bool _initialized = false;

  // ------------------------------------------------------------------ Init
  Future<void> init() async {
    await db.open();
    await db.setMeta('boundary_hour', settings.dayBoundaryHour.toString());
    await _reload(silent: true);
    if (!settings.badgesInitialized) {
      settings.seenBadges = _achievedKeys();
      settings.badgesInitialized = true;
    }
    WidgetsBinding.instance.addObserver(this);
    _initialized = true;
    if (onlineEnabled) unawaited(_startOnline());
    _startLiveTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _liveTimer?.cancel();
    _authSub?.cancel();
    _pushSubA?.cancel();
    _pushSubB?.cancel();
    _events.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_initialized) return;
    if (state == AppLifecycleState.resumed) {
      _reload().then((_) {
        _checkBadges();
        if (onlineEnabled) {
          syncNow();
          refreshLive();
        }
      });
      _startLiveTimer();
    } else if (state == AppLifecycleState.paused) {
      _liveTimer?.cancel();
    }
  }

  void _startLiveTimer() {
    _liveTimer?.cancel();
    _liveTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      final before = stats.today;
      final now = spritzDayOf(DateTime.now(), settings.dayBoundaryHour);
      if (now != before) _recompute();
      if (onlineEnabled) refreshLive();
    });
  }

  Day get today => spritzDayOf(DateTime.now(), settings.dayBoundaryHour);

  Future<void> _reload({bool silent = false}) async {
    _drinks = await db.allDrinks();
    _recompute(silent: silent);
  }

  void _recompute({bool silent = false}) {
    stats = SpritzStats(_drinks, today: today);
    rejectedCount =
        _drinks.where((d) => d.syncState == SyncState.rejected).length;
    if (!silent) notifyListeners();
  }

  // ------------------------------------------------------------- Online
  bool get onlineConfigured => online.available;
  bool get onlineEnabled => online.available && !settings.offlineOnly;
  bool get hasProfile => profile != null;

  Future<void> _startOnline() async {
    _authSub ??= online.authChanges?.listen((s) async {
      if (s.event == AuthChangeEvent.signedIn ||
          s.event == AuthChangeEvent.userUpdated) {
        await _onUserMaybeChanged();
      }
    });
    try {
      await online.ensureSession();
      await _onUserMaybeChanged();
    } catch (e) {
      lastSyncError = friendlyError(e);
      notifyListeners();
    }
  }

  Future<void> _onUserMaybeChanged() async {
    final uid = online.userId;
    if (uid == null) return;
    final last = await db.getMeta('user_id');
    if (last != null && last != uid) {
      // Anderes Konto (z. B. Google-Login auf neuem Gerät): lokale Einträge
      // für das neue Konto hochladen und dessen Einträge herunterladen.
      await db.resetAllSyncStates();
    }
    await db.setMeta('user_id', uid);
    try {
      profile = await online.fetchProfile();
      if (last != uid) await pullFromServer();
    } catch (_) {}
    notifyListeners();
    await syncNow();
    await refreshLive();
    await _setupPush();
  }

  Future<void> pullFromServer() async {
    final remote = await online.fetchMyDrinks();
    await db.insertAll(remote);
    await _reload();
  }

  Future<void> enableOnline() async {
    settings.offlineOnly = false;
    notifyListeners();
    await _startOnline();
  }

  Future<String?> createProfile(String username) async {
    try {
      await online.createProfile(username.trim());
      profile = await online.fetchProfile();
      settings.offlineOnly = false;
      await db.setMeta('user_id', online.userId!);
      notifyListeners();
      unawaited(syncNow());
      unawaited(_setupPush());
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<String?> updateProfile(
      {String? username, bool? showInGlobal, bool? notifyCheers}) async {
    try {
      await online.updateProfile(
          username: username?.trim(),
          showInGlobal: showInGlobal,
          notifyCheers: notifyCheers);
      profile = await online.fetchProfile();
      notifyListeners();
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<void> syncNow() async {
    if (!onlineEnabled || !online.signedIn || syncing) return;
    syncing = true;
    notifyListeners();
    try {
      for (final d in await db.deletedSynced()) {
        if (await online.deleteDrink(d.id)) await db.purge(d.id);
      }
      if (hasProfile) {
        final pending = (await db.allDrinks())
            .where((d) => d.syncState == SyncState.pending);
        for (final d in pending) {
          final r = await online.pushDrink(d);
          if (r == PushResult.synced) {
            final changed = await db.setSyncState(d.id, SyncState.synced);
            // währenddessen lokal gelöscht (z. B. Rückgängig) -> auch remote
            if (changed == 0) await online.deleteDrink(d.id);
          } else if (r == PushResult.rejected) {
            await db.setSyncState(d.id, SyncState.rejected);
          } else {
            break; // offline – später erneut
          }
        }
      }
      lastSyncError = null;
    } catch (e) {
      lastSyncError = friendlyError(e);
    } finally {
      syncing = false;
      await _reload();
    }
  }

  Future<void> refreshLive() async {
    if (!onlineEnabled || !online.signedIn) return;
    try {
      drinkingNow = await online.drinkingNowCount();
      if (hasProfile) {
        friendsNow = await online.friendsDrinkingNow();
        final since = settings.lastCheersCheck;
        settings.lastCheersCheck = DateTime.now();
        final cheers = await online.recentCheers(since);
        for (final name in cheers.toSet()) {
          _events.add(AppMessage('🥂 $name prostet dir zu!'));
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<String?> sendCheers(FriendNow f) => sendCheersTo(f.userId, f.name);

  Future<String?> sendCheersTo(String userId, String name) async {
    try {
      await online.sendCheers(userId);
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<void> _setupPush() async {
    if (!push.available || !hasProfile) return;
    if (!settings.pushEnabled) return;
    try {
      final token = await push.enable();
      await online.saveFcmToken(token);
      _pushSubA ??= push.tokenRefresh.listen((t) => online.saveFcmToken(t));
      _pushSubB ??=
          push.foregroundMessages.listen((m) => _events.add(AppMessage(m)));
    } catch (_) {}
  }

  Future<void> setPushEnabled(bool v) async {
    settings.pushEnabled = v;
    notifyListeners();
    if (v) {
      await _setupPush();
    } else {
      try {
        await online.saveFcmToken(null);
        await push.disable();
      } catch (_) {}
    }
  }

  Future<String?> linkGoogle() async {
    try {
      await online.linkGoogle();
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<String?> signInWithGoogle() async {
    try {
      await online.signInWithGoogle();
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<String?> deleteAccount() async {
    try {
      await online.deleteAccount();
      profile = null;
      await db.resetAllSyncStates();
      await db.setMeta('user_id', '');
      settings.offlineOnly = true;
      await _reload();
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  // ------------------------------------------------------------- Drinks
  Future<AddResult> addDrink({DateTime? at}) async {
    final now = DateTime.now();
    final t = at ?? now;
    if (t.isAfter(now.add(const Duration(minutes: 5)))) {
      return const AddResult(AddOutcome.future);
    }
    if (now.difference(t) > AppConfig.maxBackfill) {
      return const AddResult(AddOutcome.tooOld);
    }
    final near = _drinks
        .where((d) =>
            d.drunkAt.difference(t).abs() < AppConfig.rateLimitWindow)
        .length;
    if (near >= AppConfig.rateLimitCount) {
      return const AddResult(AddOutcome.rateLimited);
    }
    final drink = Drink(
      id: const Uuid().v4(),
      drunkAt: t,
      day: spritzDayOf(t, settings.dayBoundaryHour),
      createdAt: now,
      backfilled: at != null,
    );
    await db.insert(drink);
    _drinks = [..._drinks, drink]
      ..sort((a, b) => a.drunkAt.compareTo(b.drunkAt));
    _recompute();
    unawaited(NativeBridge.refreshWidgets());
    unawaited(_afterAdd(drink));
    return AddResult(AddOutcome.added, drink);
  }

  Future<void> _afterAdd(Drink drink) async {
    if (onlineEnabled && hasProfile && !drink.backfilled) {
      try {
        friendsNow = await online.friendsDrinkingNow();
        if (friendsNow.isNotEmpty) {
          settings.cheersDays = {...settings.cheersDays, drink.day.key};
          final names = friendsNow.map((f) => f.name).take(3).join(', ');
          _events.add(AppMessage('🥂 Cheers! $names trinkt gerade auch'));
        }
      } catch (_) {}
    }
    _checkBadges();
    if (settings.locationEnabled && !drink.backfilled) {
      final fix = await location.current();
      if (fix != null) {
        await db.setPlace(drink.id, fix.lat, fix.lon, fix.name);
        await _reload();
        _checkBadges();
      }
    }
    await syncNow();
    await refreshLive();
  }

  Future<void> deleteDrink(Drink stale) async {
    final d = (await db.allDrinks()).firstWhere((x) => x.id == stale.id,
        orElse: () => stale);
    await db.delete(d);
    await _reload();
    unawaited(NativeBridge.refreshWidgets());
    if (d.syncState == SyncState.synced && onlineEnabled) {
      if (await online.deleteDrink(d.id)) await db.purge(d.id);
    }
  }

  Future<void> renamePlace(Drink d, String name) async {
    if (!d.hasLocation) return;
    await db.setPlace(d.id, d.lat!, d.lon!, name.trim().isEmpty ? null : name);
    await _reload();
  }

  // ------------------------------------------------------------- Abzeichen
  List<b.Badge> badgesFor(int year) =>
      b.computeBadges(stats, year, cheersDays: settings.cheersDays);

  Set<String> _achievedKeys() => {
        for (final y in stats.years)
          for (final badge in badgesFor(y).where((x) => x.achieved))
            '${badge.id}@$y'
      };

  void _checkBadges() {
    final seen = settings.seenBadges;
    final year = stats.currentYear;
    final fresh = badgesFor(year)
        .where((x) => x.achieved && !seen.contains('${x.id}@$year'))
        .toList();
    if (fresh.isEmpty) return;
    settings.seenBadges = {...seen, ...fresh.map((x) => '${x.id}@$year')};
    for (final x in fresh) {
      _events.add(BadgeUnlocked(x));
    }
  }

  // ------------------------------------------------------------- Settings
  Future<void> setDayBoundary(int hour) async {
    settings.dayBoundaryHour = hour;
    await db.setMeta('boundary_hour', hour.toString());
    _recompute();
    unawaited(NativeBridge.refreshWidgets());
  }

  void setThemeMode(ThemeMode m) {
    settings.themeMode = m;
    notifyListeners();
  }

  void updateFun({double? price, int? ml, int? kcal}) {
    if (price != null) settings.pricePerGlass = price;
    if (ml != null) settings.mlPerGlass = ml;
    if (kcal != null) settings.kcalPerGlass = kcal;
    notifyListeners();
  }

  Future<bool> setLocationEnabled(bool v) async {
    if (v && !await location.requestPermission()) return false;
    settings.locationEnabled = v;
    notifyListeners();
    return true;
  }

  void setHaptics(bool v) {
    settings.hapticsEnabled = v;
    notifyListeners();
  }

  Future<void> completeOnboarding({required bool offline}) async {
    settings.onboardingDone = true;
    settings.offlineOnly = offline;
    notifyListeners();
    if (!offline && online.available) await _startOnline();
  }

  Future<int> importCsv(String text) async {
    final list = CsvService.decode(text, settings.dayBoundaryHour);
    final before = _drinks.length;
    await db.insertAll(list);
    await _reload();
    settings.seenBadges = {...settings.seenBadges, ..._achievedKeys()};
    unawaited(NativeBridge.refreshWidgets());
    unawaited(syncNow());
    return _drinks.length - before;
  }

  Future<void> wipeLocal() async {
    await db.wipe();
    settings.seenBadges = {};
    settings.cheersDays = {};
    await _reload();
    unawaited(NativeBridge.refreshWidgets());
  }

  // ------------------------------------------------------------- Konsum-Vergleich
  double litres(int count) => count * settings.mlPerGlass / 1000;
  double euros(int count) => count * settings.pricePerGlass;
  int kcal(int count) => count * settings.kcalPerGlass;

  /// Jahr, für das gerade ein Jahresrückblick verfügbar ist. Wrapped gibt es
  /// nur im Dezember, damit es wirklich ein Rückblick aufs ganze Jahr ist.
  int? get wrappedYear {
    final now = DateTime.now();
    return now.month == 12 ? now.year : null;
  }

  /// Ob beim App-Start das „Wrapped ist da“-Popup gezeigt werden soll
  /// (einmal pro Jahr, nur im Dezember und nur mit Einträgen).
  bool get shouldAnnounceWrapped {
    final y = wrappedYear;
    return y != null &&
        settings.wrappedShownYear != y &&
        stats.countInYear(y) > 0;
  }

  void markWrappedAnnounced() {
    final y = wrappedYear;
    if (y != null) settings.wrappedShownYear = y;
  }
}
