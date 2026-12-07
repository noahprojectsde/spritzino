import 'package:flutter_test/flutter_test.dart';
import 'package:spritzino/data/models.dart';
import 'package:spritzino/logic/badges.dart';
import 'package:spritzino/logic/day_utils.dart';
import 'package:spritzino/logic/stats.dart';
import 'package:spritzino/services/csv_service.dart';
import 'package:spritzino/services/update_service.dart';

var _n = 0;
Drink drinkAt(DateTime t, {int boundary = 5, String? place}) => Drink(
      id: 'd${_n++}',
      drunkAt: t,
      day: spritzDayOf(t, boundary),
      createdAt: t,
      place: place,
      lat: place == null ? null : 48.1,
      lon: place == null ? null : 11.5,
    );

List<Drink> daily(Day from, int days, {int hour = 18}) => [
      for (var i = 0; i < days; i++)
        drinkAt(from.addDays(i).asLocalDate.add(Duration(hours: hour)))
    ];

void main() {
  group('Spritz-Tag', () {
    test('Tagesgrenze 5 Uhr: 1:30 Uhr zählt zum Vortag', () {
      expect(spritzDayOf(DateTime(2026, 7, 11, 1, 30), 5), const Day(2026, 7, 10));
      expect(spritzDayOf(DateTime(2026, 7, 11, 5, 0), 5), const Day(2026, 7, 11));
    });
    test('Neujahrsnacht zählt noch zum alten Jahr', () {
      expect(spritzDayOf(DateTime(2027, 1, 1, 0, 30), 5), const Day(2026, 12, 31));
    });
    test('Tagesgrenze 0 = Mitternacht', () {
      expect(spritzDayOf(DateTime(2026, 7, 11, 0, 10), 0), const Day(2026, 7, 11));
    });
    test('Wochenstart und Tagesnummer', () {
      expect(const Day(2026, 12, 6).weekStart, const Day(2026, 11, 30));
      expect(const Day(2026, 12, 31).dayOfYear, 365);
      expect(daysInYear(2028), 366);
    });
  });

  group('Statistik', () {
    final today = const Day(2026, 3, 10);

    test('Jahreszahl, Ø pro Tag und letzte 30 Tage', () {
      final drinks = [
        ...daily(const Day(2025, 12, 30), 2), // Vorjahr
        ...daily(const Day(2026, 3, 1), 10),
      ];
      final s = SpritzStats(drinks, today: today);
      expect(s.yearCount, 10);
      expect(s.daysElapsed(2026), 69); // 31 + 28 + 10
      expect(s.avgPerDay(2026), closeTo(10 / 69, 1e-9));
      expect(s.last30, 10);
      expect(s.countInYear(2025), 2);
    });

    test('Tages-Streak bleibt bis Tagesende bestehen', () {
      final s1 = SpritzStats(daily(const Day(2026, 3, 5), 5), today: today);
      expect(s1.currentDailyStreak, 5); // 5.–9.3., heute noch offen
      expect(s1.dailyStreakAtRisk, isTrue);
      final s2 = SpritzStats(daily(const Day(2026, 3, 1), 7), today: today);
      expect(s2.currentDailyStreak, 0); // 1.–7.3., 8. und 9. fehlen
      expect(s2.longestDailyStreak(), 7);
    });

    test('Wochen-Streak', () {
      final drinks = [
        for (var w = 0; w < 5; w++)
          drinkAt(const Day(2026, 2, 9).addDays(7 * w).asLocalDate.add(const Duration(hours: 20)))
      ];
      final s = SpritzStats(drinks, today: today);
      expect(s.currentWeeklyStreak, 5);
    });

    test('Buckets nach Woche summieren korrekt', () {
      final s = SpritzStats(daily(const Day(2026, 3, 1), 10), today: today);
      final b = s.buckets(const Day(2026, 3, 1), today, Grouping.week);
      expect(b.fold<int>(0, (a, x) => a + x.count), 10);
    });
  });

  group('Abzeichen', () {
    test('7-Tage-Streak schaltet Bronze und Silber frei, nicht Gold', () {
      final s = SpritzStats(daily(const Day(2026, 6, 1), 7),
          today: const Day(2026, 6, 20));
      final badges = {for (final b in computeBadges(s, 2026)) b.id: b};
      expect(badges['daily_3']!.achievedOn, const Day(2026, 6, 3));
      expect(badges['daily_7']!.achievedOn, const Day(2026, 6, 7));
      expect(badges['daily_14']!.achieved, isFalse);
      expect(badges['daily_14']!.progress, 7);
      expect(badges['milestone_1']!.achieved, isTrue);
      expect(badges['fruehstarter']!.achieved, isFalse);
    });

    test('Spezialabzeichen', () {
      final drinks = [
        drinkAt(DateTime(2026, 6, 21, 17, 30)), // Sommeranfang + Aperitivo
        drinkAt(DateTime(2026, 6, 26, 20)), // Fr
        drinkAt(DateTime(2026, 6, 27, 20)), // Sa
        drinkAt(DateTime(2026, 6, 28, 20)), // So
      ];
      final s = SpritzStats(drinks, today: const Day(2026, 7, 1));
      final b = {for (final x in computeBadges(s, 2026, cheersDays: {'2026-06-27'})) x.id: x};
      expect(b['sommeranfang']!.achieved, isTrue);
      expect(b['aperitivo']!.achieved, isTrue);
      expect(b['wochenende']!.achievedOn, const Day(2026, 6, 28));
      expect(b['cheers']!.achieved, isTrue);
      expect(b['silvester']!.achieved, isFalse);
    });

    test('Ränge', () {
      expect(rankFor(0).title, 'Prosecco-Praktikant');
      expect(rankFor(57).title, 'Spritz-Sommelier');
      expect(nextRank(57)!.min, 100);
      expect(nextRank(500), isNull);
    });
  });

  test('CSV-Export und -Import sind verlustfrei', () {
    final drinks = [
      drinkAt(DateTime(2026, 5, 1, 19, 15), place: 'Isarufer; München'),
      drinkAt(DateTime(2026, 5, 2, 1, 15)),
    ];
    final back = CsvService.decode(CsvService.encode(drinks), 5);
    expect(back.length, 2);
    expect(back[0].id, drinks[0].id);
    expect(back[0].drunkAt, drinks[0].drunkAt);
    expect(back[1].day, const Day(2026, 5, 1));
    expect(back[0].place, 'Isarufer, München');
  });

  test('Versionsvergleich für Update-Hinweis', () {
    expect(UpdateService.isNewer('1.0.2', '1.0.1'), isTrue);
    expect(UpdateService.isNewer('1.1.0', '1.0.9'), isTrue);
    expect(UpdateService.isNewer('1.0.10', '1.0.9'), isTrue);
    expect(UpdateService.isNewer('1.0.1', '1.0.1'), isFalse);
    expect(UpdateService.isNewer('1.0.0', '1.0.1'), isFalse);
    expect(UpdateService.isNewer('', '1.0.1'), isFalse);
  });
}
