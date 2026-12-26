import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/models.dart';
import '../../data/services/score_engine.dart';
import '../providers/game_provider.dart';
import '../providers/player_provider.dart';
import '../providers/score_provider.dart';
import '../widgets/score_analysis_view.dart';

enum _OutcomeAction { finish, continuePlaying }

class ScoreScreen extends StatefulWidget {
  final String? initialGameId;

  const ScoreScreen({super.key, this.initialGameId});

  @override
  State<ScoreScreen> createState() => _ScoreScreenState();
}

class _ScoreScreenState extends State<ScoreScreen> {
  final _gameQuery = TextEditingController();
  final _target = TextEditingController(text: '200');
  final _newPlayer = TextEditingController();
  final Set<String> _selected = {};
  final Random _random = Random();
  ScoreMode _mode = ScoreMode.target;
  bool _creating = false;
  bool _showAnalysis = false;
  bool _initialGameApplied = false;
  String? _selectedGameId;

  static GameProvider? _maybeGameProvider(
    BuildContext context, {
    bool listen = false,
  }) {
    try {
      return Provider.of<GameProvider>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PlayerProvider>().loadPlayers();
      context.read<ScoreProvider>().loadActive();
      final gameProvider = _maybeGameProvider(context);
      if (gameProvider == null) return;
      gameProvider.loadGames().then((_) {
        if (!mounted) return;
        _applyInitialGame(gameProvider.games);
      });
    });
  }

  void _applyInitialGame(List<Game> games) {
    if (_initialGameApplied) return;
    _initialGameApplied = true;
    final id = widget.initialGameId;
    if (id == null) return;
    for (final game in games) {
      if (game.id == id) {
        setState(() {
          _selectedGameId = game.id;
          _gameQuery.text = game.title;
        });
        return;
      }
    }
  }

  @override
  void dispose() {
    _gameQuery.dispose();
    _target.dispose();
    _newPlayer.dispose();
    super.dispose();
  }

  List<Game> _suggestedGames(List<Game> games) {
    if (games.isEmpty) return const [];
    final query = _gameQuery.text.trim().toLowerCase();
    if (query.isEmpty) {
      final played = games.where((g) => g.lastPlayed != null).toList()
        ..sort((a, b) => b.lastPlayed!.compareTo(a.lastPlayed!));
      final result = played.take(5).toList();
      for (final game in games) {
        if (result.length >= 5) break;
        if (!result.any((g) => g.id == game.id)) result.add(game);
      }
      return result;
    }
    final matches =
        games.where((g) => g.title.toLowerCase().contains(query)).toList()
          ..sort((a, b) {
            final aStarts = a.title.toLowerCase().startsWith(query);
            final bStarts = b.title.toLowerCase().startsWith(query);
            if (aStarts != bStarts) return aStarts ? -1 : 1;
            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });
    return matches.take(5).toList();
  }

  void _selectGame(Game game) {
    setState(() {
      _selectedGameId = game.id;
      _gameQuery.text = game.title;
    });
  }

  void _suggestGame(List<Game> games) {
    if (games.isEmpty) return;
    final candidates = games.length > 1
        ? games.where((g) => g.id != _selectedGameId).toList()
        : games;
    final pool = candidates.isEmpty ? games : candidates;
    _selectGame(pool[_random.nextInt(pool.length)]);
  }

  Future<void> _addPlayerFromField() async {
    final name = _newPlayer.text.trim();
    if (name.isEmpty) return;
    final provider = context.read<PlayerProvider>();
    final before = provider.players.map((p) => p.id).toSet();
    try {
      await provider.addPlayer(name);
    } catch (_) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
      return;
    }
    if (!mounted) return;
    Player? created;
    for (final player in provider.players) {
      if (!before.contains(player.id) && player.name == name) {
        created = player;
        break;
      }
    }
    setState(() {
      _newPlayer.clear();
      if (created != null) _selected.add(created.id);
    });
  }

  Future<void> _startMatch(
    AppLocalizations l10n,
    ScoreProvider score,
    List<Player> players,
  ) async {
    final chosen = players.where((p) => _selected.contains(p.id)).toList();
    if (chosen.length < 2) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.scoreMinPlayers)));
      return;
    }
    int? target;
    if (_mode == ScoreMode.target) {
      target = int.tryParse(_target.text.trim());
      if (target == null || target <= 0) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.scoreInvalidTarget)));
        return;
      }
    }
    final title = _gameQuery.text.trim();
    setState(() => _creating = true);
    try {
      await score.create(
        title: title.isEmpty ? l10n.scoreDefaultGameTitle : title,
        players: chosen,
        mode: _mode,
        target: target,
        gameId: _selectedGameId,
      );
      if (!mounted) return;
      setState(() {
        _creating = false;
        _showAnalysis = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _creating = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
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
              ? _newSession(score, l10n)
              : _board(context, l10n, score, detail),
        ),
      ),
    );
  }

  Widget _newSession(ScoreProvider score, AppLocalizations l10n) {
    final players = context.watch<PlayerProvider>().players;
    final gameProvider = _maybeGameProvider(context, listen: true);
    final games = gameProvider?.games ?? const <Game>[];
    final suggestions = _selectedGameId == null
        ? _suggestedGames(games)
        : const <Game>[];
    final theme = Theme.of(context);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            children: [
              if (score.activeSessions.isNotEmpty) ...[
                Text(l10n.scoreResume, style: theme.textTheme.titleLarge),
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
              Text(l10n.scoreNew, style: theme.textTheme.headlineMedium),
              const SizedBox(height: 16),
              Text(l10n.scoreGameTitle, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              TextField(
                controller: _gameQuery,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_selectedGameId != null) {
                    setState(() => _selectedGameId = null);
                  } else {
                    setState(() {});
                  }
                },
                decoration: InputDecoration(
                  hintText: l10n.scoreGameSearch,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.casino_outlined),
                    tooltip: l10n.scoreSuggestGame,
                    onPressed: games.isEmpty ? null : () => _suggestGame(games),
                  ),
                ),
              ),
              if (games.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    l10n.scoreNoCollectionGames,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _selectedGameId != null
                              ? l10n.game
                              : l10n.scoreSuggestions,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _suggestGame(games),
                        icon: const Icon(Icons.casino, size: 18),
                        label: Text(l10n.scoreSuggestGame),
                      ),
                    ],
                  ),
                ),
                if (_selectedGameId != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(
                      avatar: Icon(
                        Icons.check_circle,
                        size: 18,
                        color: theme.colorScheme.secondary,
                      ),
                      label: Text(
                        games
                                .where((g) => g.id == _selectedGameId)
                                .map((g) => g.title)
                                .firstOrNull ??
                            _gameQuery.text,
                      ),
                    ),
                  )
                else if (suggestions.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final game in suggestions)
                        ActionChip(
                          label: Text(game.title),
                          onPressed: () => _selectGame(game),
                        ),
                    ],
                  ),
              ],
              const SizedBox(height: 20),
              Text(l10n.scorePlayers, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              if (players.isEmpty)
                Text(
                  l10n.noPlayersYet,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _newPlayer,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addPlayerFromField(),
                      decoration: InputDecoration(
                        labelText: l10n.scoreAddPlayer,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.add),
                    tooltip: l10n.scoreAddPlayer,
                    onPressed: _addPlayerFromField,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SegmentedButton<ScoreMode>(
                segments: [
                  ButtonSegment(
                    value: ScoreMode.target,
                    icon: const Icon(Icons.flag_outlined),
                    label: Text(l10n.scoreTarget),
                  ),
                  ButtonSegment(
                    value: ScoreMode.free,
                    icon: const Icon(Icons.all_inclusive),
                    label: Text(l10n.scoreFree),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (value) =>
                    setState(() => _mode = value.first),
              ),
              if (_mode == ScoreMode.target) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _target,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: l10n.scoreTarget),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final value in const [100, 150, 200, 250, 300])
                      ActionChip(
                        label: Text('$value'),
                        onPressed: () =>
                            setState(() => _target.text = '$value'),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: FilledButton(
            onPressed: _creating
                ? null
                : () => _startMatch(l10n, score, players),
            child: _creating
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.scoreStart),
          ),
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
    final theme = Theme.of(context);
    final totals = ScoreEngine.totals(detail);
    final standings = ScoreEngine.standings(detail);
    final placements = ScoreEngine.placements(detail);
    final finished = detail.session.status == 'finished';
    final winners = ScoreEngine.winnerIds(detail);
    final winnerNames = detail.players
        .where((p) => winners.contains(p.playerId))
        .map((p) => p.playerName)
        .join(', ');
    final targetReached =
        !finished &&
        detail.session.status == 'active' &&
        ScoreEngine.isFinished(detail);
    final canShowAnalysis = detail.rounds.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(detail.session.gameTitle, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(
          l10n.scoreRound(detail.rounds.length + (finished ? 0 : 1)),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (canShowAnalysis) ...[
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.scoreboard),
                label: Text(l10n.scoreBoardTab),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.show_chart),
                label: Text(l10n.scoreAnalysisTab),
              ),
            ],
            selected: {_showAnalysis},
            showSelectedIcon: false,
            onSelectionChanged: (value) =>
                setState(() => _showAnalysis = value.first),
          ),
        ],
        const SizedBox(height: 16),
        if (_showAnalysis && canShowAnalysis)
          ScoreAnalysisView(detail: detail)
        else ...[
          if (targetReached) ...[
            _buildTargetReachedBanner(context, l10n),
            const SizedBox(height: 16),
          ],
          if (finished) ...[
            Text(l10n.scoreFinalStandings, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
          ],
          for (var i = 0; i < standings.length; i++)
            _buildStandingCard(
              context,
              l10n,
              standings[i],
              placements[standings[i].playerId] ?? i + 1,
              totals[standings[i].playerId] ?? 0,
              detail,
            ),
        ],
        const SizedBox(height: 16),
        if (finished) ...[
          ThemeContainer(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  Icons.emoji_events,
                  color: theme.colorScheme.tertiary,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${l10n.scoreWinner}: $winnerNames',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              setState(() => _showAnalysis = false);
              score.rematch();
            },
            child: Text(l10n.scoreRematch),
          ),
        ] else ...[
          FilledButton(
            onPressed: _creating ? null : () => _addRound(l10n, score, detail),
            child: Text(l10n.scoreAddRound),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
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

  Widget _buildTargetReachedBanner(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      customBackgroundColor: scheme.tertiaryContainer,
      customBorderColor: scheme.tertiary.withValues(alpha: 0.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.emoji_events, color: scheme.onTertiaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.scoreTargetReachedBanner,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onTertiaryContainer),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStandingCard(
    BuildContext context,
    AppLocalizations l10n,
    ScoreSessionPlayer player,
    int placement,
    int total,
    ScoreSessionDetail detail,
  ) {
    final theme = Theme.of(context);
    final target = detail.session.mode == ScoreMode.free
        ? null
        : detail.session.targetScore;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(child: Text('$placement')),
        title: Text(player.playerName),
        subtitle: target == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: (total / target).clamp(0.0, 1.0).toDouble(),
                  ),
                  const SizedBox(height: 4),
                  Text(l10n.scoreRemaining(max(0, target - total))),
                ],
              ),
        trailing: Text('$total', style: theme.textTheme.headlineSmall),
      ),
    );
  }

  Future<void> _addRound(
    AppLocalizations l10n,
    ScoreProvider score,
    ScoreSessionDetail detail,
  ) async {
    final beforeReached = ScoreEngine.isFinished(detail);
    final points = await showModalBottomSheet<Map<String, int>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RoundEntrySheet(detail: detail),
    );
    if (points == null || !mounted) return;
    setState(() => _creating = true);
    try {
      await score.addRound(points);
    } catch (_) {
      if (!mounted) return;
      setState(() => _creating = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
      return;
    }
    if (!mounted) return;
    setState(() => _creating = false);
    final after = score.detail;
    if (after == null) return;
    final targetMode =
        after.session.mode == ScoreMode.target &&
        after.session.targetScore != null;
    if (targetMode && ScoreEngine.isFinished(after) && !beforeReached) {
      await _showTargetReachedDialog(score, after);
    }
  }

  Future<void> _showTargetReachedDialog(
    ScoreProvider score,
    ScoreSessionDetail detail,
  ) async {
    final winners = ScoreEngine.winnerIds(detail);
    final totals = ScoreEngine.totals(detail);
    final names = detail.players
        .where((p) => winners.contains(p.playerId))
        .map((p) => p.playerName)
        .join(', ');
    final topScore = winners.isEmpty ? 0 : (totals[winners.first] ?? 0);
    final action = await showDialog<_OutcomeAction>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          icon: Icon(
            Icons.emoji_events,
            size: 48,
            color: theme.colorScheme.tertiary,
          ),
          title: Text(
            l10n.scoreTargetReachedTitle(names),
            textAlign: TextAlign.center,
          ),
          content: SingleChildScrollView(
            child: Text(
              l10n.scoreTargetReachedBody(names, topScore),
              textAlign: TextAlign.center,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext)
                      .pop(_OutcomeAction.continuePlaying),
              child: Text(l10n.scoreContinueForSecond),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(_OutcomeAction.finish),
              child: Text(l10n.scoreEndGame),
            ),
          ],
        );
      },
    );
    if (action == _OutcomeAction.finish) {
      await score.finish();
    }
  }
}

