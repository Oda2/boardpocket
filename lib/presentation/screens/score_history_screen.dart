import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/game.dart';
import '../../data/models/score_session.dart';
import '../providers/providers.dart';
import '../widgets/widgets.dart';
import 'score_match_edit_screen.dart';
import 'score_screen.dart';

/// Full listing of matches that already happened (finished and
/// abandoned), newest first, with search by game/player and a status
/// filter. Tapping a match opens it read-only; the pencil corrects
/// which game the match represents.
class ScoreHistoryScreen extends StatefulWidget {
  const ScoreHistoryScreen({super.key});

  @override
  State<ScoreHistoryScreen> createState() => _ScoreHistoryScreenState();
}

class _ScoreHistoryScreenState extends State<ScoreHistoryScreen> {
  final _search = TextEditingController();
  String _filter = 'all';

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
      appBar: AppBar(title: Text(l10n.scoreHistoryTitle)),
      bottomNavigationBar: const BottomTabBar(activeRoute: '/score-history'),
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                    child: TextField(
                      key: const ValueKey('score-history-search'),
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: l10n.scoreHistorySearch,
                        prefixIcon: const Icon(Icons.search),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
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
                            onSelected: (_) => setState(() => _filter = value),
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

/// One past match: game cover, date, players, winner (or abandoned)
/// and the edit/delete actions. Shared by the history listing and
/// the score tab's latest matches.
class ScoreMatchTile extends StatelessWidget {
  final ScoreSessionDetail detail;
  final VoidCallback? onTap;

  const ScoreMatchTile({super.key, required this.detail, this.onTap});

  Game? _linkedGame(BuildContext context) {
    try {
      final games = context.watch<GameProvider>().allGames;
      for (final game in games) {
        if (game.id == detail.session.gameId) return game;
      }
      final title = detail.session.gameTitle.trim().toLowerCase();
      for (final game in games) {
        if (game.title.trim().toLowerCase() == title) return game;
      }
    } on ProviderNotFoundException {
      return null;
    }
    return null;
  }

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
    final session = detail.session;
    final game = _linkedGame(context);
    final winners = [
      for (final player in detail.players)
        if (player.placement == 1) player.playerName,
    ];
    final date = session.finishedAt ?? session.startedAt;
    final subtitle = [
      l10n.formatDate(date),
      detail.players.map((p) => p.playerName).join(', '),
      if (session.status == 'abandoned')
        l10n.scoreHistoryAbandoned
      else if (winners.isNotEmpty)
        '${l10n.scoreWinner}: ${winners.join(', ')}',
      if (detail.audit.isNotEmpty) l10n.scoreMatchEdited,
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 48,
            height: 48,
            child: AdaptiveImage(
              localPath: game?.imagePath,
              title: session.gameTitle,
              catalogSlug: game?.catalogSlug,
              fit: BoxFit.cover,
            ),
          ),
        ),
        title: Text(session.gameTitle),
        subtitle: Text(subtitle),
        trailing: PopupMenuButton<String>(
          key: ValueKey('score-match-menu-${session.id}'),
          tooltip: l10n.scoreEditMatch,
          onSelected: (value) {
            if (value == 'edit') {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ScoreMatchEditScreen(sessionId: session.id),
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
        onTap: onTap,
      ),
    );
  }
}
