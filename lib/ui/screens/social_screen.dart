import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../config.dart';
import '../../services/online_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../widgets/common.dart';
import 'group_screen.dart';

class SocialScreen extends StatelessWidget {
  const SocialScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!s.onlineConfigured) {
      return Scaffold(
        appBar: AppBar(title: const Text('Freunde')),
        body: const EmptyHint(
          emoji: '📡',
          text:
              'Diese Version wurde ohne Server-Anbindung gebaut. Ranglisten und Gruppen sind deaktiviert.',
        ),
      );
    }
    if (!s.onlineEnabled || !s.hasProfile) {
      return Scaffold(
        appBar: AppBar(title: const Text('Freunde')),
        body: const ProfileSetup(),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Freunde'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Global'),
            Tab(text: 'Gruppen'),
          ]),
        ),
        body: const TabBarView(children: [GlobalBoard(), GroupsList()]),
      ),
    );
  }
}

/// Nutzernamen anlegen (Teilnahme an Ranglisten/Gruppen)
class ProfileSetup extends StatefulWidget {
  const ProfileSetup({super.key, this.onDone, this.compact = false});
  final VoidCallback? onDone;
  final bool compact;

  @override
  State<ProfileSetup> createState() => _ProfileSetupState();
}

class _ProfileSetupState extends State<ProfileSetup> {
  final _ctrl = TextEditingController();
  String? _error;
  bool _busy = false;

  static final _valid = RegExp(r'^[A-Za-z0-9_.ÄÖÜäöüß-]{3,20}$');

  Future<void> _submit() async {
    final name = _ctrl.text.trim();
    if (!_valid.hasMatch(name)) {
      setState(() => _error = '3–20 Zeichen, nur Buchstaben, Zahlen, _ . -');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final s = context.read<AppState>();
    if (!s.onlineEnabled) await s.enableOnline();
    final err = await s.createProfile(name);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
    if (err == null) widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.all(24),
      shrinkWrap: widget.compact,
      physics: widget.compact ? const NeverScrollableScrollPhysics() : null,
      children: [
        if (!widget.compact) ...[
          const Text('🏆', textAlign: TextAlign.center, style: TextStyle(fontSize: 56)),
          const SizedBox(height: 8),
          Text('Mach mit beim Spritz-Ranking!',
              textAlign: TextAlign.center,
              style: playfair(26, color: SpritzColors.orange)),
          const SizedBox(height: 8),
          const Text(
            'Wähle einen Nutzernamen. Er erscheint in der globalen Rangliste und in deinen Gruppen. '
            'Hochgeladen werden nur Zeitpunkte deiner Spritz – keine Orte, keine Kontaktdaten.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
        ],
        TextField(
          controller: _ctrl,
          maxLength: 20,
          textCapitalization: TextCapitalization.none,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: 'Nutzername',
            prefixText: '@',
            errorText: _error,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Los geht’s'),
        ),
        if (!widget.compact && s.lastSyncError != null) ...[
          const SizedBox(height: 12),
          Text(s.lastSyncError!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
        if (!widget.compact) ...[
          const SizedBox(height: 20),
          TextButton.icon(
            icon: const Icon(Icons.login),
            label: const Text('Ich habe schon ein Konto (Google)'),
            onPressed: () async {
              if (!s.onlineEnabled) await s.enableOnline();
              final err = await s.signInWithGoogle();
              if (err != null && context.mounted) showSnack(context, err);
            },
          ),
        ],
      ],
    );
  }
}

class _YearToggle extends StatelessWidget {
  const _YearToggle({required this.allTime, required this.onChanged});
  final bool allTime;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: false, label: Text('${DateTime.now().year}')),
          const ButtonSegment(value: true, label: Text('Ewig')),
        ],
        selected: {allTime},
        onSelectionChanged: (v) => onChanged(v.first),
      );
}