class _RoundEntrySheet extends StatefulWidget {
  final ScoreSessionDetail detail;

  const _RoundEntrySheet({required this.detail});

  @override
  State<_RoundEntrySheet> createState() => _RoundEntrySheetState();
}

class _RoundEntrySheetState extends State<_RoundEntrySheet> {
  static final _signedIntFormatter = TextInputFormatter.withFunction(
    (oldValue, newValue) =>
        RegExp(r'^-?\d*$').hasMatch(newValue.text) ? newValue : oldValue,
  );

  late final Map<String, TextEditingController> _controllers;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final player in widget.detail.players)
        player.playerId: TextEditingController(),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit(AppLocalizations l10n) {
    final result = <String, int>{};
    for (final player in widget.detail.players) {
      final raw = _controllers[player.playerId]!.text.trim();
      if (raw.isEmpty) {
        result[player.playerId] = 0;
        continue;
      }
      final parsed = int.tryParse(raw);
      if (parsed == null) {
        setState(() => _error = l10n.scoreInvalidPoints);
        return;
      }
      result[player.playerId] = parsed;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final players = widget.detail.players;
    final totals = ScoreEngine.totals(widget.detail);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.scoreRound(widget.detail.rounds.length + 1),
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < players.length; i++)
                ThemeContainer(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              players[i].playerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.scoreCurrentTotal(
                              totals[players[i].playerId] ?? 0,
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _controllers[players[i].playerId],
                        autofocus: i == 0,
                        keyboardType: const TextInputType.numberWithOptions(
                          signed: true,
                        ),
                        textInputAction: i == players.length - 1
                            ? TextInputAction.done
                            : TextInputAction.next,
                        inputFormatters: [_signedIntFormatter],
                        onSubmitted: i == players.length - 1
                            ? (_) => _submit(l10n)
                            : null,
                        decoration: InputDecoration(
                          labelText: l10n.scorePoints,
                          hintText: '0',
                        ),
                      ),
                    ],
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              AppButton(
                label: l10n.scoreAddRound,
                onPressed: () => _submit(l10n),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
