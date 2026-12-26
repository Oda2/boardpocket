import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/models.dart';
import '../../data/services/score_engine.dart';
import '../../data/services/score_rules.dart';
import '../providers/game_provider.dart';
import '../providers/player_provider.dart';
import '../providers/score_provider.dart';
import '../widgets/score_analysis_view.dart';
import 'people_screen.dart';

enum _OutcomeAction { finish, continuePlaying }

class ScoreScreen extends StatefulWidget {
  final String? initialGameId;

  /// Viewing a past match from a person's history: standings and
  /// rounds only, no actions that would change the session.
  final bool readOnly;

  const ScoreScreen({super.key, this.initialGameId, this.readOnly = false});

  @override
  State<ScoreScreen> createState() => _ScoreScreenState();
}

class _ScoreScreenState extends State<ScoreScreen> {
  final _gameQuery = TextEditingController();
  final _target = TextEditingController(text: '200');
  final _newPlayer = TextEditingController();
  final _wizardScroll = ScrollController();

  /// Selected people in table (seat) order.
  final List<String> _order = [];
  int _step = 0;
  bool _configTouched = false;
  bool _lastConfigApplied = false;
  final Random _random = Random();
  ScoreMode _mode = ScoreMode.target;
  ScoreRule _rule = ScoreRule.standard;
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
      context.read<ScoreProvider>().loadActive().then((_) {
        if (!mounted || _configTouched) return;
        // The learned preset needs the session history, which may
        // land after the preselected game did.
        _applyLastConfig(
          context.read<ScoreProvider>(),
          gameId: _selectedGameId,
          title: _gameQuery.text,
        );
      });
      final gameProvider = _maybeGameProvider(context);
      if (gameProvider == null) return;
      gameProvider.loadGames().then((_) {
        if (!mounted) return;
        _applyInitialGame(gameProvider.allGames);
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
        _applyLastConfig(
          context.read<ScoreProvider>(),
          gameId: game.id,
          title: game.title,
        );
        return;
      }
    }
  }

  @override
  void dispose() {
    _gameQuery.dispose();
    _target.dispose();
    _newPlayer.dispose();
    _wizardScroll.dispose();
    super.dispose();
  }

  List<Game> _suggestedGames(List<Game> games) {
    if (games.isEmpty) return const [];
    final query = _gameQuery.text.trim().toLowerCase();
    if (query.isEmpty) {
      final played = games.where((g) => g.lastPlayed != null).toList()
        ..sort((a, b) {
          final byPlayed = b.lastPlayed!.compareTo(a.lastPlayed!);
          return byPlayed != 0 ? byPlayed : b.createdAt.compareTo(a.createdAt);
        });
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
      _configTouched = false;
      _lastConfigApplied = false;
    });
    _applyLastConfig(
      context.read<ScoreProvider>(),
      gameId: game.id,
      title: game.title,
    );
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
      if (created != null && !_order.contains(created.id)) {
        _order.add(created.id);
      }
    });
  }

  Future<void> _startMatch(
    AppLocalizations l10n,
    ScoreProvider score,
    List<Player> players,
  ) async {
    final chosen = _chosenPlayers(players);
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
    var gameId = _selectedGameId;
    if (gameId == null && title.isNotEmpty) {
      final allGames =
          _maybeGameProvider(context, listen: false)?.allGames ?? const [];
      final needle = title.toLowerCase();
      for (final game in allGames) {
        if (game.title.trim().toLowerCase() == needle) {
          gameId = game.id;
          break;
        }
      }
    }
    setState(() => _creating = true);
    try {
      await score.create(
        title: title.isEmpty ? l10n.scoreDefaultGameTitle : title,
        players: chosen,
        mode: _mode,
        target: target,
        gameId: gameId,
        scoringRule: _rule,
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
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: detail == null
                  ? _newSession(context, score, l10n)
                  : _board(context, l10n, score, detail),
            ),
          ),
        ),
      ),
    );
  }

  /// New-match wizard: 1) who plays, 2) game + how you win,
  /// 3) review the table order and start. Going back never loses
  /// what was already picked; an active match still resumes from a
  /// card above step 1.
  Widget _newSession(
    BuildContext context,
    ScoreProvider score,
    AppLocalizations l10n,
  ) {
    final players = context.watch<PlayerProvider>().players;
    final theme = Theme.of(context);
    final hPad = MediaQuery.sizeOf(context).width < 400 ? 16.0 : 24.0;
    final chosen = _chosenPlayers(players);
    final titles = [
      l10n.wizardWhoPlays,
      l10n.wizardGameMode,
      l10n.wizardReview,
    ];
    final canContinue = switch (_step) {
      0 => chosen.length >= 2,
      1 => _mode == ScoreMode.free || _validTarget != null,
      _ => chosen.length >= 2 && !_creating,
    };

    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _wizardScroll,
            padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 16),
            children: [
              if (_step == 0 && score.activeSessions.isNotEmpty) ...[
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      titles[_step],
                      style: theme.textTheme.headlineMedium,
                    ),
                  ),
                  Text(
                    l10n.wizardStep(_step + 1, 3),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (_step + 1) / 3,
                borderRadius: BorderRadius.circular(9999),
              ),
              const SizedBox(height: 20),
              if (_step == 0)
                ..._wizardPeopleStep(context, l10n, players, chosen)
              else if (_step == 1)
                ..._wizardGameStep(context, l10n)
              else
                ..._wizardReviewStep(context, l10n, chosen),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 16),
          child: Row(
            children: [
              if (_step > 0) ...[
                OutlinedButton(
                  onPressed: _creating
                      ? null
                      : () {
                          setState(() => _step--);
                          _scrollWizardToTop();
                        },
                  child: Text(l10n.wizardBack),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: FilledButton(
                  onPressed: !canContinue
                      ? null
                      : _step < 2
                      ? () => _advanceWizard(score)
                      : () => _startMatch(l10n, score, players),
                  child: _creating && _step == 2
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_step < 2 ? l10n.wizardContinue : l10n.scoreStart),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  int? get _validTarget {
    final target = int.tryParse(_target.text.trim());
    return (target == null || target <= 0) ? null : target;
  }

  /// Selected people in table (seat) order, skipping anyone removed
  /// from the roster while the wizard was open.
  List<Player> _chosenPlayers(List<Player> players) {
    final byId = {for (final player in players) player.id: player};
    return [
      for (final id in _order)
        if (byId[id] != null) byId[id]!,
    ];
  }

  void _scrollWizardToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_wizardScroll.hasClients) _wizardScroll.jumpTo(0);
    });
  }

  void _advanceWizard(ScoreProvider score) {
    setState(() => _step++);
    _scrollWizardToTop();
    if (_step == 1 && !_configTouched) {
      // Free-form title typed in a previous visit to step 2 (or a
      // game picked from its detail page) may match a past match:
      // bring its setup along.
      _applyLastConfig(score, gameId: _selectedGameId, title: _gameQuery.text);
    }
  }

  /// Learned preset: the last setup used for this game (mode,
  /// target and scoring rule) comes pre-selected.
  void _applyLastConfig(ScoreProvider score, {String? gameId, String? title}) {
    final last = score.lastConfigFor(gameId: gameId, title: title);
    if (last == null) return;
    setState(() {
      _mode = last.mode == ScoreMode.target ? ScoreMode.target : ScoreMode.free;
      if (last.targetScore != null) _target.text = '${last.targetScore}';
      _rule = last.scoringRule;
      _lastConfigApplied = true;
    });
  }

  List<Widget> _wizardPeopleStep(
    BuildContext context,
    AppLocalizations l10n,
    List<Player> players,
    List<Player> chosen,
  ) {
    final theme = Theme.of(context);
    return [
      if (_selectedGameId != null && _gameQuery.text.trim().isNotEmpty) ...[
        Align(
          alignment: Alignment.centerLeft,
          child: Chip(
            avatar: Icon(
              Icons.casino_outlined,
              size: 18,
              color: theme.colorScheme.secondary,
            ),
            label: Text(_gameQuery.text.trim()),
          ),
        ),
        const SizedBox(height: 16),
      ],
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _newPlayer,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addPlayerFromField(),
              decoration: InputDecoration(
                labelText: l10n.addPerson,
                prefixIcon: const Icon(Icons.person_add_outlined),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            icon: const Icon(Icons.add),
            tooltip: l10n.addPerson,
            onPressed: _addPlayerFromField,
          ),
        ],
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: Text(
              l10n.selectedCount(chosen.length),
              style: theme.textTheme.titleSmall,
            ),
          ),
          TextButton.icon(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PeopleScreen()),
              );
              if (!mounted) return;
              _pruneOrder();
            },
            icon: const Icon(Icons.people_outline, size: 18),
            label: Text(l10n.people),
          ),
        ],
      ),
      if (chosen.length < 2) ...[
        const SizedBox(height: 4),
        Text(
          l10n.scoreMinPlayers,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
      const SizedBox(height: 12),
      if (players.isEmpty)
        Text(
          l10n.noPlayersYet,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        )
      else
        for (final player in players) _wizardPersonTile(context, l10n, player),
    ];
  }

  Widget _wizardPersonTile(
    BuildContext context,
    AppLocalizations l10n,
    Player player,
  ) {
    final theme = Theme.of(context);
    final selected = _order.contains(player.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: selected ? theme.colorScheme.secondaryContainer : null,
      child: ListTile(
        leading: PersonAvatar(name: player.name),
        title: Row(
          children: [
            Flexible(
              child: Text(
                player.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (player.isOwner) ...[
              const SizedBox(width: 8),
              _wizardYouBadge(context, l10n),
            ],
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected
                  ? theme.colorScheme.secondary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            IconButton(
              icon: const Icon(Icons.more_vert),
              tooltip: l10n.personOptions,
              onPressed: () => _personActions(player),
            ),
          ],
        ),
        onTap: () => setState(() {
          if (selected) {
            _order.remove(player.id);
          } else {
            _order.add(player.id);
          }
        }),
        // The original bug: a registered person could not be
        // removed from here. Long press (or ⋮) now offers edit,
        // profile and removal with the history preserved.
        onLongPress: () => _personActions(player),
      ),
    );
  }

  Widget _wizardYouBadge(BuildContext context, AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        l10n.youBadge,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onSecondaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Future<void> _personActions(Player player) async {
    await showPersonActions(context, player);
    if (!mounted) return;
    _pruneOrder();
  }

  void _pruneOrder() {
    final ids = context.read<PlayerProvider>().players.map((p) => p.id).toSet();
    setState(() => _order.removeWhere((id) => !ids.contains(id)));
  }

  List<Widget> _wizardGameStep(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final gameProvider = _maybeGameProvider(context, listen: true);
    final games = gameProvider?.allGames ?? const <Game>[];
    final suggestions = _selectedGameId == null
        ? _suggestedGames(games)
        : const <Game>[];
    final selectedGame = _selectedGameId == null
        ? null
        : games.where((g) => g.id == _selectedGameId).firstOrNull;

    return [
      Text(l10n.scoreGameTitle, style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      TextField(
        controller: _gameQuery,
        textInputAction: TextInputAction.next,
        onChanged: (value) {
          setState(() {
            _selectedGameId = null;
            _configTouched = false;
            _lastConfigApplied = false;
          });
          // A free-form name that exactly matches a past match
          // brings that match's setup along (learned preset).
          _applyLastConfig(context.read<ScoreProvider>(), title: value);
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
                  _selectedGameId != null ? l10n.game : l10n.scoreSuggestions,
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
                selectedGame == null
                    ? _gameQuery.text
                    : selectedGame.isOwned
                    ? selectedGame.title
                    : '${selectedGame.title} • '
                          '${l10n.scoreOutsideCollection}',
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
                  avatar: game.isOwned
                      ? null
                      : const Icon(Icons.bookmark_border, size: 16),
                  label: Text(game.title),
                  onPressed: () => _selectGame(game),
                ),
            ],
          ),
      ],
      if (_selectedGameId == null && _gameQuery.text.trim().isNotEmpty) ...[
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.scoreOutsideHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
      if (_lastConfigApplied) ...[
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.history, size: 16, color: theme.colorScheme.secondary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.lastConfigApplied,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 20),
      _modeCard(
        context,
        l10n,
        mode: ScoreMode.target,
        icon: Icons.flag_outlined,
        title: l10n.modeTargetCardTitle,
        description: l10n.modeTargetCardDesc(_validTarget ?? 200),
      ),
      const SizedBox(height: 12),
      _modeCard(
        context,
        l10n,
        mode: ScoreMode.free,
        icon: Icons.all_inclusive,
        title: l10n.modeFreeCardTitle,
        description: l10n.modeFreeCardDesc,
      ),
      if (_mode == ScoreMode.target) ...[
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in const [100, 200, 500])
              ChoiceChip(
                label: Text('$value'),
                selected: _validTarget == value,
                onSelected: (_) => setState(() {
                  _target.text = '$value';
                  _configTouched = true;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _target,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() => _configTouched = true),
          decoration: InputDecoration(labelText: l10n.scoreTarget),
        ),
        if (_validTarget == null) ...[
          const SizedBox(height: 6),
          Text(
            l10n.scoreInvalidTarget,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
      ],
      const SizedBox(height: 20),
      Text(l10n.scoreRule, style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final rule in ScoreRule.values)
            ChoiceChip(
              key: ValueKey('score-rule-${rule.value}'),
              label: Text(l10n.scoreRuleLabel(rule.value)),
              selected: _rule == rule,
              onSelected: (_) => setState(() {
                _rule = rule;
                _configTouched = true;
              }),
            ),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        l10n.scoreRuleDesc(_rule.value),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    ];
  }

  Widget _modeCard(
    BuildContext context,
    AppLocalizations l10n, {
    required ScoreMode mode,
    required IconData icon,
    required String title,
    required String description,
  }) {
    final theme = Theme.of(context);
    final selected = _mode == mode;
    return Card(
      color: selected ? theme.colorScheme.secondaryContainer : null,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(
          icon,
          size: 28,
          color: selected
              ? theme.colorScheme.onSecondaryContainer
              : theme.colorScheme.onSurfaceVariant,
        ),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Text(description),
        trailing: Icon(
          selected ? Icons.check_circle : Icons.radio_button_unchecked,
          color: selected
              ? theme.colorScheme.secondary
              : theme.colorScheme.onSurfaceVariant,
        ),
        onTap: () => setState(() {
          _mode = mode;
          _configTouched = true;
        }),
      ),
    );
  }

  List<Widget> _wizardReviewStep(
    BuildContext context,
    AppLocalizations l10n,
    List<Player> chosen,
  ) {
    final theme = Theme.of(context);
    final title = _gameQuery.text.trim().isEmpty
        ? l10n.scoreDefaultGameTitle
        : _gameQuery.text.trim();
    final names = [
      for (final player in chosen) player.isOwner ? l10n.youBadge : player.name,
    ];
    final playersLabel = switch (names.length) {
      0 => '',
      1 => names.single,
      2 => '${names[0]} ${l10n.andWord} ${names[1]}',
      _ =>
        '${names.sublist(0, names.length - 1).join(', ')} '
            '${l10n.andWord} ${names.last}',
    };
    final summary = _mode == ScoreMode.target
        ? l10n.reviewSummaryTarget(title, playersLabel, _validTarget ?? 200)
        : l10n.reviewSummaryFree(title, playersLabel);

    return [
      ThemeContainer(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.scoreboard, color: theme.colorScheme.secondary),
            const SizedBox(width: 12),
            Expanded(child: Text(summary, style: theme.textTheme.titleMedium)),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Text(l10n.seatOrder, style: theme.textTheme.titleMedium),
      const SizedBox(height: 4),
      Text(
        l10n.seatOrderHint,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 12),
      ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: chosen.length,
        onReorderItem: (oldIndex, newIndex) {
          setState(() {
            // Prune first so indexes line up with what is shown.
            _order.retainWhere((id) => chosen.any((player) => player.id == id));
            final moved = _order.removeAt(oldIndex);
            _order.insert(newIndex, moved);
          });
        },
        itemBuilder: (context, index) {
          final player = chosen[index];
          return Card(
            key: ValueKey('seat-${player.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: PersonAvatar(name: player.name),
              title: Row(
                children: [
                  Flexible(
                    child: Text(
                      player.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (player.isOwner) ...[
                    const SizedBox(width: 8),
                    _wizardYouBadge(context, l10n),
                  ],
                ],
              ),
              trailing: ReorderableDragStartListener(
                index: index,
                child: const Icon(Icons.drag_handle),
              ),
            ),
          );
        },
      ),
    ];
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
    final hPad = MediaQuery.sizeOf(context).width < 400 ? 16.0 : 24.0;
    final gameProvider = _maybeGameProvider(context, listen: true);
    final linkedGame = detail.session.gameId == null
        ? null
        : gameProvider?.allGames
              .where((g) => g.id == detail.session.gameId)
              .firstOrNull;
    final outsideCollection = linkedGame != null && !linkedGame.isOwned;

    return ListView(
      padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 32),
      children: [
        Text(
          detail.session.gameTitle,
          style: theme.textTheme.headlineMedium,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!finished || detail.rounds.isNotEmpty)
              Text(
                l10n.scoreRound(detail.rounds.length + (finished ? 0 : 1)),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            if (detail.session.scoringRule != ScoreRule.standard)
              _pill(
                context,
                icon: Icons.auto_awesome_outlined,
                label: l10n.scoreRuleLabel(detail.session.scoringRule.value),
              ),
            if (outsideCollection)
              _pill(
                context,
                icon: Icons.bookmark_border,
                label: l10n.scoreOutsideCollection,
              ),
          ],
        ),
        if (canShowAnalysis) ...[
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            expandedInsets: EdgeInsets.zero,
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.scoreboard),
                label: Text(
                  l10n.scoreBoardTab,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.show_chart),
                label: Text(
                  l10n.scoreAnalysisTab,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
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
          if (!widget.readOnly) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                setState(() => _showAnalysis = false);
                score.rematch();
              },
              child: Text(l10n.scoreRematch),
            ),
          ],
        ] else if (!widget.readOnly) ...[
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
                onPressed: () => _finishMatch(l10n, score, detail),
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

  Widget _pill(
    BuildContext context, {
    required IconData icon,
    required String label,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: scheme.onSecondaryContainer),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onSecondaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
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
    final target =
        detail.session.mode == ScoreMode.free ||
            detail.session.status == 'finished'
        ? null
        : detail.session.targetScore;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(child: Text('$placement')),
        title: Text(
          player.playerName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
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

  /// Finishes the session and records the play in game history. Games
  /// typed free-form (not in the collection) are created as unowned
  /// tracked games instead of being added to the collection.
  Future<void> _finishMatch(
    AppLocalizations l10n,
    ScoreProvider score,
    ScoreSessionDetail detail,
  ) async {
    if (detail.session.status == 'finished') return;
    await score.finish();
    if (!mounted) return;
    final finished = score.detail;
    if (finished == null) return;
    final gameProvider = _maybeGameProvider(context, listen: false);
    if (gameProvider == null) return;
    final title = finished.session.gameTitle.trim();
    final isDefaultTitle = title == l10n.scoreDefaultGameTitle;
    if (finished.session.gameId == null && isDefaultTitle) return;

    final ownerIds = context
        .read<PlayerProvider>()
        .players
        .where((p) => p.isOwner)
        .map((p) => p.id)
        .toSet();
    final matchOwnerIds = finished.players
        .where((p) => ownerIds.contains(p.playerId))
        .map((p) => p.playerId)
        .toSet();
    bool? won;
    if (matchOwnerIds.isNotEmpty) {
      won = ScoreEngine.winnerIds(finished)
          .any((id) => matchOwnerIds.contains(id));
    }
    final startedAt = finished.session.startedAt;
    final finishedAt = finished.session.finishedAt ?? DateTime.now();
    final durationMs = finishedAt.difference(startedAt).inMilliseconds;
    try {
      final game = await gameProvider.recordScorePlay(
        gameId: finished.session.gameId,
        title: finished.session.gameTitle,
        won: won,
        durationMs: durationMs > 0 ? durationMs : null,
      );
      if (game != null && finished.session.gameId != game.id) {
        await score.linkGame(game.id);
      }
    } catch (_) {
      // History tracking must not roll back a finished match on screen.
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
    final l10n = AppLocalizations.of(context);
    final action = await showDialog<_OutcomeAction>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final dialogL10n = AppLocalizations.of(dialogContext);
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          icon: Icon(
            Icons.emoji_events,
            size: 48,
            color: theme.colorScheme.tertiary,
          ),
          title: Text(
            dialogL10n.scoreTargetReachedTitle(names),
            textAlign: TextAlign.center,
          ),
          content: SingleChildScrollView(
            child: Text(
              dialogL10n.scoreTargetReachedBody(names, topScore),
              textAlign: TextAlign.center,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext)
                      .pop(_OutcomeAction.continuePlaying),
              child: Text(dialogL10n.scoreContinueForSecond),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(_OutcomeAction.finish),
              child: Text(dialogL10n.scoreEndGame),
            ),
          ],
        );
      },
    );
    if (action == _OutcomeAction.finish && mounted) {
      await _finishMatch(l10n, score, detail);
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
  static final _digitsFormatter = FilteringTextInputFormatter.digitsOnly;

  late final Map<String, TextEditingController> _controllers;
  late final Map<String, TextEditingController> _categoryControllers;
  String? _error;

  ScoreRuleDefinition get _rule =>
      ScoreRules.of(widget.detail.session.scoringRule);

  static String _categoryKey(String playerId, String categoryId) =>
      '$playerId::$categoryId';

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final player in widget.detail.players)
        player.playerId: TextEditingController(),
    };
    _categoryControllers = {
      if (_rule.usesCategories)
        for (final player in widget.detail.players)
          for (final category in _rule.categories)
            _categoryKey(player.playerId, category.id): TextEditingController(),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final controller in _categoryControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  int _categoryPointsFor(String playerId) {
    final counts = <String, int>{};
    for (final category in _rule.categories) {
      final raw =
          _categoryControllers[_categoryKey(playerId, category.id)]?.text
              .trim() ??
          '';
      counts[category.id] = int.tryParse(raw) ?? 0;
    }
    return ScoreRules.pointsFor(widget.detail.session.scoringRule, counts);
  }

  void _submit(AppLocalizations l10n) {
    final result = <String, int>{};
    if (_rule.usesCategories) {
      for (final player in widget.detail.players) {
        final counts = <String, int>{};
        for (final category in _rule.categories) {
          final raw =
              _categoryControllers[_categoryKey(player.playerId, category.id)]
                  ?.text
                  .trim() ??
              '';
          if (raw.isEmpty) {
            counts[category.id] = 0;
            continue;
          }
          final parsed = int.tryParse(raw);
          if (parsed == null) {
            setState(() => _error = l10n.scoreInvalidPoints);
            return;
          }
          counts[category.id] = parsed;
        }
        result[player.playerId] = ScoreRules.pointsFor(
          widget.detail.session.scoringRule,
          counts,
        );
      }
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(result);
      return;
    }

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

  Widget _buildCategoryCard(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    ScoreSessionPlayer player,
    int playerIndex,
    int total,
  ) {
    final categories = _rule.categories;
    final isLastPlayer = playerIndex == widget.detail.players.length - 1;
    final preview = _categoryPointsFor(player.playerId);
    return ThemeContainer(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  player.playerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                l10n.scoreCurrentTotal(total),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var c = 0; c < categories.length; c++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.scoreCategoryLabel(categories[c].id),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 76,
                    child: TextField(
                      key: ValueKey(
                        'score-cat-${player.playerId}-${categories[c].id}',
                      ),
                      controller:
                          _categoryControllers[_categoryKey(
                            player.playerId,
                            categories[c].id,
                          )],
                      autofocus: playerIndex == 0 && c == 0,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      textInputAction:
                          isLastPlayer && c == categories.length - 1
                          ? TextInputAction.done
                          : TextInputAction.next,
                      inputFormatters: [_digitsFormatter],
                      onChanged: (_) => setState(() {}),
                      onSubmitted: isLastPlayer && c == categories.length - 1
                          ? (_) => _submit(l10n)
                          : null,
                      decoration: const InputDecoration(
                        hintText: '0',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              l10n.scoreRoundPreview(preview),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.secondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final players = widget.detail.players;
    final totals = ScoreEngine.totals(widget.detail);
    final hPad = MediaQuery.sizeOf(context).width < 400 ? 16.0 : 24.0;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.scoreRound(widget.detail.rounds.length + 1),
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              if (widget.detail.session.scoringRule != ScoreRule.standard) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.scoreRuleLabel(widget.detail.session.scoringRule.value),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              for (var i = 0; i < players.length; i++)
                if (_rule.usesCategories)
                  _buildCategoryCard(
                    context,
                    l10n,
                    theme,
                    players[i],
                    i,
                    totals[players[i].playerId] ?? 0,
                  )
                else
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
