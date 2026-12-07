import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../services/online_service.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'social_screen.dart';

class GroupScreen extends StatefulWidget {
  const GroupScreen({super.key, required this.group});
  final GroupInfo group;

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  late GroupInfo _g = widget.group;
  bool _allTime = false;
  Future<List<LeaderboardEntry>>? _future;

  OnlineService get _online => context.read<AppState>().online;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _online.groupLeaderboard(
        _g.id, _allTime ? null : DateTime.now().year);
  }

  Future<void> _refreshInfo() async {
    final groups = await _online.myGroups();
    final g = groups.where((x) => x.id == _g.id).firstOrNull;
    if (g != null && mounted) setState(() => _g = g);
  }

  Future<void> _alias() async {
    final a = await promptText(context,
        title: 'Dein Alias in „${_g.name}“',
        initial: _g.myAlias,
        hint: 'z. B. Spritz-Königin',
        helper: 'Nur in dieser Gruppe sichtbar. Leer = Nutzername.',
        maxLength: 24);
    if (a == null) return;
    try {
      await _online.setAlias(_g.id, a.trim().isEmpty ? null : a.trim());
      await _refreshInfo();
      setState(_load);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _rename() async {
    final n = await promptText(context,
        title: 'Gruppe umbenennen', initial: _g.name, maxLength: 40);
    if (n == null || n.trim().isEmpty) return;
    try {
      await _online.renameGroup(_g.id, n.trim());
      await _refreshInfo();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _newCode() async {
    final ok = await confirmDialog(context,
        title: 'Neuen Einladungscode erzeugen?',
        message: 'Der alte Code funktioniert danach nicht mehr. Mitglieder bleiben in der Gruppe.',
        confirm: 'Neuer Code');
    if (!ok) return;
    try {
      await _online.regenerateInviteCode(_g.id);
      await _refreshInfo();
      if (mounted) await showInviteDialog(context, _g.name, _g.inviteCode);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _leave() async {
    final ok = await confirmDialog(context,
        title: 'Gruppe verlassen?',
        message: _g.memberCount <= 1
            ? 'Du bist das letzte Mitglied – die Gruppe wird gelöscht.'
            : 'Du kannst mit dem Einladungscode jederzeit wieder beitreten.',
        confirm: 'Verlassen',
        destructive: true);
    if (!ok) return;
    try {
      await _online.leaveGroup(_g.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: Text(_g.name),
        actions: [
          IconButton(
            tooltip: 'Einladen',
            icon: const Icon(Icons.person_add_alt_1),
            onPressed: () => showInviteDialog(context, _g.name, _g.inviteCode),
          ),
          PopupMenuButton<String>(
            onSelected: (v) => switch (v) {
              'alias' => _alias(),
              'rename' => _rename(),
              'code' => _newCode(),
              'leave' => _leave(),
              _ => null,
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'alias', child: Text('Mein Alias ändern')),
              if (_g.isOwner) ...[
                const PopupMenuItem(value: 'rename', child: Text('Gruppe umbenennen')),
                const PopupMenuItem(value: 'code', child: Text('Neuen Einladungscode')),
              ],
              const PopupMenuItem(value: 'leave', child: Text('Gruppe verlassen')),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(_load);
          await _future;
        },
        child: FutureBuilder<List<LeaderboardEntry>>(
          future: _future,
          builder: (context, snap) {
            final header = Column(children: [
              Card(
                child: ListTile(
                  leading: const Text('🎭', style: TextStyle(fontSize: 24)),
                  title: Text(_g.myAlias == null
                      ? 'Noch kein Alias'
                      : 'Dein Alias: ${_g.myAlias}'),
                  subtitle: Text(
                      'Code: ${_g.inviteCode} · ${_g.memberCount} Mitglieder'),
                  trailing: TextButton(onPressed: _alias, child: const Text('Ändern')),
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: false, label: Text('${DateTime.now().year}')),
                  const ButtonSegment(value: true, label: Text('Ewig')),
                ],
                selected: {_allTime},
                onSelectionChanged: (v) => setState(() {
                  _allTime = v.first;
                  _load();
                }),
              ),
            ]);
            if (snap.connectionState != ConnectionState.done) {
              return ListView(padding: const EdgeInsets.all(16), children: [
                header,
                const SizedBox(height: 24),
                const Center(child: CircularProgressIndicator()),
              ]);
            }
            if (snap.hasError) {
              return ListView(padding: const EdgeInsets.all(16), children: [
                header,
                EmptyHint(emoji: '📡', text: friendlyError(snap.error!)),
              ]);
            }
            return LeaderboardList(
              entries: snap.data!,
              header: header,
              onCheers: (e) async {
                final err = await s.sendCheersTo(e.userId!, e.name);
                if (context.mounted) {
                  showSnack(context, err ?? 'Du hast ${e.name} zugeprostet! 🥂');
                }
              },
            );
          },
        ),
      ),
    );
  }
}
