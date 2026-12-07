import '../logic/day_utils.dart';

enum SyncState {
  pending, // noch nicht hochgeladen
  synced, // auf dem Server
  rejected, // vom Server abgelehnt (Plausibilitätsprüfung) – zählt nur lokal
}

class Drink {
  final String id;
  final DateTime drunkAt; // lokale Zeit
  final Day day; // logischer Spritz-Tag
  final DateTime createdAt;
  final bool backfilled;
  final double? lat;
  final double? lon;
  final String? place;
  final SyncState syncState;
  final bool deleted;

  const Drink({
    required this.id,
    required this.drunkAt,
    required this.day,
    required this.createdAt,
    this.backfilled = false,
    this.lat,
    this.lon,
    this.place,
    this.syncState = SyncState.pending,
    this.deleted = false,
  });

  bool get hasLocation => lat != null && lon != null;

  Map<String, Object?> toRow() => {
        'id': id,
        'drunk_at': drunkAt.millisecondsSinceEpoch,
        'spritz_day': day.key,
        'created_at': createdAt.millisecondsSinceEpoch,
        'backfilled': backfilled ? 1 : 0,
        'lat': lat,
        'lon': lon,
        'place': place,
        'sync_state': syncState.index,
        'deleted': deleted ? 1 : 0,
      };

  static Drink fromRow(Map<String, Object?> r) => Drink(
        id: r['id'] as String,
        drunkAt: DateTime.fromMillisecondsSinceEpoch(r['drunk_at'] as int),
        day: Day.parse(r['spritz_day'] as String),
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
        backfilled: (r['backfilled'] as int? ?? 0) == 1,
        lat: (r['lat'] as num?)?.toDouble(),
        lon: (r['lon'] as num?)?.toDouble(),
        place: r['place'] as String?,
        syncState: SyncState.values[(r['sync_state'] as int? ?? 0)
            .clamp(0, SyncState.values.length - 1)],
        deleted: (r['deleted'] as int? ?? 0) == 1,
      );
}