class LeaderboardList extends StatelessWidget {
  const LeaderboardList({
    super.key,
    required this.entries,
    this.onCheers,
    this.header,
  });
  final List<LeaderboardEntry> entries;
  final void Function(LeaderboardEntry e)? onCheers;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sorted = [...entries];
    // eigener Eintrag außerhalb der Top-Liste ans Ende
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: sorted.length + 1,
      separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 12 : 6),
      itemBuilder: (context, i) {
        if (i == 0) return header ?? const SizedBox.shrink();
        final e = sorted[i - 1];
        final gap = i > 1 && e.rank > sorted[i - 2].rank + 1 && e.isMe;
        final medal = switch (e.rank) { 1 => '🥇', 2 => '🥈', 3 => '🥉', _ => null };
        return Column(children: [
          if (gap) const Text('⋮'),
          Card(
            color: e.isMe ? cs.primary.withValues(alpha: 0.14) : null,
            child: ListTile(
              leading: SizedBox(
                width: 40,
                child: Center(
                  child: medal != null
                      ? Text(medal, style: const TextStyle(fontSize: 26))
                      : Text('#${e.rank}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              title: Row(children: [
                Flexible(
                  child: Text(e.isMe ? '${e.name} (du)' : e.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                if (e.drinkingNow) const Text(' 🍹'),
              ]),
              subtitle: e.subtitle != null ? Text(e.subtitle!) : null,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (onCheers != null && e.drinkingNow && !e.isMe)
                  IconButton(
                    tooltip: 'Prost!',
                    icon: const Text('🥂', style: TextStyle(fontSize: 20)),
                    onPressed: () => onCheers!(e),
                  ),
                Text('${e.total}',
                    style: playfair(22, color: cs.primary)),
              ]),
            ),
          ),
        ]);
      },
    );
  }
}

class GlobalBoard extends StatefulWidget {
  const GlobalBoard({super.key});
  @override
  State<GlobalBoard> createState() => _GlobalBoardState();
}

class _GlobalBoardState extends State<GlobalBoard>
    with AutomaticKeepAliveClientMixin {
  bool _allTime = false;
  Future<List<LeaderboardEntry>>? _future;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final s = context.read<AppState>();
    _future = s.syncNow().then((_) =>
        s.online.globalLeaderboard(_allTime ? null : DateTime.now().year));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: () async {
        setState(_load);
        await _future;
      },
      child: FutureBuilder<List<LeaderboardEntry>>(
        future: _future,
        builder: (context, snap) {
          final header = Column(children: [
            _YearToggle(
                allTime: _allTime,
                onChanged: (v) => setState(() {
                      _allTime = v;
                      _load();
                    })),
            const SizedBox(height: 8),
            Text('Top 100 weltweit',
                style: Theme.of(context).textTheme.bodySmall),
          ]);
          if (snap.connectionState != ConnectionState.done) {
            return ListView(children: [
              Padding(padding: const EdgeInsets.all(16), child: header),
              const Center(child: CircularProgressIndicator()),
            ]);
          }
          if (snap.hasError) {
            return ListView(children: [
              Padding(padding: const EdgeInsets.all(16), child: header),
              EmptyHint(emoji: '📡', text: friendlyError(snap.error!)),
            ]);
          }
          final list = snap.data!;
          if (list.isEmpty) {
            return ListView(children: [
              Padding(padding: const EdgeInsets.all(16), child: header),
              const EmptyHint(
                  emoji: '🍊', text: 'Noch keine Einträge – trink den ersten Spritz!'),
            ]);
          }
          return LeaderboardList(entries: list, header: header);
        },
      ),
    );
  }
}

class GroupsList extends StatefulWidget {
  const GroupsList({super.key});
  @override
  State<GroupsList> createState() => _GroupsListState();
}

