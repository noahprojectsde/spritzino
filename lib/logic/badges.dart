import 'package:material_ui/material_ui.dart' show Color;

import '../data/models.dart';
import '../theme.dart';
import 'day_utils.dart';
import 'stats.dart';

enum BadgeTier { bronze, silver, gold, platinum, special }

extension BadgeTierX on BadgeTier {
  Color get color => switch (this) {
        BadgeTier.bronze => SpritzColors.bronze,
        BadgeTier.silver => SpritzColors.silver,
        BadgeTier.gold => SpritzColors.gold,
        BadgeTier.platinum => SpritzColors.platinum,
        BadgeTier.special => SpritzColors.special,
      };
  String get label => switch (this) {
        BadgeTier.bronze => 'Bronze',
        BadgeTier.silver => 'Silber',
        BadgeTier.gold => 'Gold',
        BadgeTier.platinum => 'Platin',
        BadgeTier.special => 'Spezial',
      };
}

enum BadgeCategory { daily, weekly, milestone, special }

extension BadgeCategoryX on BadgeCategory {
  String get title => switch (this) {
        BadgeCategory.daily => 'Tages-Streak',
        BadgeCategory.weekly => 'Wochen-Streak',
        BadgeCategory.milestone => 'Meilensteine',
        BadgeCategory.special => 'Spezialabzeichen',
      };
  String get subtitle => switch (this) {
        BadgeCategory.daily => 'Tage am Stück mit mindestens einem Spritz',
        BadgeCategory.weekly => 'Wochen am Stück mit mindestens einem Spritz',
        BadgeCategory.milestone => 'Spritz insgesamt im Jahr',
        BadgeCategory.special => 'Besondere Momente',
      };
}

class Badge {
  final String id;
  final String title;
  final String description;
  final String emoji;
  final BadgeTier tier;
  final BadgeCategory category;

  /// Tag, an dem das Abzeichen im betrachteten Jahr erreicht wurde
  final Day? achievedOn;
  final int progress;
  final int target;

  const Badge({
    required this.id,
    required this.title,
    required this.description,
    required this.emoji,
    required this.tier,
    required this.category,
    required this.achievedOn,
    required this.progress,
    required this.target,
  });

  bool get achieved => achievedOn != null;
  double get fraction => target == 0 ? 0 : (progress / target).clamp(0, 1);
}

class Rank {
  final int min;
  final String title;
  final String emoji;
  const Rank(this.min, this.title, this.emoji);
}

const ranks = [
  Rank(0, 'Prosecco-Praktikant', '🫧'),
  Rank(10, 'Spritz-Lehrling', '🍊'),
  Rank(25, 'Aperitivo-Kenner', '🥂'),
  Rank(50, 'Spritz-Sommelier', '🍹'),
  Rank(100, 'Maestro dello Spritz', '🎩'),
  Rank(200, 'Orange Legend', '👑'),
];

Rank rankFor(int count) => ranks.lastWhere((r) => count >= r.min);
Rank? nextRank(int count) {
  for (final r in ranks) {
    if (r.min > count) return r;
  }
  return null;
}

class _Tier {
  final int target;
  final BadgeTier tier;
  final String title;
  final String emoji;
  const _Tier(this.target, this.tier, this.title, this.emoji);
}

const _dailyTiers = [
  _Tier(3, BadgeTier.bronze, 'Warmgetrunken', '🥉'),
  _Tier(7, BadgeTier.silver, 'Spritz-Woche', '🥈'),
  _Tier(14, BadgeTier.gold, 'Dolce Vita', '🥇'),
  _Tier(30, BadgeTier.platinum, 'Spritz-Marathon', '💎'),
];

const _weeklyTiers = [
  _Tier(4, BadgeTier.bronze, 'Stammgast', '🪑'),
  _Tier(12, BadgeTier.silver, 'Saisonkraft', '☀️'),
  _Tier(26, BadgeTier.gold, 'Halbjahres-Held', '🏖️'),
  _Tier(52, BadgeTier.platinum, 'Ganzjahres-Spritz', '🌍'),
];

