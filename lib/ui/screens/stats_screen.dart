import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../logic/day_utils.dart';
import '../../logic/stats.dart';
import '../../state/app_state.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/fun_facts.dart';
import 'places_screen.dart';
import 'wrapped_screen.dart';

enum RangePreset { week, month, quarter, year, all, custom }

extension on RangePreset {
  String get label => switch (this) {
        RangePreset.week => '7 Tage',
        RangePreset.month => '30 Tage',
        RangePreset.quarter => '3 Monate',
        RangePreset.year => 'Jahr',
        RangePreset.all => 'Alles',
        RangePreset.custom => 'Zeitraum …',
      };
}

int isoWeek(Day d) {
  final thursday = d.addDays(4 - d.weekday);
  return (thursday.dayOfYear - 1) ~/ 7 + 1;
}

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  RangePreset _preset = RangePreset.month;
  Grouping? _grouping; // null = automatisch
  Day? _customFrom;
  Day? _customTo;
  int? _year;

  (Day, Day) _range(SpritzStats st) {
    final t = st.today;
    return switch (_preset) {
      RangePreset.week => (t.addDays(-6), t),
      RangePreset.month => (t.addDays(-29), t),
      RangePreset.quarter => (t.addDays(-90), t),
      RangePreset.year => (Day(t.year, 1, 1), Day(t.year, 12, 31)),
      RangePreset.all => (st.firstDay() ?? Day(t.year, 1, 1), t),
      RangePreset.custom => (_customFrom ?? t.addDays(-29), _customTo ?? t),
    };
  }

  Grouping _autoGrouping(Day from, Day to) {
    final days = to.difference(from) + 1;
    if (days <= 31) return Grouping.day;
    if (days <= 190) return Grouping.week;
    return Grouping.month;
  }

  Future<void> _pickCustom(SpritzStats st) async {
    final first = st.firstDay() ?? Day(st.today.year, 1, 1);
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(first.year - 1, 1, 1),
      lastDate: st.today.asLocalDate,
      initialDateRange: DateTimeRange(
        start: (_customFrom ?? st.today.addDays(-29)).asLocalDate,
        end: (_customTo ?? st.today).asLocalDate,
      ),
      helpText: 'Zeitraum wählen',
    );
    if (r == null) return;
    setState(() {
      _preset = RangePreset.custom;
      _customFrom = Day.fromDateTime(r.start);
      _customTo = Day.fromDateTime(r.end);
    });
  }

  String _label(Bucket b, Grouping g, int days) => switch (g) {
        Grouping.day => days <= 7
            ? DateFormat.E('de_DE').format(b.start.asLocalDate)
            : '${b.start.day}.${b.start.month}.',
        Grouping.week => 'KW${isoWeek(b.start)}',
        Grouping.month =>
          b.start.year == DateTime.now().year
              ? DateFormat('MMM', 'de_DE').format(b.start.asLocalDate)
              : DateFormat('MMM yy', 'de_DE').format(b.start.asLocalDate),
      };

  String _describe(Bucket b, Grouping g) => switch (g) {
        Grouping.day => fmtWeekdayDate(b.start.asLocalDate),
        Grouping.week =>
          'KW ${isoWeek(b.start)} (${fmtDateShort(b.start.asLocalDate)}–${fmtDateShort(b.end.asLocalDate)})',
        Grouping.month =>
          DateFormat('MMMM y', 'de_DE').format(b.start.asLocalDate),
      };

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final st = s.stats;
    final (from, to) = _range(st);
    final g = _grouping ?? _autoGrouping(from, to);
    final buckets = st.buckets(from, to, g);
    final effectiveTo = to > st.today ? st.today : to;
    final total = st.countBetween(from, effectiveTo);
    final days = effectiveTo.difference(from) + 1;
    final year = _year ?? st.currentYear;
    final years = st.years;

    return Scaffold(
      appBar: AppBar(title: const Text('Statistik')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final p in RangePreset.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(p == RangePreset.custom && _customFrom != null
                        ? '${fmtDateShort(_customFrom!.asLocalDate)}–${fmtDateShort(_customTo!.asLocalDate)}'
                        : p.label),
                    selected: _preset == p,
                    onSelected: (_) => p == RangePreset.custom
                        ? _pickCustom(st)
                        : setState(() => _preset = p),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          SectionCard(
            title: 'Konsum in Gläsern',
            subtitle:
                '${fmtDate(from.asLocalDate)} – ${fmtDate(to.asLocalDate)}',
            trailing: SegmentedButton<Grouping>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [
                ButtonSegment(value: Grouping.day, label: Text('Tag')),
                ButtonSegment(value: Grouping.week, label: Text('Wo')),
                ButtonSegment(value: Grouping.month, label: Text('Mon')),
              ],
              selected: {g},
              onSelectionChanged: (v) => setState(() => _grouping = v.first),
            ),
            child: Column(children: [
              GlassChart(
                buckets: buckets,
                labelFor: (b, _) => _label(b, g, days),
                describe: (b) => _describe(b, g),
              ),
              const SizedBox(height: 12),
              Row(children: [
                _mini(context, 'Gesamt', '$total'),
                _mini(context, 'Ø / Tag', fmtAvg(days <= 0 ? 0 : total / days)),
                _mini(context, 'Liter', fmt1(s.litres(total))),
                _mini(context, 'Kosten', fmtEur(s.euros(total))),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Text('Jahr', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(width: 12),
            DropdownButton<int>(
              value: year,
              underline: const SizedBox(),
              items: [
                for (final y in years)
                  DropdownMenuItem(value: y, child: Text('$y'))
              ],
              onChanged: (v) => setState(() => _year = v),
            ),
            const Spacer(),
            if (s.wrappedYear == year)
              TextButton.icon(
                icon: const Text('🎁'),
                label: const Text('Wrapped'),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => WrappedScreen(year: year))),
              ),
          ]),
          const SizedBox(height: 6),
          SectionCard(
            title: 'Spritz-Kalender $year',
            subtitle:
                '${st.activeDays(year)} Spritz-Tage · ${st.countInYear(year)} Spritz',
            child: YearHeatmap(year: year, perDay: st.perDay, today: st.today),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Nach Monat',
            child: DistributionBars(
              values: st.perMonth(year),
              labels: const ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Nach Wochentag',
            child: DistributionBars(
              values: st.perWeekday(year),
              labels: const ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Nach Uhrzeit',
            subtitle: 'Wann schmeckt der Spritz am besten?',
            child: DistributionBars(
              values: st.perHour(year),
              labels: [for (var h = 0; h < 24; h++) h % 3 == 0 ? '$h' : ''],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Jahresarchiv',
            child: Column(children: [
              for (final y in years)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(child: Text('${y % 100}')),
                  title: Text('$y'),
                  subtitle: Text(
                      'Ø ${fmtAvg(st.avgPerDay(y))} pro Tag · längste Streak ${plural(st.longestDailyStreak(y), 'Tag', 'Tage')}'),
                  trailing: Text('${st.countInYear(y)}',
                      style: Theme.of(context).textTheme.headlineSmall),
                  onTap: () => setState(() => _year = y),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          FunFactsCard(count: st.countInYear(year), title: 'Konsum-Vergleich $year'),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Text('📍', style: TextStyle(fontSize: 26)),
              title: const Text('Deine Spritz-Orte'),
              subtitle: Text(s.settings.locationEnabled
                  ? '${st.places(year).length} Orte in $year'
                  : 'Ortsfunktion ist aus – in den Einstellungen aktivieren'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => PlacesScreen(year: year))),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mini(BuildContext context, String label, String value) => Expanded(
        child: Column(children: [
          Text(value,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ]),
      );
}
