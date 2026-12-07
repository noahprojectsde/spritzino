import 'dart:math' as math;

import '../data/models.dart';
import 'day_utils.dart';

/// Eine Folge aufeinanderfolgender Tage bzw. Wochen mit mindestens 1 Spritz.
class Run {
  final Day start; // erster Tag bzw. Montag der ersten Woche
  final int length; // in Tagen bzw. Wochen
  const Run(this.start, this.length);
}

enum Grouping { day, week, month }

class Bucket {
  final Day start;
  final Day end;
  final int count;
  const Bucket(this.start, this.end, this.count);
}

class PlaceStat {
  final String name;
  final int count;
  final double lat;
  final double lon;
  const PlaceStat(this.name, this.count, this.lat, this.lon);
}

/// Alle Kennzahlen, berechnet aus der vollständigen Liste der Einträge.
class SpritzStats {
  SpritzStats(List<Drink> drinks, {required this.today})
      : drinks = List.unmodifiable(drinks) {
    final map = <Day, int>{};
    for (final d in drinks) {
      map[d.day] = (map[d.day] ?? 0) + 1;
    }
    perDay = map;
    final days = map.keys.toList()..sort();
    dailyRuns = _runs(days, 1);
    final weeks = days.map((d) => d.weekStart).toSet().toList()..sort();
    weeklyRuns = _runs(weeks, 7);
  }

  final List<Drink> drinks;
  final Day today;
  late final Map<Day, int> perDay;
  late final List<Run> dailyRuns;
  late final List<Run> weeklyRuns;

  static List<Run> _runs(List<Day> sorted, int step) {
    final runs = <Run>[];
    Day? start;
    Day? prev;
    var len = 0;
    for (final d in sorted) {
      if (prev != null && d.difference(prev) == step) {
        len++;
      } else {
        if (start != null) runs.add(Run(start, len));
        start = d;
        len = 1;
      }
      prev = d;
    }
    if (start != null) runs.add(Run(start, len));
    return runs;
  }

  int get total => drinks.length;
  int get currentYear => today.year;

  int countInYear(int year) {
    var n = 0;
    perDay.forEach((d, c) {
      if (d.year == year) n += c;
    });
    return n;
  }

  int countBetween(Day from, Day to) {
    var n = 0;
    perDay.forEach((d, c) {
      if (d >= from && d <= to) n += c;
    });
    return n;
  }

  int get yearCount => countInYear(currentYear);
  int get todayCount => perDay[today] ?? 0;
  int get last30 => countBetween(today.addDays(-29), today);

  /// Vergangene Tage im Jahr (inkl. heute) bzw. alle Tage für vergangene Jahre.
  int daysElapsed(int year) {
    if (year < currentYear) return daysInYear(year);
    if (year > currentYear) return 0;
    return today.dayOfYear;
  }

  double avgPerDay(int year) {
    final days = daysElapsed(year);
    return days == 0 ? 0 : countInYear(year) / days;
  }

  int get currentDailyStreak {
    for (final r in dailyRuns.reversed) {
      final end = r.start.addDays(r.length - 1);
      if (end == today || end == today.addDays(-1)) return r.length;
      if (end < today.addDays(-1)) return 0;
    }
    return 0;
  }

  /// true, wenn die Streak heute noch "gerettet" werden muss
  bool get dailyStreakAtRisk => currentDailyStreak > 0 && todayCount == 0;

  int get currentWeeklyStreak {
    final thisWeek = today.weekStart;
    for (final r in weeklyRuns.reversed) {
      final end = r.start.addDays(7 * (r.length - 1));
      if (end == thisWeek || end == thisWeek.addDays(-7)) return r.length;
      if (end < thisWeek.addDays(-7)) return 0;
    }
    return 0;
  }

