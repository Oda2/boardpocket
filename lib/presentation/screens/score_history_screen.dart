import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/utils/display_format.dart';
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
  int? _filterYear;
  int? _filterMonth;
  String? _gameFilter;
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

  bool get _hasActiveFilter =>
      _filter != 'all' ||
      _filterYear != null ||
      _filterMonth != null ||
      _gameFilter != null;

  DateTime _matchDate(ScoreSessionDetail detail) =>
      detail.session.finishedAt ?? detail.session.startedAt;

  String _periodLabel(AppLocalizations l10n, Locale locale) {
    if (_filterYear == null) return l10n.scoreHistoryDateFilter;
    if (_filterMonth == null) return '$_filterYear';
    final month = DateFormat.MMM(locale.languageCode)
        .format(DateTime(_filterYear!, _filterMonth!, 1));
    return '$month $_filterYear';
  }

  Future<void> _pickDateFilter(AppLocalizations l10n) async {
    final score = context.read<ScoreProvider>();
    final years = {
      for (final detail in score.pastHistory) _matchDate(detail).year,
      ?_filterYear,
      DateTime.now().year,
    }.toList()..sort((a, b) => b.compareTo(a));
    final picked = await showModalBottomSheet<_DateFilterResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DateFilterSheet(
        l10n: l10n,
        years: years,
        initialYear: _filterYear,
        initialMonth: _filterMonth,
        onChanged: (result) {
          if (!mounted) return;
          setState(() {
            _filterYear = result.year;
            _filterMonth = result.month;
          });
        },
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _filterYear = picked.year;
      _filterMonth = picked.month;
    });
  }

  Future<void> _pickGameFilter(AppLocalizations l10n) async {
    final score = context.read<ScoreProvider>();
    final titles = <String>[];
    final seen = <String>{};
    for (final detail in score.pastHistory) {
      final title = detail.session.gameTitle.trim();
      if (title.isEmpty) continue;
      final key = title.toLowerCase();
      if (seen.add(key)) titles.add(title);
    }
    titles.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _GameFilterSheet(
        l10n: l10n,
        titles: titles,
        initialTitle: _gameFilter,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _gameFilter = picked.isEmpty ? null : picked);
  }

  void _clearHistoryFilters() {
    setState(() {
      _filter = 'all';
      _filterYear = null;
      _filterMonth = null;
      _gameFilter = null;
    });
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
            (_filterYear == null || _matchDate(detail).year == _filterYear) &&
            (_filterMonth == null ||
                _matchDate(detail).month == _filterMonth) &&
            (_gameFilter == null ||
                detail.session.gameTitle.trim().toLowerCase() ==
                    _gameFilter!.trim().toLowerCase()) &&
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
                            color: _hasActiveFilter
                                ? theme.colorScheme.primary
                                : null,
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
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
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              FilterChip(
                                key: const ValueKey(
                                  'score-history-date-filter',
                                ),
                                avatar: const Icon(
                                  Icons.calendar_month_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  _periodLabel(
                                    l10n,
                                    Localizations.localeOf(context),
                                  ),
                                ),
                                selected:
                                    _filterYear != null || _filterMonth != null,
                                onSelected: (_) => _pickDateFilter(l10n),
                              ),
                              FilterChip(
                                key: const ValueKey(
                                  'score-history-game-filter',
                                ),
                                avatar: const Icon(
                                  Icons.casino_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  _gameFilter ?? l10n.scoreHistoryGameFilter,
                                ),
                                selected: _gameFilter != null,
                                onSelected: (_) => _pickGameFilter(l10n),
                              ),
                              if (_filterYear != null ||
                                  _filterMonth != null ||
                                  _gameFilter != null)
                                TextButton(
                                  key: const ValueKey(
                                    'score-history-clear-filters',
                                  ),
                                  onPressed: _clearHistoryFilters,
                                  child: Text(l10n.scoreHistoryClearFilters),
                                ),
                            ],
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

  Future<void> _showOptions(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final session = detail.session;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  l10n.scoreMatchOptions,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              SelectionTile(
                key: ValueKey('score-match-edit-${session.id}'),
                index: 0,
                leading: const Icon(Icons.edit_outlined),
                title: Text(l10n.scoreEditMatch),
                onTap: () => Navigator.of(sheetContext).pop('edit'),
              ),
              SelectionTile(
                key: ValueKey('score-match-delete-${session.id}'),
                index: 1,
                leading: const Icon(Icons.delete_outline),
                title: Text(l10n.scoreDeleteMatch),
                onTap: () => Navigator.of(sheetContext).pop('delete'),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || action == null) return;
    if (action == 'edit') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ScoreMatchEditScreen(sessionId: session.id),
        ),
      );
    } else if (action == 'delete') {
      await _delete(context);
    }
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
    final duration = session.trackedDuration;
    final coverSize = compact ? 52.0 : 64.0;
    final compactMobile = compact && MediaQuery.sizeOf(context).width < 600;

    return Card(
      key: ValueKey('score-match-${session.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        onLongPress: compactMobile ? () => _showOptions(context) : null,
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
                                '${duration == null ? '' : ' · ${formatMatchDuration(duration)}'}'
                          : l10n.formatDate(date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (!compact)
                      Text(
                        [
                          l10n.scorePlayersCount(detail.players.length),
                          if (duration != null) formatMatchDuration(duration),
                          if (session.judgeName != null) session.judgeName!,
                          if (detail.audit.isNotEmpty) l10n.scoreMatchEdited,
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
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
                  width: compact ? 96 : 104,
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
                        textAlign: TextAlign.center,
                        softWrap: true,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                        maxLines: 3,
                      ),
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
              if (!compactMobile)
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

class _DateFilterResult {
  final int? year;
  final int? month;
  const _DateFilterResult({this.year, this.month});
}

class _DateFilterSheet extends StatefulWidget {
  final AppLocalizations l10n;
  final List<int> years;
  final int? initialYear;
  final int? initialMonth;
  final ValueChanged<_DateFilterResult>? onChanged;

  const _DateFilterSheet({
    required this.l10n,
    required this.years,
    this.initialYear,
    this.initialMonth,
    this.onChanged,
  });

  @override
  State<_DateFilterSheet> createState() => _DateFilterSheetState();
}

class _DateFilterSheetState extends State<_DateFilterSheet> {
  late int? _year = widget.initialYear;
  late int? _month = widget.initialMonth;

  void _update(VoidCallback change) {
    setState(change);
    widget.onChanged?.call(_DateFilterResult(year: _year, month: _month));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final locale = Localizations.localeOf(context);
    final theme = Theme.of(context);
    final months = DateFormat.MMM(locale.languageCode);
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            key: const ValueKey('score-history-date-sheet'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.scoreHistoryDateTitle,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              Text(l10n.scoreHistoryYear, style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ChoiceChip(
                    key: const ValueKey('score-history-year-all'),
                    label: Text(l10n.scoreHistoryYearAll),
                    selected: _year == null,
                    onSelected: (_) => _update(() {
                      _year = null;
                      _month = null;
                    }),
                  ),
                  for (final year in widget.years)
                    ChoiceChip(
                      key: ValueKey('score-history-year-$year'),
                      label: Text('$year'),
                      selected: _year == year,
                      onSelected: (_) => _update(() {
                        _year = year;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(l10n.scoreHistoryMonth, style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              if (_year == null)
                Text(
                  l10n.scoreHistoryDateAll,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      key: const ValueKey('score-history-month-all'),
                      label: Text(l10n.scoreHistoryMonthAll),
                      selected: _month == null,
                      onSelected: (_) => _update(() => _month = null),
                    ),
                    for (var m = 1; m <= 12; m++)
                      ChoiceChip(
                        key: ValueKey('score-history-month-$m'),
                        label: Text(months.format(DateTime(2020, m, 1))),
                        selected: _month == m,
                        onSelected: (_) => _update(() => _month = m),
                      ),
                  ],
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Flexible(
                    child: TextButton(
                      key: const ValueKey('score-history-date-clear'),
                      onPressed: () {
                        _update(() {
                          _year = null;
                          _month = null;
                        });
                        Navigator.of(context).pop(const _DateFilterResult());
                      },
                      child: Text(
                        l10n.scoreHistoryDateAll,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey('score-history-date-apply'),
                    onPressed: () =>
                        Navigator.of(context)
                            .pop(_DateFilterResult(year: _year, month: _month)),
                    child: Text(l10n.scoreHistoryApply),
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

class _GameFilterSheet extends StatefulWidget {
  final AppLocalizations l10n;
  final List<String> titles;
  final String? initialTitle;

  const _GameFilterSheet({
    required this.l10n,
    required this.titles,
    this.initialTitle,
  });

  @override
  State<_GameFilterSheet> createState() => _GameFilterSheetState();
}

class _GameFilterSheetState extends State<_GameFilterSheet> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final needle = _query.text.trim().toLowerCase();
    final visible = [
      for (final title in widget.titles)
        if (needle.isEmpty || title.toLowerCase().contains(needle)) title,
    ];
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                child: Text(
                  l10n.scoreHistoryGameTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: TextField(
                  key: const ValueKey('score-history-game-search'),
                  controller: _query,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: l10n.scoreHistorySearch,
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  children: [
                    ListTile(
                      key: const ValueKey('score-history-game-all'),
                      leading: const Icon(Icons.clear_all_rounded),
                      title: Text(l10n.scoreHistoryGameAll),
                      trailing: widget.initialTitle == null
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Navigator.of(context).pop(''),
                    ),
                    for (final (index, title) in visible.indexed)
                      SelectionTile(
                        key: ValueKey('score-history-game-$title'),
                        index: index,
                        selected:
                            widget.initialTitle?.toLowerCase() ==
                            title.toLowerCase(),
                        title: Text(title),
                        trailing:
                            widget.initialTitle?.toLowerCase() ==
                                title.toLowerCase()
                            ? const Icon(Icons.check)
                            : null,
                        onTap: () => Navigator.of(context).pop(title),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
