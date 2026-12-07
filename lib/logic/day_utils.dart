/// Hilfsfunktionen für "Spritz-Tage".
///
/// Ein Spritz-Tag beginnt nicht um Mitternacht, sondern zur einstellbaren
/// Tagesgrenze (Standard 5 Uhr). Ein Spritz um 1:30 Uhr zählt also noch zum
/// Vorabend. Tage werden als `Day` (reines Datum ohne Zeitzone) behandelt.
library;

class Day implements Comparable<Day> {
  final int year;
  final int month;
  final int day;
  const Day(this.year, this.month, this.day);

  factory Day.fromDateTime(DateTime d) => Day(d.year, d.month, d.day);

  /// Normalisiert z. B. Day(2026, 1, 0) -> 31.12.2025
  factory Day.normalized(int y, int m, int d) =>
      Day.fromDateTime(DateTime.utc(y, m, d));

  static Day parse(String key) {
    final p = key.split('-');
    return Day(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  DateTime get _utc => DateTime.utc(year, month, day);
  DateTime get asLocalDate => DateTime(year, month, day);

  /// Fortlaufende Tagesnummer (für Differenzen)
  int get ordinal => _utc.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  int difference(Day other) => ordinal - other.ordinal;

  Day addDays(int n) => Day.normalized(year, month, day + n);

  /// 1 = Montag … 7 = Sonntag
  int get weekday => _utc.weekday;

  /// Montag der (ISO-)Woche
  Day get weekStart => addDays(1 - weekday);

  int get dayOfYear => difference(Day(year, 1, 1)) + 1;

  String get key =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  @override
  int compareTo(Day other) => ordinal.compareTo(other.ordinal);
  bool operator <(Day o) => ordinal < o.ordinal;
  bool operator <=(Day o) => ordinal <= o.ordinal;
  bool operator >(Day o) => ordinal > o.ordinal;
  bool operator >=(Day o) => ordinal >= o.ordinal;

  @override
  bool operator ==(Object other) =>
      other is Day &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => key;
}

/// Logischer Spritz-Tag eines lokalen Zeitpunkts.
Day spritzDayOf(DateTime local, int boundaryHour) {
  final shifted = DateTime(
      local.year, local.month, local.day, local.hour - boundaryHour, local.minute);
  return Day.fromDateTime(shifted);
}

int daysInYear(int year) => Day(year + 1, 1, 1).difference(Day(year, 1, 1));