  /// Längste Tages-Streak (auf das Jahr beschnitten)
  int longestDailyStreak([int? year]) {
    var best = 0;
    for (final r in dailyRuns) {
      var len = r.length;
      if (year != null) {
        final end = r.start.addDays(r.length - 1);
        final from = r.start.year < year ? Day(year, 1, 1) : r.start;
        final to = end.year > year ? Day(year, 12, 31) : end;
        len = to.difference(from) + 1;
        if (len <= 0) continue;
      }
      best = math.max(best, len);
    }
    return best;
  }

  int longestWeeklyStreak([int? year]) {
    var best = 0;
    for (final r in weeklyRuns) {
      if (year != null) {
        final end = r.start.addDays(7 * (r.length - 1));
        if (end.year < year || r.start.year > year) continue;
      }
      best = math.max(best, r.length);
    }
    return best;
  }

  /// Jahre mit Daten (inkl. aktuellem Jahr), absteigend
  List<int> get years {
    final ys = perDay.keys.map((d) => d.year).toSet()..add(currentYear);
    return ys.toList()..sort((a, b) => b.compareTo(a));
  }

  Iterable<Drink> drinksInYear(int? year) =>
      year == null ? drinks : drinks.where((d) => d.day.year == year);

  List<int> perMonth(int year) {
    final m = List.filled(12, 0);
    perDay.forEach((d, c) {
      if (d.year == year) m[d.month - 1] += c;
    });
    return m;
  }

  /// Index 0 = Montag
  List<int> perWeekday([int? year]) {
    final w = List.filled(7, 0);
    perDay.forEach((d, c) {
      if (year == null || d.year == year) w[d.weekday - 1] += c;
    });
    return w;
  }

  List<int> perHour([int? year]) {
    final h = List.filled(24, 0);
    for (final d in drinksInYear(year)) {
      h[d.drunkAt.hour]++;
    }
    return h;
  }

  /// Bester Tag (meiste Spritz) im Jahr
  MapEntry<Day, int>? bestDay(int year) {
    MapEntry<Day, int>? best;
    perDay.forEach((d, c) {
      if (d.year != year) return;
      if (best == null || c > best!.value) best = MapEntry(d, c);
    });
    return best;
  }

  int activeDays(int year) => perDay.keys.where((d) => d.year == year).length;

  Day? firstDay([int? year]) {
    final ds = perDay.keys.where((d) => year == null || d.year == year);
    if (ds.isEmpty) return null;
    return ds.reduce((a, b) => a < b ? a : b);
  }

  List<Bucket> buckets(Day from, Day to, Grouping g) {
    final out = <Bucket>[];
    var cursor = switch (g) {
      Grouping.day => from,
      Grouping.week => from.weekStart,
      Grouping.month => Day(from.year, from.month, 1),
    };
    while (cursor <= to) {
      final next = switch (g) {
        Grouping.day => cursor.addDays(1),
        Grouping.week => cursor.addDays(7),
        Grouping.month => Day.normalized(cursor.year, cursor.month + 1, 1),
      };
      final end = next.addDays(-1);
      final s = cursor < from ? from : cursor;
      final e = end > to ? to : end;
      out.add(Bucket(cursor, end, countBetween(s, e)));
      cursor = next;
    }
    return out;
  }

  List<PlaceStat> places([int? year]) {
    final map = <String, List<Drink>>{};
    for (final d in drinksInYear(year)) {
      if (!d.hasLocation) continue;
      final name = (d.place == null || d.place!.trim().isEmpty)
          ? '${d.lat!.toStringAsFixed(3)}, ${d.lon!.toStringAsFixed(3)}'
          : d.place!;
      map.putIfAbsent(name, () => []).add(d);
    }
    final list = map.entries.map((e) {
      final lat = e.value.map((d) => d.lat!).reduce((a, b) => a + b) /
          e.value.length;
      final lon = e.value.map((d) => d.lon!).reduce((a, b) => a + b) /
          e.value.length;
      return PlaceStat(e.key, e.value.length, lat, lon);
    }).toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    return list;
  }
}
