import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Lokale SQLite-Datenbank. Das Schema ist identisch mit dem, das die
/// nativen Android-Widgets (SpritzDb.kt) verwenden – beide Seiten schreiben in
/// dieselbe Datei.
class SpritzDatabase {
  static const fileName = 'spritzino.db';
  static const schemaVersion = 1;

  static const createStatements = [
    '''CREATE TABLE IF NOT EXISTS drinks (
         id TEXT PRIMARY KEY,
         drunk_at INTEGER NOT NULL,
         spritz_day TEXT NOT NULL,
         created_at INTEGER NOT NULL,
         backfilled INTEGER NOT NULL DEFAULT 0,
         lat REAL,
         lon REAL,
         place TEXT,
         sync_state INTEGER NOT NULL DEFAULT 0,
         deleted INTEGER NOT NULL DEFAULT 0
       )''',
    'CREATE INDEX IF NOT EXISTS idx_drinks_day ON drinks(spritz_day)',
    'CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT)',
  ];

  late final Database _db;

  Future<void> open() async {
    final path = p.join(await getDatabasesPath(), fileName);
    _db = await openDatabase(
      path,
      version: schemaVersion,
      onCreate: (db, _) async {
        for (final s in createStatements) {
          await db.execute(s);
        }
      },
      onOpen: (db) async {
        // Falls das Widget die DB zuerst angelegt hat
        for (final s in createStatements) {
          await db.execute(s);
        }
      },
    );
  }

  Future<List<Drink>> allDrinks({bool includeDeleted = false}) async {
    final rows = await _db.query(
      'drinks',
      where: includeDeleted ? null : 'deleted = 0',
      orderBy: 'drunk_at ASC',
    );
    return rows.map(Drink.fromRow).toList();
  }

  Future<List<Drink>> deletedSynced() async {
    final rows = await _db.query('drinks',
        where: 'deleted = 1 AND sync_state = ?',
        whereArgs: [SyncState.synced.index]);
    return rows.map(Drink.fromRow).toList();
  }

  Future<void> insert(Drink d) => _db.insert('drinks', d.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> insertAll(Iterable<Drink> drinks) async {
    final batch = _db.batch();
    for (final d in drinks) {
      batch.insert('drinks', d.toRow(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await batch.commit(noResult: true);
  }

  /// Liefert die Anzahl geänderter Zeilen (0 = Eintrag existiert nicht mehr)
  Future<int> setSyncState(String id, SyncState s) => _db.update(
      'drinks', {'sync_state': s.index},
      where: 'id = ?', whereArgs: [id]);

  Future<void> setPlace(String id, double lat, double lon, String? place) =>
      _db.update('drinks', {'lat': lat, 'lon': lon, 'place': place},
          where: 'id = ?', whereArgs: [id]);

  /// Löschen: noch nicht synchronisierte Einträge direkt entfernen,
  /// synchronisierte als Grabstein markieren, bis der Server bestätigt.
  Future<void> delete(Drink d) async {
    if (d.syncState == SyncState.synced) {
      await _db.update('drinks', {'deleted': 1},
          where: 'id = ?', whereArgs: [d.id]);
    } else {
      await purge(d.id);
    }
  }

  Future<void> purge(String id) =>
      _db.delete('drinks', where: 'id = ?', whereArgs: [id]);

  Future<void> resetAllSyncStates() => _db.update(
      'drinks', {'sync_state': SyncState.pending.index},
      where: 'deleted = 0');

  Future<void> wipe() async {
    await _db.delete('drinks');
  }

  Future<void> setMeta(String key, String value) => _db.insert(
      'meta', {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace);

  Future<String?> getMeta(String key) async {
    final r = await _db.query('meta', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String?;
  }
}
