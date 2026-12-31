import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/game.dart';
import '../../data/models/score_session.dart';
import '../../data/services/score_engine.dart';
import '../providers/providers.dart';
import '../widgets/widgets.dart';
import 'score_match_edit_screen.dart';
import 'score_screen.dart';

/// Full listing of matches that already happened (finished and
/// abandoned), newest first, with search by game/player and a status
/// filter. Tapping a match opens it read-only; the menu corrects or
/// deletes the match. Layout follows the reference mockup: big
/// "Histórico" title, subtitle, search and winner cards.
class ScoreHistoryScreen extends StatefulWidget {
  const ScoreHistoryScreen({super.key});

  @override
  State<ScoreHistoryScreen> createState() => _ScoreHistoryScreenState();
}

class _ScoreHistoryScreenState extends State<ScoreHistoryScreen> {
  final _search = TextEditingController();
  String _filter = 'all';
  bool _showFilters = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ScoreProvider>().loadActive();
      try {
        context.read<GameProvider>().loadGames();
      } on ProviderNotFoundException {
        // Edit dialog falls back to a free-form title.
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openMatch(ScoreSession session) async {
    final score = context.read<ScoreProvider>();
    await score.open(session.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ScoreScreen(readOnly: true),
      ),
    );
    score.clearDetail();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final score = context.watch<ScoreProvider>();
    final query = _search.text.trim().toLowerCase();
    final matches = [
      for (final detail in score.pastHistory)
        if ((_filter == 'all' || detail.session.status == _filter) &&
            (query.isEmpty ||
                detail.session.gameTitle.toLowerCase().contains(query) ||
                detail.players.any(
                  (p) => p.playerName.toLowerCase().contains(query),
                )))
          detail,
    ];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const ValueKey('score-history-back'),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const SizedBox.shrink(),
      ),
      bottomNavigationBar: const BottomTabBar(activeRoute: '/score-history'),
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                    child: Text(
                      l10n.scoreHistoryHeading,
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 2, 24, 16),
                    child: Text(
                      l10n.scoreHistorySubtitle,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: TextField(
                      key: const ValueKey('score-history-search'),
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: l10n.scoreHistorySearch,
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          key: const ValueKey('score-history-filter-toggle'),
                          tooltip: l10n.scoreHistoryAll,
                          icon: Icon(
                            Icons.tune_rounded,
                            color: _filter == 'all'
                                ? null
                                : theme.colorScheme.primary,
                          ),
                          onPressed: () =>
                              setState(() => _showFilters = !_showFilters),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  if (_showFilters)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (final (value, label) in [
                            ('all', l10n.scoreHistoryAll),
                            ('finished', l10n.scoreHistoryFinished),
                            ('abandoned', l10n.scoreHistoryAbandoned),
                          ])
                            ChoiceChip(
                              label: Text(label),
                              selected: _filter == value,
                              onSelected: (_) =>
                                  setState(() => _filter = value),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: matches.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                score.pastHistory.isEmpty
                                    ? l10n.scoreHistoryEmpty
                                    : l10n.scoreHistoryNoResults,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                            itemCount: matches.length,
                            itemBuilder: (context, index) => ScoreMatchTile(
                              detail: matches[index],
                              onTap: () => _openMatch(matches[index].session),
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

/// Cover of the game a match represents: linked game first, then an
/// exact title match in the collection, else the initial fallback.
Game? scoreLinkedGame(BuildContext context, ScoreSession session) {
  try {
    final games = context.watch<GameProvider>().allGames;
    for (final game in games) {
      if (game.id == session.gameId) return game;
    }
    final title = session.gameTitle.trim().toLowerCase();
    for (final game in games) {
      if (game.title.trim().toLowerCase() == title) return game;
    }
  } on ProviderNotFoundException {
    return null;
  }
  return null;
}

/// One past match in the mockup pattern: cover on the left, game,
/// date and player count, and on the right the winner with crown
/// and points. [compact] is the Placar home "Últimas partidas"
/// variant (winner name only). Shared by history and score home.
class ScoreMatchTile extends StatelessWidget {
  final ScoreSessionDetail detail;
  final VoidCallback? onTap;
  final bool compact;

  const ScoreMatchTile({
    super.key,
    required this.detail,
    this.onTap,
    this.compact = false,
  });

  Future<void> _delete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final score = context.read<ScoreProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.scoreDeleteMatchTitle),
        content: Text(l10n.scoreDeleteMatchBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('score-delete-match-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.scoreDeleteMatch),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await score.deleteMatch(detail.session.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.scoreDeleteMatchDone)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final session = detail.session;
    final game = scoreLinkedGame(context, session);
    final totals = ScoreEngine.totals(detail);
    final winners = [
      for (final player in detail.players)
        if (player.placement == 1) player,
    ];
    final date = session.finishedAt ?? session.startedAt;
    final coverSize = compact ? 52.0 : 64.0;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: EdgeInsets.all(compact ? 10 : 12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: coverSize,
                  height: coverSize,
                  child: AdaptiveImage(
                    localPath: game?.imagePath,
                    title: session.gameTitle,
                    catalogSlug: game?.catalogSlug,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.gameTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      compact
                          ? '${l10n.formatDate(date)} · '
                                '${l10n.scorePlayersCount(detail.players.length)}'
                          : l10n.formatDate(date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (!compact)
                      Row(
                        children: [
                          Icon(
                            Icons.people_outline,
                            size: 16,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              l10n.scorePlayersCount(detail.players.length),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          if (detail.audit.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                l10n.scoreMatchEdited,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.tertiary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (session.status == 'abandoned')
                SizedBox(
                  width: 64,
                  child: Text(
                    l10n.scoreHistoryAbandoned,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else if (winners.isNotEmpty)
                SizedBox(
                  width: compact ? 56 : 64,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.workspace_premium_rounded,
                        size: compact ? 20 : 24,
                        color: theme.colorScheme.tertiary,
                      ),
                      if (!compact)
                        Text(
                          l10n.scoreWinner,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      Text(
                        winners.map((p) => p.playerName).join(', '),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (!compact)
                        Text(
                          l10n.scorePointsShort(
                            winners.first.finalTotal ??
                                totals[winners.first.playerId] ??
                                0,
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              PopupMenuButton<String>(
                key: ValueKey('score-match-menu-${session.id}'),
                tooltip: l10n.scoreEditMatch,
                icon: const Icon(Icons.more_vert, size: 20),
                padding: EdgeInsets.zero,
                onSelected: (value) {
                  if (value == 'edit') {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ScoreMatchEditScreen(sessionId: session.id),
                      ),
                    );
                  } else if (value == 'delete') {
                    _delete(context);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: Text(l10n.scoreEditMatch),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: const Icon(Icons.delete_outline),
                      title: Text(l10n.scoreDeleteMatch),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
