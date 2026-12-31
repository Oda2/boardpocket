import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../router/router.dart';

import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/display_format.dart';
import '../../data/catalog/catalog_service.dart';
import '../../data/models/models.dart';
import '../../data/services/game_match_stats.dart';
import '../../data/services/services.dart';
import '../providers/game_provider.dart';
import '../providers/wishlist_provider.dart';
import '../providers/score_provider.dart';
import '../widgets/catalog_download.dart';
import 'score_history_screen.dart';
import 'score_screen.dart';

import 'package:uuid/uuid.dart';

class GameDetailScreen extends StatefulWidget {
  final String gameId;

  /// Injectable tutorial search service (tests use a mocked HTTP client).
  final TutorialVideoService? tutorialVideoService;

  /// Injectable AI hand-off service (tests inject a fake gateway).
  final AiHandoffService? aiHandoffService;

  const GameDetailScreen({
    super.key,
    required this.gameId,
    this.tutorialVideoService,
    this.aiHandoffService,
  });

  @override
  State<GameDetailScreen> createState() => _GameDetailScreenState();
}

class _GameDetailScreenState extends State<GameDetailScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late final TutorialVideoService _tutorialService;
  late final AiHandoffService _aiService;

  Game? _game;
  List<PlayRecord> _history = const [];
  List<GameExpansion> _expansions = const [];
  bool _isLoading = true;
  bool _loadFailed = false;

  List<TutorialVideo> _tutorialVideos = const [];
  bool _tutorialLoading = false;
  bool _tutorialFailed = false;
  String? _tutorialQueryKey;
  String? _lastLanguageCode;

  List<AiAssistant> _aiInstalled = const [];
  bool _aiChecking = false;
  bool _aiChecked = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(_handleTabChange);
    _tutorialService = widget.tutorialVideoService ?? TutorialVideoService();
    _aiService = widget.aiHandoffService ?? AiHandoffService();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadGame();
    });
  }

  bool get _hasExpansions => _expansions.isNotEmpty;
  int get _tutorialTabIndex => _hasExpansions ? 4 : 3;
  int get _aiTabIndex => _hasExpansions ? 5 : 4;

  void _syncExpansionTab() {
    final target = _hasExpansions ? 6 : 5;
    if (_tabController.length == target) return;
    final index = _tabController.index.clamp(0, target - 1);
    final old = _tabController;
    old.removeListener(_handleTabChange);
    _tabController = TabController(
      length: target,
      initialIndex: index,
      vsync: this,
    );
    _tabController.addListener(_handleTabChange);
    // The current frame may still rebuild TabBar/TabBarView with the
    // new controller; dispose the old one after the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final languageCode = Localizations.localeOf(context).languageCode;
    if (_lastLanguageCode != null && _lastLanguageCode != languageCode) {
      _scheduleTutorialsIfVisible();
    }
    _lastLanguageCode = languageCode;
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  void _handleTabChange() {
    if (_tabController.index == _tutorialTabIndex) {
      _ensureTutorialsLoaded();
    }
    if (_tabController.index == _aiTabIndex) {
      _ensureAiAppsChecked();
    }
  }

  void _scheduleTutorialsIfVisible() {
    if (_tabController.index != _tutorialTabIndex) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ensureTutorialsLoaded();
    });
  }

  void _scheduleAiAppsIfVisible() {
    if (_tabController.index != _aiTabIndex) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ensureAiAppsChecked();
    });
  }

  /// [showLoading] is false on reloads (returning from edit, after a
  /// recorded play) so the screen doesn't flash a full spinner over
  /// content that is already on screen.
  Future<void> _loadGame({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _loadFailed = false;
      });
    }
    try {
      final provider = context.read<GameProvider>();
      final game = await provider.getGameById(widget.gameId);
      final history = game == null
          ? const <PlayRecord>[]
          : await provider.getPlayHistory(widget.gameId);
      final expansions = game == null
          ? const <GameExpansion>[]
          : await provider.getExpansions(widget.gameId);
      if (!mounted) return;
      setState(() {
        _game = game;
        _history = history;
        _expansions = expansions;
        _isLoading = false;
        _loadFailed = game == null;
        _syncExpansionTab();
      });
      if (game != null) {
        _scheduleTutorialsIfVisible();
        _scheduleAiAppsIfVisible();
        final scoreProvider = _maybeScoreProvider(context);
        if (scoreProvider != null) {
          unawaited(scoreProvider.loadActive());
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        // A failed silent reload keeps the game already on screen.
        _loadFailed = _game == null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return const Scaffold(body: Center(child: AppLoading()));
    }
    if (_loadFailed || _game == null) {
      return Scaffold(
        body: EmptyState(
          icon: Icons.error_outline,
          title: l10n.gameNotFound,
          subtitle: l10n.loadError,
          action: ElevatedButton(
            onPressed: () => context.popOrGo(),
            child: Text(l10n.goBack),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            _buildSliverAppBar(isDark),
            SliverToBoxAdapter(
              child: Transform.translate(
                offset: const Offset(0, -30),
                child: _buildHeader(l10n, isDark),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarDelegate(
                TabBar(
                  controller: _tabController,
                  labelColor: AppColors.primary,
                  unselectedLabelColor: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant,
                  indicatorColor: AppColors.primary,
                  tabs: [
                    Tab(text: l10n.tabOverview),
                    Tab(text: l10n.tabPlays),
                    Tab(text: l10n.rules),
                    if (_hasExpansions) Tab(text: l10n.tabExpansions),
                    Tab(text: l10n.tabTutorial),
                    Tab(text: l10n.tabAi),
                  ],
                ),
                Theme.of(context).scaffoldBackgroundColor,
              ),
            ),
          ],
          body: TabBarView(
            controller: _tabController,
            children: [
              _tabScroll(_buildOverviewTab(context, l10n, isDark)),
              _buildPlaysTab(context, l10n),
              _tabScroll(_buildRulesTab(context, l10n)),
              if (_hasExpansions)
                _tabScroll(_buildExpansionsTab(context, l10n)),
              _tabScroll(_buildTutorialTab(context, l10n)),
              _tabScroll(_buildAiTab(context, l10n)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabScroll(List<Widget> children) {
    return PaperBackground(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
        children: children,
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n, bool isDark) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      child: PaperBackground(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTitleSection(isDark),
              const SizedBox(height: 16),
              _buildStatsRow(l10n, isDark),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildOverviewTab(
    BuildContext context,
    AppLocalizations l10n,
    bool isDark,
  ) {
    final lang = Localizations.localeOf(context).languageCode;
    final description = _game!.localizedDescription(lang);
    return [
      if (!_game!.isOwned) ...[
        _buildOutsideCollectionCard(context, l10n),
        const SizedBox(height: 24),
      ],
      Row(
        children: [
          Expanded(
            child: AppButton(
              label: l10n.startMatch,
              icon: Icons.play_arrow_rounded,
              onPressed: () => _startMatch(context),
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      _buildStatsCards(l10n),
      const SizedBox(height: 32),
      _buildLastPlayedSection(l10n, isDark),
      const SizedBox(height: 32),
      Text(l10n.description, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      Text(
        description ?? l10n.noDescription,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: 24),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: const ValueKey('game-add-expansion'),
          onPressed: () => _addExpansion(context, l10n),
          icon: const Icon(Icons.extension_outlined, size: 18),
          label: Text(l10n.addExpansion),
        ),
      ),
      const SizedBox(height: 16),
      _buildWishlistButton(context, l10n),
    ];
  }

  List<Widget> _buildExpansionsTab(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              l10n.expansionsTitle,
              style: theme.textTheme.headlineSmall,
            ),
          ),
          TextButton.icon(
            key: const ValueKey('expansion-add-button'),
            onPressed: () => _addExpansion(context, l10n),
            icon: const Icon(Icons.add, size: 18),
            label: Text(l10n.addExpansion),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        l10n.expansionsSubtitle,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 16),
      if (_expansions.isEmpty)
        Text(
          l10n.expansionsEmpty,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        )
      else
        for (final expansion in _expansions)
          Card(
            key: ValueKey('expansion-card-${expansion.id}'),
            margin: const EdgeInsets.only(bottom: 10),
            child: Column(
              children: [
                ListTile(
                  leading: Checkbox(
                    key: ValueKey('expansion-owned-${expansion.id}'),
                    value: expansion.isOwned,
                    onChanged: (value) => _toggleExpansionOwned(
                      context,
                      l10n,
                      expansion,
                      value ?? false,
                    ),
                  ),
                  title: Text(expansion.name),
                  subtitle: expansion.description == null
                      ? null
                      : Text(expansion.description!),
                  trailing: IconButton(
                    key: ValueKey('expansion-delete-${expansion.id}'),
                    tooltip: l10n.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _deleteExpansion(context, l10n, expansion),
                  ),
                  onTap: () => _toggleExpansionOwned(
                    context,
                    l10n,
                    expansion,
                    !expansion.isOwned,
                  ),
                ),
                if (!expansion.isOwned)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildExpansionWishlistAction(
                        context,
                        l10n,
                        expansion,
                      ),
                    ),
                  ),
              ],
            ),
          ),
    ];
  }

  WishlistProvider? _maybeWishlistProvider(
    BuildContext context, {
    bool listen = false,
  }) {
    try {
      return Provider.of<WishlistProvider>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Widget _buildExpansionWishlistAction(
    BuildContext context,
    AppLocalizations l10n,
    GameExpansion expansion,
  ) {
    final wishlist = _maybeWishlistProvider(context, listen: true);
    final onWishlist = wishlist?.findByTitle(expansion.name) != null;
    return OutlinedButton.icon(
      key: ValueKey('expansion-wishlist-${expansion.id}'),
      onPressed: onWishlist
          ? null
          : () => _addExpansionToWishlist(context, l10n, expansion),
      icon: Icon(onWishlist ? Icons.favorite : Icons.favorite_border, size: 18),
      label: Text(
        onWishlist ? l10n.expansionOnWishlist : l10n.expansionAddToWishlist,
      ),
    );
  }

  Future<void> _toggleExpansionOwned(
    BuildContext context,
    AppLocalizations l10n,
    GameExpansion expansion,
    bool owned,
  ) async {
    final provider = context.read<GameProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final updated = expansion.copyWith(isOwned: owned);
    try {
      await provider.updateExpansion(updated);
      if (!mounted) return;
      setState(() {
        _expansions = [
          for (final item in _expansions)
            if (item.id == expansion.id) updated else item,
        ];
      });
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }

  Future<void> _addExpansionToWishlist(
    BuildContext context,
    AppLocalizations l10n,
    GameExpansion expansion,
  ) async {
    final wishlist = _maybeWishlistProvider(context);
    if (wishlist == null) return;
    if (wishlist.findByTitle(expansion.name) != null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await wishlist.addItem(
        WishlistItem(
          id: const Uuid().v4(),
          title: expansion.name,
          imagePath: _game?.imagePath,
          players: _game?.players ?? '',
          time: _game?.time ?? '',
          category: _game?.category,
          createdAt: DateTime.now(),
        ),
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.expansionAddedToWishlist)),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }

  Future<void> _addExpansion(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final result = await showDialog<({String name, String notes, bool owned})>(
      context: context,
      builder: (_) => _ExpansionDialog(l10n: l10n),
    );
    if (result == null || !mounted || !context.mounted) return;
    final provider = context.read<GameProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await provider.addExpansion(
        gameId: widget.gameId,
        name: result.name,
        description: result.notes.isEmpty ? null : result.notes,
        isOwned: result.owned,
      );
      if (!mounted) return;
      final expansions = await provider.getExpansions(widget.gameId);
      if (!mounted) return;
      setState(() {
        _expansions = expansions;
        _syncExpansionTab();
      });
      messenger.showSnackBar(SnackBar(content: Text(l10n.expansionAdded)));
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }

  Future<void> _deleteExpansion(
    BuildContext context,
    AppLocalizations l10n,
    GameExpansion expansion,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteExpansionTitle),
        content: Text(l10n.deleteExpansionConfirm(expansion.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('expansion-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !context.mounted) return;
    final provider = context.read<GameProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await provider.deleteExpansion(expansion.id);
      if (!mounted) return;
      final expansions = await provider.getExpansions(widget.gameId);
      if (!mounted) return;
      setState(() {
        _expansions = expansions;
        _syncExpansionTab();
      });
      messenger.showSnackBar(SnackBar(content: Text(l10n.expansionRemoved)));
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.deleteError)));
    }
  }

  ScoreProvider? _maybeScoreProvider(
    BuildContext context, {
    bool listen = false,
  }) {
    try {
      return Provider.of<ScoreProvider>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  /// Matches tab: general analysis (wins/losses, table leaders, total
  /// and average time) plus the dated match history. Manual win/loss
  /// taps and the stopwatch were removed in favor of the score keeper
  /// history and its aggregate numbers.
  Widget _buildPlaysTab(BuildContext context, AppLocalizations l10n) {
    final score = _maybeScoreProvider(context, listen: true);
    final stats = GameMatchStats.compute(
      gameId: widget.gameId,
      gameTitle: _game!.title,
      sessions: score?.pastHistory ?? const [],
      records: _history,
    );
    final showSessions = stats.matches.isNotEmpty;
    final rowCount = showSessions ? stats.matches.length : _history.length;
    return PaperBackground(
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
        itemCount: 1 + rowCount,
        itemBuilder: (context, index) {
          if (index > 0) {
            if (showSessions) {
              return _buildScoreMatchRow(context, stats.matches[index - 1]);
            }
            return _buildPlayHistoryTile(context, l10n, index - 1);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildGameAnalysisCard(context, l10n, stats),
              const SizedBox(height: 28),
              Text(
                l10n.playHistory,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              if (rowCount == 0)
                Text(
                  l10n.playHistoryEmpty,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _analysisMetric({
    required IconData icon,
    required String value,
    required String label,
  }) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGameAnalysisCard(
    BuildContext context,
    AppLocalizations l10n,
    GameMatchStats stats,
  ) {
    final theme = Theme.of(context);
    String durationLabel(int? ms) {
      if (ms == null || ms <= 0) return l10n.gameAnalysisTimeNone;
      return formatMatchDuration(Duration(milliseconds: ms));
    }

    final averageMs = stats.averagePlayTimeMs?.round();
    return ThemeContainer(
      key: const ValueKey('game-analysis-card'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.gameAnalysisTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _analysisMetric(
                  icon: Icons.emoji_events_outlined,
                  value: '${_game!.wins} x ${_game!.losses}',
                  label: l10n.gameAnalysisRecord,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _analysisMetric(
                  icon: Icons.timer_outlined,
                  value: durationLabel(averageMs),
                  label: l10n.gameAnalysisAvgTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _analysisMetric(
                  icon: Icons.schedule_outlined,
                  value: durationLabel(stats.totalPlayTimeMs),
                  label: l10n.gameAnalysisTotalTime,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _analysisMetric(
                  icon: Icons.sports_score_outlined,
                  value: '${_game!.totalPlays}',
                  label: l10n.totalPlays,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            l10n.gameAnalysisTopWinners,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (stats.topWinners.isEmpty)
            Text(
              l10n.gameAnalysisNoWinners,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            for (var i = 0; i < stats.topWinners.length && i < 5; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Text(
                        '${i + 1}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        stats.topWinners[i].playerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      l10n.winsCount(stats.topWinners[i].wins),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildScoreMatchRow(BuildContext context, ScoreSessionDetail detail) {
    return ScoreMatchTile(
      detail: detail,
      onTap: () => _openMatch(context, detail),
    );
  }

  Future<void> _openMatch(
    BuildContext context,
    ScoreSessionDetail detail,
  ) async {
    final score = _maybeScoreProvider(context);
    if (score == null) return;
    await score.open(detail.session.id);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ScoreScreen(readOnly: true),
      ),
    );
    score.clearDetail();
    if (mounted) await _loadGame(showLoading: false);
  }

  List<Widget> _buildRulesTab(BuildContext context, AppLocalizations l10n) {
    final lang = Localizations.localeOf(context).languageCode;
    final rules = _game!.localizedRules(lang);
    if (rules == null) {
      return [
        // Added from the index before the full base was downloaded:
        // contextual invite instead of a dead end. After download,
        // description/rules are filled from the base in place.
        if (_game!.catalogSlug != null)
          CatalogInviteBanner(onDownloaded: _fillFromCatalogBase),
        Text(
          l10n.noRules,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ];
    }
    return [MarkdownView(markdown: rules)];
  }

  Future<void> _fillFromCatalogBase() async {
    final slug = _game?.catalogSlug;
    if (slug == null) return;
    try {
      final entry = await CatalogService().fullGame(slug);
      if (!mounted || entry == null || _game == null) return;
      if (entry.rulesEn.isEmpty && entry.rulesPt.isEmpty) return;
      final updated = _game!.copyWith(
        description: jsonEncode({
          'en': entry.descriptionEn,
          'ptbr': entry.descriptionPt,
        }),
        rulesMarkdown: jsonEncode({'en': entry.rulesEn, 'ptbr': entry.rulesPt}),
        updatedAt: DateTime.now(),
      );
      await context.read<GameProvider>().updateGame(updated);
      if (mounted) setState(() => _game = updated);
    } catch (_) {
      // Invite already explained the state; filling is best effort.
    }
  }

  String _tutorialQueryKeyFor(String languageCode) =>
      '${_game!.title}\u0000$languageCode';

  void _ensureTutorialsLoaded({bool force = false}) {
    if (!mounted || _game == null || _tutorialLoading) return;
    final languageCode = Localizations.localeOf(context).languageCode;
    final key = _tutorialQueryKeyFor(languageCode);
    if (!force && key == _tutorialQueryKey) return;
    _loadTutorials(languageCode, key);
  }

  Future<void> _loadTutorials(String languageCode, String key) async {
    setState(() {
      _tutorialQueryKey = key;
      _tutorialLoading = true;
      _tutorialFailed = false;
    });

    try {
      final videos = await _tutorialService.searchVideos(
        _game!.title,
        languageCode,
      );
      if (!mounted || _tutorialQueryKey != key) return;
      setState(() {
        _tutorialVideos = videos;
        _tutorialLoading = false;
        _tutorialFailed = videos.isEmpty;
      });
    } catch (_) {
      if (!mounted || _tutorialQueryKey != key) return;
      setState(() {
        _tutorialVideos = const [];
        _tutorialLoading = false;
        _tutorialFailed = true;
      });
    }
  }

  List<Widget> _buildTutorialTab(BuildContext context, AppLocalizations l10n) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final queryKey = _tutorialQueryKeyFor(languageCode);
    final showLoading = _tutorialLoading || _tutorialQueryKey != queryKey;

    return [
      _buildTutorialHeader(context, l10n),
      const SizedBox(height: 16),
      if (showLoading)
        _buildTutorialLoading(context, l10n)
      else if (_tutorialFailed || _tutorialVideos.isEmpty)
        _buildTutorialUnavailable(context, l10n)
      else
        for (final video in _tutorialVideos) ...[
          _buildTutorialVideoCard(context, l10n, video),
          const SizedBox(height: 12),
        ],
      const SizedBox(height: 8),
      AppButton(
        label: l10n.tutorialSearchYoutube,
        icon: Icons.smart_display_outlined,
        onPressed: () => _openTutorials(context, l10n),
      ),
    ];
  }

  Widget _buildTutorialHeader(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.play_circle_outline,
              size: 28,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tutorialYoutubeTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.tutorialDesc(_game!.title),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialLoading(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      child: Column(
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.tutorialLoading,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialUnavailable(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(
            Icons.wifi_off_rounded,
            size: 32,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 10),
          Text(
            l10n.tutorialUnavailable,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => _ensureTutorialsLoaded(force: true),
            icon: const Icon(Icons.refresh),
            label: Text(l10n.retry),
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialVideoCard(
    BuildContext context,
    AppLocalizations l10n,
    TutorialVideo video,
  ) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openTutorialVideo(context, l10n, video),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 120,
                  height: 68,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AdaptiveImage(
                        networkUrl: video.thumbnailUrl,
                        fit: BoxFit.cover,
                        errorWidget: Container(
                          color: AppColors.primary.withValues(alpha: 0.10),
                          child: const Icon(
                            Icons.smart_display_outlined,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                      if (video.duration.isNotEmpty)
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              video.duration,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (video.channel.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        video.channel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.open_in_new_rounded,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openTutorials(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final languageCode = Localizations.localeOf(context).languageCode;
    final messenger = ScaffoldMessenger.of(context);
    final title = _game!.title;
    final opened = await TutorialSearch.open(title, languageCode);
    if (!opened && mounted) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.couldNotOpenLink)));
    }
  }

  Future<void> _openTutorialVideo(
    BuildContext context,
    AppLocalizations l10n,
    TutorialVideo video,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final opened = await TutorialSearch.openVideo(video.id);
    if (!opened && mounted) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.couldNotOpenLink)));
    }
  }

  Future<void> _ensureAiAppsChecked() async {
    if (!mounted ||
        _game == null ||
        _aiService.isWeb ||
        _aiChecking ||
        _aiChecked) {
      return;
    }
    setState(() => _aiChecking = true);
    final apps = await _aiService.installedApps();
    if (!mounted) return;
    setState(() {
      _aiInstalled = apps;
      _aiChecking = false;
      _aiChecked = true;
    });
  }

  List<Widget> _buildAiTab(BuildContext context, AppLocalizations l10n) {
    final prompt = l10n.aiPrompt(_game!.title);
    final isWeb = _aiService.isWeb;
    if (!isWeb && !_aiChecked && !_aiChecking) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureAiAppsChecked();
      });
    }
    final checking = !isWeb && (_aiChecking || !_aiChecked);
    final showInstalled = !isWeb && !checking && _aiInstalled.isNotEmpty;
    final showNoApps = !isWeb && !checking && _aiInstalled.isEmpty;
    final showWebsites = isWeb || showNoApps;

    return [
      _buildAiHeader(context, l10n),
      const SizedBox(height: 16),
      _buildAiPromptCard(context, l10n, prompt),
      const SizedBox(height: 16),
      AppButton(
        label: l10n.aiCopyPrompt,
        icon: Icons.copy_rounded,
        isSecondary: true,
        onPressed: () => _copyAiPrompt(context, l10n, prompt),
      ),
      const SizedBox(height: 24),
      if (checking) _buildAiChecking(context, l10n),
      if (showInstalled) ...[
        _buildAiSectionTitle(context, l10n.aiInstalledApps),
        const SizedBox(height: 12),
        for (final app in _aiInstalled) ...[
          _buildAiAssistantTile(
            context,
            app: app,
            optionLabel: _aiOptionLabel(app, l10n),
            onTap: () => _openAiApp(context, l10n, app, prompt),
          ),
          const SizedBox(height: 10),
        ],
      ],
      if (showNoApps) ...[
        _buildAiNoAppsCard(context, l10n),
        const SizedBox(height: 20),
      ],
      if (showWebsites) ...[
        _buildAiSectionTitle(context, l10n.aiOpenWebsites),
        const SizedBox(height: 12),
        for (final app in AiAssistant.values) ...[
          _buildAiAssistantTile(
            context,
            app: app,
            optionLabel: _aiOptionLabel(app, l10n),
            onTap: () => _openAiWebsite(context, l10n, app, prompt),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ];
  }

  Widget _buildAiHeader(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              size: 28,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.aiTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.aiDesc(_game!.title),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiPromptCard(
    BuildContext context,
    AppLocalizations l10n,
    String prompt,
  ) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.aiPromptLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.55,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(prompt, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  Widget _buildAiChecking(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.aiCheckingApps,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiNoAppsCard(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.aiNoApps,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiSectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    );
  }

  String _aiOptionLabel(AiAssistant app, AppLocalizations l10n) =>
      app.canPrefill ? l10n.aiOptionPrefill : l10n.aiOptionCopy;

  IconData _aiIcon(AiAssistant app) => switch (app) {
    AiAssistant.gemini => Icons.auto_awesome_rounded,
    AiAssistant.chatgpt => Icons.chat_bubble_outline_rounded,
    AiAssistant.claude => Icons.psychology_outlined,
    AiAssistant.deepseek => Icons.travel_explore_rounded,
  };

  Widget _buildAiAssistantTile(
    BuildContext context, {
    required AiAssistant app,
    required String optionLabel,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('ai-option-${app.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(_aiIcon(app), color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      optionLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.open_in_new_rounded,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copyAiPrompt(
    BuildContext context,
    AppLocalizations l10n,
    String prompt,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = await _aiService.copyPrompt(prompt);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text(copied ? l10n.aiPromptCopied : l10n.aiCopyFailed)),
    );
  }

  Future<void> _openAiApp(
    BuildContext context,
    AppLocalizations l10n,
    AiAssistant app,
    String prompt,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await _aiService.openApp(app, prompt);
    if (!mounted) return;
    _showAiOpenResult(messenger, l10n, result);
  }

  Future<void> _openAiWebsite(
    BuildContext context,
    AppLocalizations l10n,
    AiAssistant app,
    String prompt,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await _aiService.openWebsite(app, prompt);
    if (!mounted) return;
    _showAiOpenResult(messenger, l10n, result);
  }

  void _showAiOpenResult(
    ScaffoldMessengerState messenger,
    AppLocalizations l10n,
    AiOpenResult result,
  ) {
    String message;
    if (!result.opened) {
      message = l10n.couldNotOpenLink;
    } else if (result.needsPaste && !result.copied) {
      message = l10n.aiCopyFailed;
    } else if (result.needsPaste) {
      message = l10n.aiPromptCopiedPaste;
    } else {
      message = l10n.aiPromptCopied;
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildSliverAppBar(bool isDark) {
    final l10n = AppLocalizations.of(context);
    return SliverAppBar(
      expandedHeight: (_game!.imagePath ?? '').isEmpty ? 170 : 280,
      pinned: true,
      // Opaque once collapsed: a transparent pinned bar let the tab
      // content show through behind the back/edit/delete buttons
      // when scrolled. The expanded cover still paints over this
      // via flexibleSpace, so the hero look is unchanged.
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: _buildCircleButton(
        icon: Icons.arrow_back_ios_new,
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => context.popOrGo(),
      ),
      actions: [
        _buildCircleButton(
          key: const ValueKey('game-detail-start-match'),
          icon: Icons.play_arrow_rounded,
          tooltip: l10n.startMatch,
          onPressed: () => _startMatch(context),
        ),
        _buildCircleButton(
          icon: Icons.edit,
          tooltip: l10n.editGame,
          onPressed: () async {
            // P1-20: reload on return so edits don't leave stale
            // title/stats/cover behind.
            await context.push('/edit-game/${_game!.id}');
            if (!mounted) return;
            await _loadGame(showLoading: false);
          },
        ),
        _buildCircleButton(
          icon: Icons.delete,
          tooltip: AppLocalizations.of(context).delete,
          color: Theme.of(context).colorScheme.error,
          onPressed: _deleteGame,
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Blurred-feel backdrop (dimmed cover) + whole box art
            // contained on top, so square covers are not cropped.
            AdaptiveImage(
              localPath: _game!.imagePath,
              title: _game!.title,
              catalogSlug: _game!.catalogSlug,
            ),
            Container(color: Colors.black.withValues(alpha: 0.35)),
            AdaptiveImage(
              localPath: _game!.imagePath,
              title: _game!.title,
              catalogSlug: _game!.catalogSlug,
              fit: BoxFit.contain,
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.7),
                  ],
                  stops: const [0.5, 1.0],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCircleButton({
    Key? key,
    required IconData icon,
    VoidCallback? onPressed,
    Color? color,
    String? tooltip,
  }) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(20),
        ),
        child: IconButton(
          key: key,
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, color: color ?? Colors.white),
        ),
      ),
    );
  }

  void _startMatch(BuildContext context) {
    context.push('/score?gameId=${Uri.encodeQueryComponent(_game!.id)}');
  }

  Widget _buildOutsideCollectionCard(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      customBackgroundColor: scheme.secondaryContainer.withValues(alpha: 0.55),
      customBorderColor: scheme.secondary.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.bookmark_border_rounded,
                color: scheme.onSecondaryContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.scoreOutsideDetail,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            (_game!.totalPlays > 0 || _game!.lastPlayed != null)
                ? '${l10n.friendsAlreadyPlayed} · ${l10n.playsCount(_game!.totalPlays)}'
                : l10n.friendsNeverPlayed,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSecondaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
          if ((_game!.ownerName ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${l10n.friendsGames} · ${l10n.friendsOwnedBy(_game!.ownerName!)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSecondaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          AppButton(
            label: l10n.scoreAddToCollection,
            icon: Icons.library_add_outlined,
            isSecondary: true,
            onPressed: () => _addToCollection(context, l10n),
          ),
        ],
      ),
    );
  }

  Future<void> _addToCollection(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final game = _game;
    if (game == null) return;
    final provider = context.read<GameProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final title = game.title;
    try {
      await provider.addToCollection(game.id);
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.saveError)));
      return;
    }
    if (!mounted) return;
    await _loadGame(showLoading: false);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.scoreAddedToCollection(title))),
    );
  }

  /// Sends this game to the wishlist with its title, cover, player count and
  /// play time already filled in, so nothing has to be retyped.
  Widget _buildWishlistButton(BuildContext context, AppLocalizations l10n) {
    final wishlist = context.watch<WishlistProvider>();
    final game = _game!;
    final already = wishlist.findByTitle(game.title);

    return SizedBox(
      width: double.infinity,
      child: already == null
          ? AppButton(
              label: l10n.addToWishlist,
              icon: Icons.favorite_border,
              isSecondary: true,
              onPressed: () => _addToWishlist(context, game),
            )
          : AppButton(
              label: l10n.alreadyOnWishlist,
              icon: Icons.favorite,
              isSecondary: true,
              onPressed: () => context.go('/wishlist'),
            ),
    );
  }

  Future<void> _addToWishlist(BuildContext context, Game game) async {
    final item = WishlistItem(
      id: const Uuid().v4(),
      title: game.title,
      imagePath: game.imagePath,
      players: game.players,
      time: game.time,
      category: game.category,
      createdAt: DateTime.now(),
    );

    // P1-21: a failed save must tell the user, not vanish silently.
    try {
      await context.read<WishlistProvider>().addItem(item);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).saveError)),
      );
      return;
    }
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${game.title} ${AppLocalizations.of(context).addedToWishlist}',
        ),
      ),
    );
  }

  Widget _buildTitleSection(bool isDark) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final category = _game!.category.trim();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _game!.title,
                style: Theme.of(context).textTheme.displaySmall
                    ?.copyWith(color: scheme.onSurface),
              ),
              if (!_game!.isOwned) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bookmark_border,
                        size: 14,
                        color: scheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          l10n.scoreOutsideCollection,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.onSecondaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (category.isNotEmpty || _game!.isOwned) ...[
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.sage.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(9999),
            ),
            child: Text(
              l10n.categoryLabel(category).toUpperCase(),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                // On the sage-tinted pill above; secondary itself is
                // under 4.5:1 on that tint in light.
                color: scheme.onSecondaryContainer,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStatsRow(AppLocalizations l10n, bool isDark) {
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    // Wrap: "3-4 jogadores" + "60-120 min" overflowed a plain Row on
    // narrow phones in pt/es.
    return Wrap(
      spacing: 24,
      runSpacing: 8,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.group, color: AppColors.petrol, size: 20),
            const SizedBox(width: 8),
            Text(l10n.playerRangeLabel(_game!.players), style: style),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.timer,
              color: Theme.of(context).colorScheme.secondary,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(l10n.displayPlayTime(_game!.time), style: style),
          ],
        ),
        if (_game!.complexity != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.psychology_outlined,
                color: AppColors.mustard,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(_game!.complexity!.toStringAsFixed(1), style: style),
            ],
          ),
        if (_game!.category.isNotEmpty)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.category_outlined,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(l10n.categoryLabel(_game!.category), style: style),
            ],
          ),
      ],
    );
  }

  Widget _buildStatsCards(AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(
          child: StatCard(
            value: '${_game!.totalPlays}',
            label: l10n.totalPlays,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: StatCard(
            value: formatPercent(_game!.winRate),
            label: l10n.winRate,
          ),
        ),
      ],
    );
  }

  Widget _buildLastPlayedSection(AppLocalizations l10n, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.lastPlayed, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        ThemeContainer(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              DateBox(date: _game!.lastPlayed),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _game!.lastPlayed != null
                          ? l10n.weekdayName(_game!.lastPlayed!)
                          : l10n.neverPlayed,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _game!.lastPlayed != null
                          ? l10n.playedAgo(_game!.lastPlayed!)
                          : l10n.addPlaySession,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Legacy/bookkeeping play row (score matches already render with
  /// their participants and winner above). No win/loss wording here:
  /// the summary lives in the analysis card.
  Widget _buildPlayHistoryTile(
    BuildContext context,
    AppLocalizations l10n,
    int index,
  ) {
    final record = _history[index];
    final theme = Theme.of(context);
    final duration = record.durationMs;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          Icons.notes_rounded,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        title: Text(l10n.playRecorded),
        subtitle: Text(
          duration == null || duration <= 0
              ? l10n.formatDateTime(record.playedAt)
              : '${l10n.formatDateTime(record.playedAt)} · '
                    '${formatMatchDuration(Duration(milliseconds: duration))}',
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: l10n.delete,
          onPressed: () => _deletePlay(context, l10n, record),
        ),
      ),
    );
  }

  Future<void> _deletePlay(
    BuildContext context,
    AppLocalizations l10n,
    PlayRecord record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.confirmDelete),
        content: Text(l10n.playDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final gameProvider = context.read<GameProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await gameProvider.deletePlayRecord(_game!.id, record);
      if (!mounted) return;
      await _loadGame(showLoading: false);
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.playRemoved)));
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.deleteError)));
    }
  }

  Future<void> _deleteGame() async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      name: _game!.title,
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<GameProvider>().deleteGame(_game!.id);
      if (!mounted) return;
      context.popOrGo();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).deleteError)),
      );
    }
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color background;

  const _TabBarDelegate(this.tabBar, this.background);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: background, child: tabBar);
  }

  @override
  bool shouldRebuild(_TabBarDelegate oldDelegate) =>
      tabBar != oldDelegate.tabBar || background != oldDelegate.background;
}

class _ExpansionDialog extends StatefulWidget {
  final AppLocalizations l10n;

  const _ExpansionDialog({required this.l10n});

  @override
  State<_ExpansionDialog> createState() => _ExpansionDialogState();
}

class _ExpansionDialogState extends State<_ExpansionDialog> {
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();
  String? _error;
  bool _owned = false;

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = widget.l10n.expansionNameRequired);
      return;
    }
    Navigator.of(context)
        .pop((name: name, notes: _notesController.text.trim(), owned: _owned));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.l10n.addExpansion),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('expansion-name-field'),
            controller: _nameController,
            autofocus: true,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: widget.l10n.expansionName,
              errorText: _error,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('expansion-notes-field'),
            controller: _notesController,
            maxLines: 3,
            decoration: InputDecoration(labelText: widget.l10n.expansionNotes),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            key: const ValueKey('expansion-owned-field'),
            contentPadding: EdgeInsets.zero,
            value: _owned,
            onChanged: (value) => setState(() => _owned = value ?? false),
            title: Text(widget.l10n.expansionOwned),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('expansion-save-button'),
          onPressed: _submit,
          child: Text(widget.l10n.save),
        ),
      ],
    );
  }
}
