import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

final _dec1 = NumberFormat('#,##0.0', 'de_DE');
final _dec2 = NumberFormat('#,##0.00', 'de_DE');
final _int = NumberFormat('#,##0', 'de_DE');
final _eur = NumberFormat.currency(locale: 'de_DE', symbol: '€');

String fmt1(num v) => _dec1.format(v);
String fmt2(num v) => _dec2.format(v);
String fmtInt(num v) => _int.format(v);

/// Durchschnitt: bei kleinen Werten mehr Nachkommastellen statt "0,00"
String fmtAvg(num v) {
  if (v == 0) return '0';
  if (v < 0.1) return NumberFormat('0.000', 'de_DE').format(v);
  return _dec2.format(v);
}
String fmtEur(num v) => _eur.format(v);
String fmtDate(DateTime d) => DateFormat('d. MMM y', 'de_DE').format(d);
String fmtDateShort(DateTime d) => DateFormat('d.M.', 'de_DE').format(d);
String fmtTime(DateTime d) => DateFormat('HH:mm', 'de_DE').format(d);
String fmtWeekdayDate(DateTime d) =>
    DateFormat('EEEE, d. MMMM', 'de_DE').format(d);

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.emoji,
    this.hint,
    this.accent,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData? icon;
  final String? emoji;
  final String? hint;
  final Color? accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = accent ?? cs.primary;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                if (emoji != null)
                  Text(emoji!, style: const TextStyle(fontSize: 18))
                else if (icon != null)
                  Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: cs.onSurfaceVariant)),
                ),
              ]),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: playfair(26, color: color)),
              ),
              if (hint != null)
                Text(hint!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: cs.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.subtitle,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 16),
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: t.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant)),
                  ],
                ),
              ),
              ?trailing,
            ]),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

void showSnack(BuildContext context, String text,
    {String? actionLabel, VoidCallback? onAction, Duration? duration}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(text),
    duration: duration ?? const Duration(seconds: 3),
    persist: false, // auch mit Aktion nach [duration] ausblenden
    action: actionLabel != null
        ? SnackBarAction(label: actionLabel, onPressed: onAction ?? () {})
        : null,
  ));
}

Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? initial,
  String? hint,
  String? helper,
  String confirm = 'Speichern',
  int? maxLength,
  TextCapitalization capitalization = TextCapitalization.sentences,
}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLength: maxLength,
        textCapitalization: capitalization,
        decoration: InputDecoration(hintText: hint, helperText: helper),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(confirm)),
      ],
    ),
  );
}

Future<bool> confirmDialog(BuildContext context,
    {required String title,
    required String message,
    String confirm = 'OK',
    bool destructive = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen')),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return r ?? false;
}

class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.emoji, required this.text});
  final String emoji;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          Text(emoji, style: const TextStyle(fontSize: 40)),
          const SizedBox(height: 8),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
      );
}

const spritzOrange = SpritzColors.orange;

/// „1 Tag“ / „3 Tage“ – Zahl mit passender Einzahl oder Mehrzahl.
String plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';
