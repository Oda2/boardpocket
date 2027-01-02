import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/game.dart';
import '../../data/models/score_session.dart';
import '../providers/providers.dart';

/// Corrects a past match: game, date, players and points per round.
/// Saving records every change in the audit trail shown at the
/// bottom (before -> after, when); totals and the winner recompute.
class ScoreMatchEditScreen extends StatefulWidget {
  final String sessionId;
  const ScoreMatchEditScreen({super.key, required this.sessionId});

  @override
  State<ScoreMatchEditScreen> createState() => _ScoreMatchEditScreenState();
}

class _PlayerDraft {
  final String id;
  final TextEditingController name;
  _PlayerDraft(this.id, String name) : name = TextEditingController(text: name);
}

class _ScoreMatchEditScreenState extends State<ScoreMatchEditScreen> {
  ScoreSessionDetail? _detail;
  final _title = TextEditingController();
  final _judge = TextEditingController();
  String? _gameId;
  DateTime _date = DateTime.now();
  final List<_PlayerDraft> _players = [];

  /// Points controllers per round, keyed by player id.
  final List<Map<String, TextEditingController>> _rounds = [];
  bool _saving = false;
  static int _sequence = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final score = context.read<ScoreProvider>();
    GameProvider? gameProvider;
    try {
      gameProvider = context.read<GameProvider>();
    } on ProviderNotFoundException {
      gameProvider = null;
    }
    await score.open(widget.sessionId);
    try {
      await gameProvider?.loadGames();
    } on ProviderNotFoundException {
      // Free-form title only.
    }
    final detail = score.detail;
    if (!mounted || detail == null) return;
    setState(() {
      _detail = detail;
      _title.text = detail.session.gameTitle;
      _judge.text = detail.session.judgeName ?? '';
      _gameId = detail.session.gameId;
      _date = detail.session.finishedAt ?? detail.session.startedAt;
      _players
        ..clear()
        ..addAll([
          for (final p in detail.players)
            _PlayerDraft(p.playerId, p.playerName),
        ]);
      _rounds
        ..clear()
        ..addAll([
          for (final round in detail.rounds)
            {
              for (final p in detail.players)
                p.playerId: TextEditingController(
                  text: '${round.entries[p.playerId] ?? 0}',
                ),
            },
        ]);
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _judge.dispose();
    for (final p in _players) {
      p.name.dispose();
    }
    for (final round in _rounds) {
      for (final c in round.values) {
        c.dispose();
      }
    }
    super.dispose();
  }

  void _addPlayer() {
    final id =
        'player-edit-${DateTime.now().microsecondsSinceEpoch}-'
        '${_sequence++}';
    setState(() {
      _players.add(_PlayerDraft(id, ''));
      for (final round in _rounds) {
        round[id] = TextEditingController(text: '0');
      }
    });
  }

  void _removePlayer(_PlayerDraft player) {
    setState(() {
      _players.remove(player);
      for (final round in _rounds) {
        round.remove(player.id)?.dispose();
      }
    });
    player.name.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null && mounted) {
      setState(
        () => _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _date.hour,
          _date.minute,
        ),
      );
    }
  }

  Future<void> _save() async {
    if (_saving || _title.text.trim().isEmpty || _players.length < 2) return;
    setState(() => _saving = true);
    final l10n = AppLocalizations.of(context);
    await context.read<ScoreProvider>().editMatch(
      widget.sessionId,
      title: _title.text,
      gameId: _gameId,
      judgeName: _judge.text,
      date: _date,
      players: [for (final p in _players) (id: p.id, name: p.name.text.trim())],
      roundsPoints: [
        for (final round in _rounds)
          {
            for (final p in _players)
              p.id: int.tryParse(round[p.id]?.text.trim() ?? '') ?? 0,
          },
      ],
    );
    if (!mounted) return;
    // The edit may have moved the play between games; refresh the
    // collection counters/history right away.
    try {
      await context.read<GameProvider>().loadGames();
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.scoreEditMatchSaved)));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final detail = _detail;
    List<Game> games = const [];
    try {
      games = context.watch<GameProvider>().allGames;
    } on ProviderNotFoundException {
      games = const [];
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scoreEditMatch)),
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: detail == null
                  ? const Center(child: AppLoading())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                      children: [
                        TextField(
                          key: const ValueKey('score-match-edit-title'),
                          controller: _title,
                          decoration: InputDecoration(
                            labelText: l10n.scoreEditGameFree,
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (value) {
                            final selected = games.where(
                              (g) => g.id == _gameId,
                            );
                            if (selected.isNotEmpty &&
                                selected.first.title != value.trim()) {
                              setState(() => _gameId = null);
                            }
                          },
                        ),
                        if (games.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String?>(
                            key: const ValueKey('score-match-edit-game'),
                            initialValue: games.any((g) => g.id == _gameId)
                                ? _gameId
                                : null,
                            decoration: InputDecoration(
                              labelText: l10n.scoreEditGameCollection,
                              border: const OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('—'),
                              ),
                              for (final game in games)
                                DropdownMenuItem<String?>(
                                  value: game.id,
                                  child: Text(
                                    game.isOwned
                                        ? game.title
                                        : '${game.title} · ${l10n.friendsGames}',
                                  ),
                                ),
                            ],
                            onChanged: (value) => setState(() {
                              _gameId = value;
                              final game = games.where((g) => g.id == value);
                              if (game.isNotEmpty) {
                                _title.text = game.first.title;
                              }
                            }),
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextField(
                          key: const ValueKey('score-match-edit-judge'),
                          controller: _judge,
                          decoration: InputDecoration(
                            labelText: l10n.scoreJudgeField,
                            prefixIcon: const Icon(Icons.gavel_rounded),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Material(
                          type: MaterialType.transparency,
                          child: ListTile(
                            key: const ValueKey('score-match-edit-date'),
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.calendar_month_outlined),
                            title: Text(l10n.scoreMatchDate),
                            subtitle: Text(l10n.formatDate(_date)),
                            trailing: const Icon(Icons.edit_outlined),
                            onTap: _pickDate,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.scoreMatchPlayers,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        for (final player in _players)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    key: ValueKey(
                                      'score-match-edit-player-${player.id}',
                                    ),
                                    controller: player.name,
                                    decoration: const InputDecoration(
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey(
                                    'score-match-edit-remove-${player.id}',
                                  ),
                                  tooltip: l10n.scoreDeleteMatch,
                                  icon: const Icon(
                                    Icons.person_remove_outlined,
                                  ),
                                  onPressed: _players.length <= 2
                                      ? null
                                      : () => _removePlayer(player),
                                ),
                              ],
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const ValueKey('score-match-edit-add-player'),
                            onPressed: _addPlayer,
                            icon: const Icon(Icons.person_add_outlined),
                            label: Text(l10n.scoreMatchAddPlayer),
                          ),
                        ),
                        if (_rounds.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            l10n.scoreMatchRoundPoints,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          for (var i = 0; i < _rounds.length; i++) ...[
                            Text(
                              'R${i + 1}',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final player in _players)
                                  SizedBox(
                                    width: 150,
                                    child: TextField(
                                      key: ValueKey(
                                        'score-match-edit-points-$i-${player.id}',
                                      ),
                                      controller: _rounds[i][player.id],
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            signed: true,
                                          ),
                                      decoration: InputDecoration(
                                        labelText: player.name.text,
                                        border: const OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          key: const ValueKey('score-match-edit-save'),
                          onPressed: _saving ? null : _save,
                          icon: const Icon(Icons.save_outlined),
                          label: Text(l10n.save),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          l10n.scoreMatchAudit,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (detail.audit.isEmpty)
                          Text(
                            l10n.scoreMatchAuditEmpty,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          )
                        else
                          for (final entry in detail.audit)
                            Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.history),
                                title: Text(
                                  entry.before.isEmpty
                                      ? entry.after
                                      : entry.after.isEmpty
                                      ? entry.before
                                      : '${entry.before} → ${entry.after}',
                                ),
                                subtitle: Text(
                                  '${entry.field} · '
                                  '${l10n.formatDateTime(entry.changedAt)}',
                                ),
                              ),
                            ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
