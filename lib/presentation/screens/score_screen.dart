import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/score_session.dart';
import '../../data/services/score_engine.dart';
import '../providers/player_provider.dart';
import '../providers/score_provider.dart';

class ScoreScreen extends StatefulWidget {
  const ScoreScreen({super.key});
  @override
  State<ScoreScreen> createState() => _ScoreScreenState();
}

class _ScoreScreenState extends State<ScoreScreen> {
  final _title = TextEditingController(text: 'Flip7');
  final _target = TextEditingController(text: '200');
  final _newPlayer = TextEditingController();
  final Set<String> _selected = {};
  ScoreMode _mode = ScoreMode.target;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PlayerProvider>().loadPlayers();
      context.read<ScoreProvider>().loadActive();
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    _newPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final score = context.watch<ScoreProvider>();
    final detail = score.detail;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scoreKeeper)),
      body: PaperBackground(
        child: SafeArea(
          child: detail == null
              ? _newSession(context, l10n, score)
              : _board(context, l10n, score, detail),
        ),
      ),
    );
  }

  Widget _newSession(
    BuildContext context,
    AppLocalizations l10n,
    ScoreProvider score,
  ) {
    final players = context.watch<PlayerProvider>().players;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (score.activeSessions.isNotEmpty) ...[
          Text(l10n.scoreResume, style: Theme.of(context).textTheme.titleLarge),
          for (final session in score.activeSessions)
            ListTile(
              leading: const Icon(Icons.scoreboard),
              title: Text(session.gameTitle),
              subtitle: Text(
                session.targetScore == null
                    ? l10n.scoreFree
                    : '${l10n.scoreTarget} ${session.targetScore}',
              ),
              onTap: () => score.open(session.id),
            ),
          const Divider(),
        ],
        Text(l10n.scoreNew, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        TextField(
          controller: _title,
          decoration: InputDecoration(labelText: l10n.scoreGameTitle),
        ),
        const SizedBox(height: 16),
        Text(l10n.scorePlayers, style: Theme.of(context).textTheme.titleMedium),
        Wrap(
          spacing: 8,
          children: [
            for (final player in players)
              FilterChip(
                label: Text(player.name),
                selected: _selected.contains(player.id),
                onSelected: (value) => setState(
                  () => value
                      ? _selected.add(player.id)
                      : _selected.remove(player.id),
                ),
              ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _newPlayer,
                decoration: InputDecoration(labelText: l10n.scoreAddPlayer),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: l10n.scoreAddPlayer,
              onPressed: () async {
                await context.read<PlayerProvider>().addPlayer(_newPlayer.text);
                _newPlayer.clear();
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        SegmentedButton<ScoreMode>(
          segments: [
            ButtonSegment(
              value: ScoreMode.target,
              label: Text(l10n.scoreTarget),
            ),
            ButtonSegment(value: ScoreMode.free, label: Text(l10n.scoreFree)),
          ],
          selected: {_mode},
          onSelectionChanged: (value) => setState(() => _mode = value.first),
        ),
        if (_mode == ScoreMode.target)
          TextField(
            controller: _target,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: l10n.scoreTarget),
          ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () async {
            final chosen = players
                .where((p) => _selected.contains(p.id))
                .toList();
            if (chosen.length < 2) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(l10n.scoreMinPlayers)));
              return;
            }
            await score.create(
              title: _title.text,
              players: chosen,
              mode: _mode,
              target: int.tryParse(_target.text),
            );
          },
          child: Text(l10n.scoreStart),
        ),
      ],
    );
  }

  Widget _board(
    BuildContext context,
    AppLocalizations l10n,
    ScoreProvider score,
    ScoreSessionDetail detail,
  ) {
    final totals = ScoreEngine.totals(detail);
    final standings = ScoreEngine.standings(detail);
    final finished = detail.session.status == 'finished';
    final winners = ScoreEngine.winnerIds(detail);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          detail.session.gameTitle,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        Text(l10n.scoreRound(detail.rounds.length + (finished ? 0 : 1))),
        const SizedBox(height: 16),
        for (var i = 0; i < standings.length; i++)
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Text('${i + 1}')),
              title: Text(standings[i].playerName),
              subtitle: detail.session.targetScore == null
                  ? null
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LinearProgressIndicator(
                          value:
                              ((totals[standings[i].playerId] ?? 0) /
                                      detail.session.targetScore!)
                                  .clamp(0, 1),
                        ),
                        Text(
                          l10n.scoreRemaining(
                            (detail.session.targetScore! -
                                    (totals[standings[i].playerId] ?? 0))
                                .clamp(0, 1 << 30),
                          ),
                        ),
                      ],
                    ),
              trailing: Text(
                '${totals[standings[i].playerId] ?? 0}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ),
        if (finished) ...[
          const SizedBox(height: 16),
          Text(
            '${l10n.scoreWinner}: ${detail.players.where((p) => winners.contains(p.playerId)).map((p) => p.playerName).join(', ')}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          FilledButton(
            onPressed: score.rematch,
            child: Text(l10n.scoreRematch),
          ),
        ] else ...[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => _addRound(context, l10n, score, detail),
            child: Text(l10n.scoreAddRound),
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: detail.rounds.isEmpty ? null : score.undo,
                child: Text(l10n.scoreUndo),
              ),
              OutlinedButton(
                onPressed: score.finish,
                child: Text(l10n.scoreFinish),
              ),
              TextButton(
                onPressed: score.abandon,
                child: Text(l10n.scoreAbandon),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _addRound(
    BuildContext context,
    AppLocalizations l10n,
    ScoreProvider score,
    ScoreSessionDetail detail,
  ) async {
    final controllers = {
      for (final p in detail.players) p.playerId: TextEditingController(),
    };
    final points = await showModalBottomSheet<Map<String, int>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          24,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.scoreRound(detail.rounds.length + 1),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final player in detail.players)
                TextField(
                  controller: controllers[player.playerId],
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: player.playerName,
                    hintText: l10n.scorePoints,
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context, {
                  for (final e in controllers.entries)
                    e.key: int.tryParse(e.value.text) ?? 0,
                }),
                child: Text(l10n.scoreAddRound),
              ),
            ],
          ),
        ),
      ),
    );
    // Let the sheet exit animation finish before disposing.
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      for (final controller in controllers.values) {
        controller.dispose();
      }
    });
    if (points != null) await score.addRound(points);
  }
}