class _GroupsListState extends State<GroupsList>
    with AutomaticKeepAliveClientMixin {
  Future<List<GroupInfo>>? _future;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _future = context.read<AppState>().online.myGroups();

  Future<void> _create() async {
    final name = await promptText(context,
        title: 'Neue Gruppe', hint: 'z. B. Spritz-Crew Isar', maxLength: 40,
        confirm: 'Erstellen');
    if (name == null || name.trim().isEmpty || !mounted) return;
    try {
      final id = await context.read<AppState>().online.createGroup(name.trim());
      if (!mounted) return;
      setState(_load);
      final groups = await _future!;
      final g = groups.where((x) => x.id == id).firstOrNull;
      if (g != null && mounted) {
        await _showInvite(context, g);
        if (mounted) setState(_load);
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _join() async {
    final code = await promptText(context,
        title: 'Gruppe beitreten',
        hint: 'Einladungscode, z. B. K7QX2M',
        maxLength: 6,
        confirm: 'Beitreten',
        capitalization: TextCapitalization.characters);
    if (code == null || code.trim().isEmpty || !mounted) return;
    try {
      await context.read<AppState>().online.joinGroup(code.trim());
      if (!mounted) return;
      showSnack(context, 'Willkommen in der Gruppe! 🥂');
      setState(_load);
      context.read<AppState>().refreshLive();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: () async {
        setState(_load);
        await _future;
      },
      child: FutureBuilder<List<GroupInfo>>(
        future: _future,
        builder: (context, snap) {
          final actions = Row(children: [
            Expanded(
              child: FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Gruppe erstellen'),
                  onPressed: _create),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                  icon: const Icon(Icons.vpn_key_outlined),
                  label: const Text('Code eingeben'),
                  onPressed: _join),
            ),
          ]);
          final children = <Widget>[actions, const SizedBox(height: 16)];
          if (snap.connectionState != ConnectionState.done) {
            children.add(const Center(child: CircularProgressIndicator()));
          } else if (snap.hasError) {
            children.add(EmptyHint(emoji: '📡', text: friendlyError(snap.error!)));
          } else if (snap.data!.isEmpty) {
            children.add(const EmptyHint(
                emoji: '👯',
                text:
                    'Noch keine Gruppe. Erstelle eine und teile den Einladungscode mit deinen Freunden!'));
          } else {
            for (final g in snap.data!) {
              children.add(Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: SpritzColors.orange,
                    foregroundColor: Colors.white,
                    child: Text(g.name.characters.first.toUpperCase()),
                  ),
                  title: Text(g.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      '${g.memberCount} Mitglieder${g.myAlias != null ? ' · du bist „${g.myAlias}“' : ''}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(context,
                        MaterialPageRoute(builder: (_) => GroupScreen(group: g)));
                    if (mounted) setState(_load);
                  },
                ),
              ));
              children.add(const SizedBox(height: 8));
            }
          }
          return ListView(
              padding: const EdgeInsets.all(16), children: children);
        },
      ),
    );
  }
}

Future<void> _showInvite(BuildContext context, GroupInfo g) =>
    showInviteDialog(context, g.name, g.inviteCode);

Future<void> showInviteDialog(BuildContext context, String name, String code) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Freunde zu „$name“ einladen'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Teile diesen Code. Wer ihn eingibt, ist in der Gruppe:'),
        const SizedBox(height: 16),
        SelectableText(code,
            style: playfair(40, color: SpritzColors.orange).copyWith(letterSpacing: 6)),
      ]),
      actions: [
        TextButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Kopieren'),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: code));
            Navigator.pop(ctx);
            showSnack(context, 'Code kopiert');
          },
        ),
        FilledButton.icon(
          icon: const Icon(Icons.share),
          label: const Text('Teilen'),
          onPressed: () {
            Navigator.pop(ctx);
            SharePlus.instance.share(ShareParams(
              text:
                  'Komm in meine ${AppConfig.appName}-Gruppe „$name“ 🍊🥂\nEinladungscode: $code',
            ));
          },
        ),
      ],
    ),
  );
}
