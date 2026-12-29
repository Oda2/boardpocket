import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/game.dart';
import '../../data/models/score_session.dart';
import '../providers/providers.dart';
import '../widgets/widgets.dart';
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

/// One past match: game, date, players, winner (or abandoned) and
/// the edit-game action. Shared by the history listing and the
/// score tab's latest matches.
class ScoreMatchTile extends StatelessWidget {
  final ScoreSessionDetail detail;
  final VoidCallback? onTap;

  const ScoreMatchTile({super.key, required this.detail, this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = detail.session;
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
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          session.status == 'abandoned'
              ? Icons.flag_outlined
              : Icons.emoji_events_outlined,
        ),
        title: Text(session.gameTitle),
        subtitle: Text(subtitle),
        trailing: IconButton(
          key: ValueKey('score-edit-game-${session.id}'),
          tooltip: l10n.scoreEditGame,
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => showEditMatchGameDialog(context, detail),
        ),
        onTap: onTap,
      ),
    );
  }
}

/// Corrects which game a match represents: type a free-form title or
/// pick a game from the collection to link it. Saving updates the
/// session row, so history, ranking and people profiles reflect it.
Future<void> showEditMatchGameDialog(
  BuildContext context,
  ScoreSessionDetail detail,
) async {
  final l10n = AppLocalizations.of(context);
  final score = context.read<ScoreProvider>();
  List<Game> games = const [];
  try {
    games = context.read<GameProvider>().games;
  } on ProviderNotFoundException {
    games = const [];
  }
  final titleController = TextEditingController(text: detail.session.gameTitle);
  String? selectedGameId = detail.session.gameId;

  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(l10n.scoreEditGame),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.scoreEditGameHint,
                  style: Theme.of(dialogContext).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('score-edit-game-title'),
                  controller: titleController,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.scoreEditGameFree,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    // Typing a different name unlinks the collection
                    // game: the match becomes free-form again.
                    final selected = games.where((g) => g.id == selectedGameId);
                    if (selected.isNotEmpty &&
                        selected.first.title != value.trim()) {
                      setDialogState(() => selectedGameId = null);
                    } else {
                      setDialogState(() {});
                    }
                  },
                ),
                if (games.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    l10n.scoreEditGameCollection,
                    style: Theme.of(dialogContext).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final game in games)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              selectedGameId == game.id
                                  ? Icons.check_circle
                                  : Icons.circle_outlined,
                            ),
                            title: Text(game.title),
                            selected: selectedGameId == game.id,
                            onTap: () => setDialogState(() {
                              selectedGameId = game.id;
                              titleController.text = game.title;
                            }),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('score-edit-game-save'),
            onPressed: titleController.text.trim().isEmpty
                ? null
                : () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.save),
          ),
        ],
      ),
    ),
  );

  if (saved != true) return;
  await score.editSessionGame(
    detail.session.id,
    title: titleController.text,
    gameId: selectedGameId,
  );
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(l10n.scoreEditGameSaved)));
}