const _milestones = [
  _Tier(1, BadgeTier.bronze, 'Der Erste', '🍊'),
  _Tier(10, BadgeTier.bronze, 'Zweistellig', '🔟'),
  _Tier(25, BadgeTier.silver, 'Viertel-Hundert', '🎯'),
  _Tier(50, BadgeTier.silver, 'Halbe Hundert', '🎉'),
  _Tier(100, BadgeTier.gold, 'Centurione', '💯'),
  _Tier(200, BadgeTier.platinum, 'Doppel-Centurione', '🚀'),
  _Tier(365, BadgeTier.platinum, 'Ein Spritz für jeden Tag', '📅'),
];

/// Berechnet alle Abzeichen für ein Jahr. Rein deterministisch aus den Daten.
List<Badge> computeBadges(SpritzStats s, int year,
    {Set<String> cheersDays = const {}}) {
  final out = <Badge>[];

  // --- Tages-Streak: erreicht an dem Tag, an dem der Lauf die Länge erreicht
  final bestDaily = s.longestDailyStreak(year);
  for (final t in _dailyTiers) {
    Day? on;
    for (final r in s.dailyRuns) {
      if (r.length < t.target) continue;
      final d = r.start.addDays(t.target - 1);
      if (d.year == year) {
        on = d;
        break;
      }
      // Lauf aus dem Vorjahr, der ins Jahr hineinreicht, zählt mit seinem
      // Teil im Jahr
      final end = r.start.addDays(r.length - 1);
      if (r.start.year < year && end.year >= year) {
        final inYear = Day(year, 1, 1).addDays(t.target - 1);
        if (inYear <= end) {
          on = inYear;
          break;
        }
      }
    }
    out.add(Badge(
      id: 'daily_${t.target}',
      title: t.title,
      description: '${t.target} Tage am Stück mindestens ein Spritz',
      emoji: t.emoji,
      tier: t.tier,
      category: BadgeCategory.daily,
      achievedOn: on,
      progress: on != null ? t.target : bestDaily.clamp(0, t.target),
      target: t.target,
    ));
  }

  // --- Wochen-Streak
  final bestWeekly = s.longestWeeklyStreak(year);
  for (final t in _weeklyTiers) {
    Day? on;
    for (final r in s.weeklyRuns) {
      if (r.length < t.target) continue;
      final weekStart = r.start.addDays(7 * (t.target - 1));
      // erreicht am ersten Spritz-Tag in dieser Woche
      Day? first;
      for (var i = 0; i < 7; i++) {
        final d = weekStart.addDays(i);
        if ((s.perDay[d] ?? 0) > 0) {
          first = d;
          break;
        }
      }
      if (first != null && first.year == year) {
        on = first;
        break;
      }
    }
    out.add(Badge(
      id: 'weekly_${t.target}',
      title: t.title,
      description: '${t.target} Wochen am Stück mindestens ein Spritz',
      emoji: t.emoji,
      tier: t.tier,
      category: BadgeCategory.weekly,
      achievedOn: on,
      progress: on != null ? t.target : bestWeekly.clamp(0, t.target),
      target: t.target,
    ));
  }

  // --- Meilensteine (Jahressumme)
  final yearDrinks = s.drinksInYear(year).toList()
    ..sort((a, b) => a.drunkAt.compareTo(b.drunkAt));
  for (final t in _milestones) {
    final on = yearDrinks.length >= t.target
        ? yearDrinks[t.target - 1].day
        : null;
    out.add(Badge(
      id: 'milestone_${t.target}',
      title: t.title,
      description: t.target == 1
          ? 'Der erste Spritz des Jahres'
          : '${t.target} Spritz in einem Jahr',
      emoji: t.emoji,
      tier: t.tier,
      category: BadgeCategory.milestone,
      achievedOn: on,
      progress: yearDrinks.length.clamp(0, t.target),
      target: t.target,
    ));
  }

  // --- Spezialabzeichen
  Badge special(String id, String title, String desc, String emoji, Day? on,
          {int progress = 0, int target = 1}) =>
      Badge(
        id: id,
        title: title,
        description: desc,
        emoji: emoji,
        tier: BadgeTier.special,
        category: BadgeCategory.special,
        achievedOn: on,
        progress: on != null ? target : progress,
        target: target,
      );

  Day? firstWhere(bool Function(Drink d) test) {
    for (final d in yearDrinks) {
      if (test(d)) return d.day;
    }
    return null;
  }

  out.add(special('aperitivo', 'Aperitivo-Time',
      'Ein Spritz zwischen 17 und 19 Uhr', '🕔',
      firstWhere((d) => d.drunkAt.hour >= 17 && d.drunkAt.hour < 19)));

  out.add(special('sommeranfang', 'Sommeranfang',
      'Ein Spritz am 21. Juni', '🌞',
      firstWhere((d) => d.day.month == 6 && d.day.day == 21)));

  out.add(special('silvester', 'Silvester-Spritz',
      'Ein Spritz am 31. Dezember', '🎆',
      firstWhere((d) => d.day.month == 12 && d.day.day == 31)));

  final firstOfYear = yearDrinks.isEmpty ? null : yearDrinks.first.day;
  out.add(special('fruehstarter', 'Frühstarter',
      'Der erste Spritz des Jahres noch im Januar', '🐣',
      firstOfYear != null && firstOfYear.month == 1 ? firstOfYear : null));

  // Wochenend-Krieger: Freitag, Samstag und Sonntag desselben Wochenendes
  Day? weekend;
  for (final d in yearDrinks) {
    if (d.day.weekday != 5) continue;
    final sat = d.day.addDays(1), sun = d.day.addDays(2);
    if ((s.perDay[sat] ?? 0) > 0 && (s.perDay[sun] ?? 0) > 0) {
      weekend = sun;
      break;
    }
  }
  out.add(special('wochenende', 'Wochenend-Krieger',
      'Freitag, Samstag und Sonntag – ein ganzes Spritz-Wochenende', '🎉',
      weekend));

  final cheers = cheersDays
      .map(Day.parse)
      .where((d) => d.year == year)
      .toList()
    ..sort();
  out.add(special('cheers', 'Cheers!',
      'Ein Spritz, während ein Freund aus deiner Gruppe auch gerade trinkt',
      '🥂', cheers.isEmpty ? null : cheers.first));

  // Entdecker: an 5 verschiedenen Orten
  final placeNames = <String>{};
  Day? explorer;
  for (final d in yearDrinks) {
    if (d.place == null || d.place!.isEmpty) continue;
    placeNames.add(d.place!);
    if (placeNames.length == 5) {
      explorer = d.day;
      break;
    }
  }
  out.add(special('entdecker', 'Entdecker',
      'Spritz an 5 verschiedenen Orten (Ortsfunktion nötig)', '🧭', explorer,
      progress: placeNames.length.clamp(0, 5), target: 5));

  // Sonntagsritual: 4 Sonntage hintereinander
  Day? sundays;
  for (final r in s.weeklyRuns) {
    var streak = 0;
    for (var i = 0; i < r.length; i++) {
      final sun = r.start.addDays(7 * i + 6);
      if ((s.perDay[sun] ?? 0) > 0) {
        streak++;
        if (streak == 4 && sun.year == year) {
          sundays = sun;
          break;
        }
      } else {
        streak = 0;
      }
    }
    if (sundays != null) break;
  }
  out.add(special('sonntag', 'Sonntagsritual',
      '4 Sonntage hintereinander ein Spritz', '⛪', sundays));

  return out;
}
