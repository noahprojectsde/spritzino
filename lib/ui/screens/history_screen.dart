import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../data/models.dart';
import '../../logic/day_utils.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  Future<void> _addPast(BuildContext context) async {
    final s = context.read<AppState>();
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(AppConfig.maxBackfill),
      lastDate: now,
      helpText: 'Spritz nachtragen',
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(now));
    if (time == null || !context.mounted) return;
    final r = await s.addDrink(
        at: DateTime(date.year, date.month, date.day, time.hour, time.minute));
    if (!context.mounted) return;
    showSnack(
        context,
        switch (r.outcome) {
          AddOutcome.added => 'Nachgetragen 🍊',
          AddOutcome.rateLimited => 'Zu nah an anderen Einträgen (max. 2 in 5 Min.)',
          AddOutcome.tooOld => 'Nachtragen geht nur bis 3 Tage zurück.',
          AddOutcome.future => 'Dieser Zeitpunkt liegt in der Zukunft.',
        });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final drinks = s.drinks.reversed.toList();
    final byDay = <Day, List<Drink>>{};
    for (final d in drinks) {
      byDay.putIfAbsent(d.day, () => []).add(d);
    }
    final days = byDay.keys.toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Verlauf')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.more_time),
        label: const Text('Nachtragen'),
        onPressed: () => _addPast(context),
      ),
      body: drinks.isEmpty
          ? const EmptyHint(emoji: '🍊', text: 'Noch keine Spritz eingetragen.')
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
              itemCount: days.length,
              itemBuilder: (context, i) {
                final day = days[i];
                final list = byDay[day]!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 16, 8, 6),
                      child: Text(
                        '${fmtWeekdayDate(day.asLocalDate)} · ${list.length} Spritz',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                    Card(
                      child: Column(children: [
                        for (final d in list) _DrinkTile(drink: d),
                      ]),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _DrinkTile extends StatelessWidget {
  const _DrinkTile({required this.drink});
  final Drink drink;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final cs = Theme.of(context).colorScheme;
    final sync = switch (drink.syncState) {
      SyncState.synced => (Icons.cloud_done_outlined, 'online gezählt'),
      SyncState.pending => (Icons.cloud_upload_outlined, 'wartet auf Upload'),
      SyncState.rejected => (Icons.cloud_off_outlined, 'nur lokal (Server hat abgelehnt)'),
    };
    return Dismissible(
      key: ValueKey(drink.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: cs.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: Icon(Icons.delete, color: cs.onError),
      ),
      confirmDismiss: (_) => confirmDialog(context,
          title: 'Eintrag löschen?',
          message:
              'Spritz vom ${fmtWeekdayDate(drink.drunkAt)}, ${fmtTime(drink.drunkAt)} wird entfernt.',
          confirm: 'Löschen',
          destructive: true),
      onDismissed: (_) => s.deleteDrink(drink),
      child: ListTile(
        leading: const Text('🍹', style: TextStyle(fontSize: 22)),
        title: Text('${fmtTime(drink.drunkAt)} Uhr'
            '${drink.backfilled ? ' · nachgetragen' : ''}'),
        subtitle: drink.place != null
            ? Text('📍 ${drink.place}')
            : (drink.hasLocation ? const Text('📍 Ort gespeichert') : null),
        trailing: s.onlineEnabled
            ? Tooltip(
                message: sync.$2,
                child: Icon(sync.$1, size: 18, color: cs.outline))
            : null,
        onLongPress: drink.hasLocation
            ? () async {
                final name = await promptText(context,
                    title: 'Ort benennen', initial: drink.place, maxLength: 60);
                if (name != null) await s.renamePlace(drink, name);
              }
            : null,
      ),
    );
  }
}
