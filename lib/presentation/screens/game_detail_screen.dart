import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../router/router.dart';

import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/display_format.dart';
import '../../data/models/models.dart';
import '../../data/repositories/mesa_repository.dart';
import '../../data/services/game_match_stats.dart';
import '../../data/services/services.dart';
import '../providers/game_provider.dart';
import '../providers/wishlist_provider.dart';
import '../providers/score_provider.dart';
import '../../core/utils/price_format.dart';
import '../widgets/complexity_bar.dart';
import '../widgets/game_actions_sheet.dart';
import '../widgets/game_loan_section.dart';
import '../widgets/loan_ribbon.dart';
import 'game_guide_sheet.dart';
import 'score_history_screen.dart';
import 'score_screen.dart';

import 'package:uuid/uuid.dart';

class GameDetailScreen extends StatefulWidget {
  final String gameId;

  /// Injectable tutorial search service (tests use a mocked HTTP client).
  final TutorialVideoService? tutorialVideoService;

  /// Injectable AI hand-off service (tests inject a fake gateway).
  final AiHandoffService? aiHandoffService;

  /// Injectable loans/exits repository (tests use an in-memory DB).
  final MesaRepository? mesaRepository;

  const GameDetailScreen({
    super.key,
    required this.gameId,
    this.tutorialVideoService,
    this.aiHandoffService,
    this.mesaRepository,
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
  final _loanSectionKey = GlobalKey<GameLoanSectionState>();
  List<PlayRecord> _history = const [];
  List<GameExpansion> _expansions = const [];
  bool _isLoading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tutorialService = widget.tutorialVideoService ?? TutorialVideoService();
    _aiService = widget.aiHandoffService ?? AiHandoffService();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadGame();
    });
  }

  bool get _hasExpansions => _expansions.isNotEmpty;

  void _syncExpansionTab() {
    final target = _hasExpansions ? 3 : 2;
    if (_tabController.length == target) return;
    final index = _tabController.index.clamp(0, target - 1);
    final old = _tabController;
    _tabController = TabController(
      length: target,
      initialIndex: index,
      vsync: this,
    );
    // The current frame may still rebuild TabBar/TabBarView with the
    // new controller; dispose the old one after the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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
                    if (_hasExpansions) Tab(text: l10n.tabExpansions),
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
              if (_hasExpansions)
                _tabScroll(_buildExpansionsTab(context, l10n)),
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
      GameLoanSection(
        key: _loanSectionKey,
        game: _game!,
        repository: widget.mesaRepository,
        showActions: false,
        onChanged: () => _loadGame(showLoading: false),
      ),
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
          OutlinedButton.icon(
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
          key: const ValueKey('game-guide-button'),
          icon: Icons.help_outline_rounded,
          tooltip: l10n.gameGuideTooltip,
          onPressed: _openGameGuide,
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
        _buildCircleButton(
          key: const ValueKey('game-detail-actions'),
          icon: Icons.more_vert,
          tooltip: l10n.detailActions,
          onPressed: () => _openDetailActions(l10n),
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
            if (_isLoaned()) LoanRibbon(label: l10n.loanRibbon, scale: 1.7),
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

  bool _isLoaned() {
    try {
      // Watch during build so the ribbon appears as soon as the
      // provider finishes reloading loans after saving one.
      return Provider.of<GameProvider>(context).isLoaned(_game!.id);
    } catch (_) {
      // Called outside build (action sheet) or without the provider.
      try {
        return context.read<GameProvider>().isLoaned(_game!.id);
      } catch (_) {
        return false;
      }
    }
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

  Future<void> _openGameGuide() async {
    final game = _game;
    if (game == null) return;
    await showGameGuideSheet(
      context,
      game: game,
      tutorialService: _tutorialService,
      aiService: _aiService,
      onGameUpdated: (updated) {
        if (mounted) setState(() => _game = updated);
      },
    );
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

  /// Overflow (three dots, next to delete) opening a sheet with
  /// the detail options that used to fill the overview tab
  /// (print 2 Jan 2027): add expansion, wishlist, lend / return,
  /// register exit / back to collection — contextual by state.
  Future<void> _openDetailActions(AppLocalizations l10n) async {
    final game = _game!;
    final loanState = _loanSectionKey.currentState;
    // Synchronous state: the loan section loads async, so reading
    // it here could show lend for an already-loaned game.
    final hasActiveLoan = context.read<GameProvider>().isLoaned(game.id);
    final hasActiveExit = game.isFormer;
    final onWishlist =
        context.read<WishlistProvider>().findByTitle(game.title) != null;
    final action = await showGameActionsSheet(
      context,
      title: l10n.detailActions,
      options: [
        GameActionOption(
          value: 'expansion',
          key: const ValueKey('game-add-expansion'),
          icon: Icons.extension_outlined,
          label: l10n.addExpansion,
        ),
        GameActionOption(
          value: 'wishlist',
          key: const ValueKey('game-wishlist-action'),
          icon: onWishlist ? Icons.favorite : Icons.favorite_border,
          label: onWishlist ? l10n.alreadyOnWishlist : l10n.addToWishlist,
        ),
        if (hasActiveExit)
          GameActionOption(
            value: 'back',
            key: const ValueKey('former-back'),
            icon: Icons.undo_rounded,
            label: l10n.formerBack,
          )
        else if (game.isOwned && hasActiveLoan)
          GameActionOption(
            value: 'return',
            key: const ValueKey('loan-return'),
            icon: Icons.inbox_outlined,
            label: l10n.loanReturn,
          )
        else if (game.isOwned) ...[
          GameActionOption(
            value: 'lend',
            key: const ValueKey('loan-lend'),
            icon: Icons.outbox_outlined,
            label: l10n.loanLend,
          ),
          GameActionOption(
            value: 'exit',
            key: const ValueKey('former-register'),
            icon: Icons.history_outlined,
            label: l10n.formerRegisterExit,
          ),
        ],
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'expansion':
        await _addExpansion(context, l10n);
      case 'wishlist':
        if (onWishlist) {
          context.go('/wishlist');
        } else {
          await _addToWishlist(context, game);
        }
      case 'lend':
        await loanState?.lend();
      case 'exit':
        await loanState?.registerExit();
      case 'return':
        await loanState?.returnActiveLoan();
      case 'back':
        await loanState?.backToCollection();
    }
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
    // Title takes the full width and the category chip sits below it:
    // a long category ("Jogo de Cartas, Jogo de Entrada, Jogo
    // Festivo") beside the title squeezed it into one letter per
    // line (Dobro/Azul prints, 1 Jan 2027).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _game!.title,
          style: Theme.of(context).textTheme.displaySmall
              ?.copyWith(color: scheme.onSurface),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (category.isNotEmpty || _game!.isOwned)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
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
            if (!_game!.isOwned)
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
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSecondaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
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
              ComplexityBar(value: _game!.complexity!),
              const SizedBox(width: 8),
              Text(_game!.complexity!.toStringAsFixed(1), style: style),
            ],
          ),
        if (_game!.acquiredAt != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.calendar_month_outlined,
                color: Theme.of(context).colorScheme.secondary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                l10n.detailAcquired(
                  MaterialLocalizations.of(context)
                      .formatShortDate(_game!.acquiredAt!),
                ),
                style: style,
              ),
            ],
          ),
        if (_game!.purchasePriceCents != null && _game!.totalPlays > 0)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.payments_outlined,
                color: Theme.of(context).colorScheme.secondary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                l10n.detailCostPerPlay(
                  formatBrl(
                    (_game!.purchasePriceCents! / _game!.totalPlays).round(),
                  ),
                ),
                style: style,
              ),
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
      content: SingleChildScrollView(
        child: Column(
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
              decoration: InputDecoration(
                labelText: widget.l10n.expansionNotes,
              ),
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
