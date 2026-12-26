import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/display_format.dart';
import '../../data/models/game.dart';
import '../../data/models/play_record.dart';
import '../../data/repositories/interfaces/game_repository_interface.dart';
import '../../data/services/ranking_analytics.dart';
import '../../router/router.dart';
import '../providers/game_provider.dart';
import '../widgets/bottom_tab_bar.dart';

class RankingScreen extends StatefulWidget {
  /// Test seam only. In production (null) the screen reads the shared
  /// [GameProvider] instead of constructing a repository of its own
  /// (P1-24), so it always reflects the same collection state as the
  /// rest of the app.
  final IGameRepository? repository;

  const RankingScreen({super.key, this.repository});

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  // State for the injected-repository (test) path only; the production
  // path derives everything from GameProvider in build().
  List<Game> _injectedGames = [];
  List<PlayRecord> _injectedRecords = [];
  bool _injectedLoading = true;
  bool _injectedFailed = false;
  int _loadGeneration = 0;

  /// True once this screen has asked the provider to load, so an empty
  /// collection is shown as empty instead of loading forever.
  bool _providerLoadRequested = false;

  @override
  void initState() {
    super.initState();
    if (widget.repository != null) {
      _loadInjected();
    } else {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _ensureProviderLoaded(),
      );
    }
  }

  void _ensureProviderLoaded() {
    if (!mounted) return;
    final provider = context.read<GameProvider>();
    if (provider.allGames.isEmpty && !provider.isLoading) {
      _providerLoadRequested = true;
      provider.loadGames();
    } else {
      // Already populated (or already loading): nothing to request,
      // and an empty result must not be masked as loading.
      setState(() => _providerLoadRequested = true);
    }
  }

  Future<void> _refresh() async {
    if (widget.repository != null) {
      await _loadInjected();
      return;
    }
    _providerLoadRequested = true;
    await context.read<GameProvider>().loadGames();
  }

  Future<void> _loadInjected() async {
    final generation = ++_loadGeneration;
    if (mounted) {
      setState(() {
        _injectedLoading = true;
        _injectedFailed = false;
      });
    }
    try {
      final repo = widget.repository!;
      final games = await repo.getAll();
      final records = await _loadInjectedPlayRecords(repo, games);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _injectedGames = games;
        _injectedRecords = records;
        _injectedLoading = false;
      });
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _injectedLoading = false;
        _injectedFailed = true;
      });
    }
  }

  /// Loads dated history for the injected-repository path when the
  /// test repository supports it; plain repositories fall back to the
  /// aggregate counters on [Game].
  static Future<List<PlayRecord>> _loadInjectedPlayRecords(
    IGameRepository repo,
    List<Game> games,
  ) async {
    if (repo is BatchPlayHistoryRepository) {
      final gameIds = {for (final game in games) game.id};
      final all = await (repo as BatchPlayHistoryRepository)
          .getAllPlayHistory();
      return all.where((record) => gameIds.contains(record.gameId)).toList();
    }
    if (repo is PlayHistoryRepository) {
      final historyRepo = repo as PlayHistoryRepository;
      final played = games
          .where((game) => game.lastPlayed != null || game.totalPlays > 0)
          .toList();
      final histories = await Future.wait(
        played.map((game) => historyRepo.getPlayHistory(game.id)),
      );
      return [for (final history in histories) ...history];
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = widget.repository == null
        ? context.watch<GameProvider>()
        : null;
    final games = provider?.allGames ?? _injectedGames;
    final records = provider?.playRecords ?? _injectedRecords;
    final isLoading = provider != null
        ? games.isEmpty &&
              (provider.isLoading ||
                  (!_providerLoadRequested && provider.error == null))
        : _injectedLoading;
    final loadFailed = provider != null
        ? provider.error != null && games.isEmpty
        : _injectedFailed;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      // P1-24: the tab bar belongs in bottomNavigationBar (like the
      // other tab screens), not as the last child of the body Column.
      bottomNavigationBar: const BottomTabBar(activeRoute: '/ranking'),
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeader(
                subtitle: 'BoardPocket',
                title: l10n.ranking,
                // Reached from Ajustes now, so it needs a way back.
                leading: IconActionButton(
                  icon: Icons.arrow_back_ios_new,
                  isDark: isDark,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onTap: () => context.popOrGo(),
                ),
                actions: [
                  IconActionButton(
                    icon: Icons.refresh,
                    isDark: isDark,
                    tooltip: l10n.refresh,
                    onTap: _refresh,
                  ),
                ],
              ),
              Expanded(
                child: isLoading
                    ? const Center(child: AppLoading())
                    : loadFailed
                    ? EmptyState(
                        icon: Icons.error_outline,
                        title: l10n.loadError,
                        action: ElevatedButton(
                          onPressed: _refresh,
                          child: Text(l10n.tryAgain),
                        ),
                      )
                    : games.isEmpty
                    ? EmptyState(
                        icon: Icons.emoji_events_outlined,
                        title: l10n.noGamesYet,
                        subtitle: l10n.addGamesToSeeRanking,
                      )
                    : _buildContent(
                        l10n,
                        isDark,
                        RankingAnalytics.compute(
                          games: games,
                          records: records,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    AppLocalizations l10n,
    bool isDark,
    RankingAnalytics analytics,
  ) {
    // P1-24: CustomScrollView + SliverList.builder so a large
    // collection only builds the ranking rows on screen, instead of
    // every ListItem up front inside a SingleChildScrollView.
    final hasHighlights =
        analytics.topGame != null ||
        analytics.bestWinRateGame != null ||
        analytics.topCategory != null ||
        (analytics.currentStreak ?? 0) > 0;
    final hasCategories = analytics.categories.any(
      (category) => category.plays > 0,
    );
    return CustomScrollView(
      // The analysis cards sit above the lazy list; keep a generous
      // cache so the first ranking rows are ready before scrolling.
      scrollCacheExtent: const ScrollCacheExtent.pixels(2500),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildStatisticsSummary(l10n, analytics),
                const SizedBox(height: 24),
                _buildPerformanceCard(l10n, analytics),
                const SizedBox(height: 32),
                Text(
                  l10n.statistics,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 24),
                _buildWinLossChart(isDark, l10n, analytics),
                const SizedBox(height: 32),
                if (hasHighlights) ...[
                  _buildHighlights(l10n, analytics),
                  const SizedBox(height: 32),
                ],
                _buildMostPlayedChart(l10n, analytics),
                const SizedBox(height: 32),
                if (hasCategories) ...[
                  _buildCategoryBreakdown(l10n, analytics),
                  const SizedBox(height: 32),
                ],
                if (analytics.records.isNotEmpty) ...[
                  _buildActivityChart(l10n, analytics),
                  const SizedBox(height: 32),
                ],
                Text(
                  l10n.gamesRanking,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          sliver: SliverList.builder(
            itemCount: analytics.gameStats.length,
            itemBuilder: (context, index) =>
                _buildGameRow(l10n, analytics.gameStats[index], index),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _buildStatisticsSummary(
    AppLocalizations l10n,
    RankingAnalytics analytics,
  ) {
    return ThemeContainer(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            icon: Icons.sports_esports,
            value: analytics.totalPlays.toString(),
            label: l10n.totalPlays,
            color: AppColors.primary,
          ),
          _buildStatItem(
            icon: Icons.emoji_events,
            value: analytics.totalWins.toString(),
            label: l10n.wins,
            color: Theme.of(context).colorScheme.secondary,
          ),
          _buildStatItem(
            icon: Icons.thumb_down,
            value: analytics.totalLosses.toString(),
            label: l10n.losses,
            color: Theme.of(context).colorScheme.error,
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    // Expanded + FittedBox: three of these share one Row, and the labels
    // overflowed on narrow phones.
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceCard(
    AppLocalizations l10n,
    RankingAnalytics analytics,
  ) {
    final metrics = <_RankingMetric>[
      _RankingMetric(
        icon: Icons.percent,
        label: l10n.winRate,
        value: formatPercent(analytics.winRate),
        color: AppColors.sageDark,
      ),
      _RankingMetric(
        icon: Icons.grid_view_rounded,
        label: l10n.gamesPlayed,
        value: '${analytics.gamesPlayed}/${analytics.gamesTotal}',
        color: AppColors.primary,
      ),
      _RankingMetric(
        icon: Icons.repeat,
        label: l10n.averagePlaysPerGame,
        value: l10n.formatDecimal(analytics.averagePlaysPerPlayedGame),
        color: AppColors.petrol,
      ),
      if (analytics.neutralPlays > 0)
        _RankingMetric(
          icon: Icons.remove_circle_outline,
          label: l10n.neutralPlays,
          value: '${analytics.neutralPlays}',
          color: AppColors.mustard,
        ),
      if (analytics.bestWinStreak > 0)
        _RankingMetric(
          icon: Icons.local_fire_department_outlined,
          label: l10n.bestWinStreak,
          value: '${analytics.bestWinStreak}',
          color: AppColors.wine,
        ),
      if (analytics.timedPlays > 0)
        _RankingMetric(
          icon: Icons.timer_outlined,
          label: l10n.playTimeTotal,
          value: formatClockDuration(
            Duration(milliseconds: analytics.totalPlayTimeMs),
          ),
          color: AppColors.primary,
        ),
      if (analytics.timedPlays > 0)
        _RankingMetric(
          icon: Icons.hourglass_bottom_rounded,
          label: l10n.averageSessionTime,
          value: formatClockDuration(
            Duration(milliseconds: (analytics.averagePlayTimeMs ?? 0).round()),
          ),
          color: AppColors.petrol,
        ),
      if (analytics.outsideCollectionGames > 0)
        _RankingMetric(
          icon: Icons.inventory_2_outlined,
          label: l10n.scoreOutsideCollection,
          value: '${analytics.outsideCollectionGames}',
          color: AppColors.mustard,
        ),
    ];

    return ThemeContainer(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.performanceOverview,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 560 ? 3 : 2;
              const spacing = 12.0;
              final itemWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final metric in metrics)
                    SizedBox(width: itemWidth, child: _buildMetricTile(metric)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile(_RankingMetric metric) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: metric.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: metric.color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(metric.icon, size: 16, color: metric.color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    metric.value,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            metric.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWinLossChart(
    bool isDark,
    AppLocalizations l10n,
    RankingAnalytics analytics,
  ) {
    final totalWins = analytics.totalWins;
    final totalLosses = analytics.totalLosses;
    final totalNeutral = analytics.neutralPlays;
    final totalOutcomes = totalWins + totalLosses + totalNeutral;

    if (totalOutcomes == 0) {
      return ThemeContainer(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Text(
            l10n.noGamesPlayedYet,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    // P1-24: a zero side (e.g. wins but no losses yet) must not become
    // a zero-value pie section — fl_chart still tries to paint its
    // "0%" title over the other section.
    final titleStyle = Theme.of(context).textTheme.titleSmall
        ?.copyWith(color: Colors.white);
    final sections = <PieChartSectionData>[
      if (totalWins > 0)
        PieChartSectionData(
          value: totalWins.toDouble(),
          title: formatPercent((totalWins / totalOutcomes) * 100),
          color: AppColors.sageDark,
          radius: 50,
          titleStyle: titleStyle,
        ),
      if (totalLosses > 0)
        PieChartSectionData(
          value: totalLosses.toDouble(),
          title: formatPercent((totalLosses / totalOutcomes) * 100),
          color: AppColors.wine,
          radius: 50,
          titleStyle: titleStyle,
        ),
      if (totalNeutral > 0)
        PieChartSectionData(
          value: totalNeutral.toDouble(),
          title: formatPercent((totalNeutral / totalOutcomes) * 100),
          color: AppColors.mustard,
          radius: 50,
          titleStyle: titleStyle,
        ),
    ];

    return ThemeContainer(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.winsVsLosses,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 180,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 35,
                sections: sections,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 24,
            runSpacing: 8,
            children: [
              _buildLegendItem(l10n.wins, AppColors.sageDark),
              _buildLegendItem(l10n.losses, AppColors.wine),
              if (totalNeutral > 0)
                _buildLegendItem(l10n.neutralPlays, AppColors.mustard),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  Widget _buildHighlights(AppLocalizations l10n, RankingAnalytics analytics) {
    final rows = <Widget>[];
    final topGame = analytics.topGame;
    if (topGame != null) {
      rows.add(
        _buildInsightRow(
          icon: Icons.sports_esports,
          label: l10n.mostPlayedGame,
          value: topGame.game.title,
          detail: l10n.playsCount(topGame.plays),
          color: AppColors.primary,
        ),
      );
    }
    final best = analytics.bestWinRateGame;
    if (best != null) {
      rows.add(
        _buildInsightRow(
          icon: Icons.emoji_events_outlined,
          label: l10n.bestWinRateGame,
          value: best.game.title,
          detail: l10n.rankingGameSubtitle(best.plays, best.winRate.round()),
          color: AppColors.sageDark,
        ),
      );
    }
    final topCategory = analytics.topCategory;
    if (topCategory != null) {
      rows.add(
        _buildInsightRow(
          icon: Icons.category_outlined,
          label: l10n.topCategory,
          value: l10n.categoryLabel(topCategory.label),
          detail: l10n.playsCount(topCategory.plays),
          color: AppColors.petrol,
        ),
      );
    }
    final streak = analytics.currentStreak;
    if (streak != null && streak > 0) {
      final won = analytics.currentStreakWon ?? false;
      rows.add(
        _buildInsightRow(
          icon: won ? Icons.trending_up_rounded : Icons.trending_down_rounded,
          label: l10n.currentStreak,
          value: won ? l10n.winsCount(streak) : l10n.lossesCount(streak),
          color: won ? AppColors.sageDark : AppColors.wine,
        ),
      );
    }

    return ThemeContainer(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.highlights,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            rows[i],
          ],
        ],
      ),
    );
  }

  Widget _buildInsightRow({
    required IconData icon,
    required String label,
    required String value,
    String? detail,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              if (detail != null) ...[
                const SizedBox(height: 2),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMostPlayedChart(
    AppLocalizations l10n,
    RankingAnalytics analytics,
  ) {
    final topGames = analytics.gameStats.take(5).toList();
    if (topGames.isEmpty) return const SizedBox();

    return ThemeContainer(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.mostPlayedGames,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 16),
          ...topGames.map((stat) => _buildGameBar(stat, topGames.first.plays)),
        ],
      ),
    );
  }

  Widget _buildGameBar(RankingGameStat stat, int maxPlaysCount) {
    final maxPlays = maxPlaysCount.toDouble();
    final percentage = maxPlays > 0 ? stat.plays / maxPlays : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  stat.game.title,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${stat.plays}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: percentage,
            backgroundColor: AppColors.primary.withValues(alpha: 0.1),
            valueColor: const AlwaysStoppedAnimation(AppColors.primary),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdown(
    AppLocalizations l10n,
    RankingAnalytics analytics,
  ) {
    final categories = analytics.categories
        .where((category) => category.plays > 0)
        .take(5)
        .toList();
    final maxPlays = categories.first.plays;

    return ThemeContainer(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.categoryBreakdown,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 16),
          for (final category in categories)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.categoryLabel(category.label),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l10n.playsCount(category.plays),
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: maxPlays > 0 ? category.plays / maxPlays : 0.0,
                          backgroundColor: AppColors.petrol.withValues(
                            alpha: 0.12,
                          ),
                          valueColor: const AlwaysStoppedAnimation(
                            AppColors.petrol,
                          ),
                        ),
                      ),
                      if (category.decidedPlays > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          formatPercent(category.winRate),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActivityChart(
    AppLocalizations l10n,
    RankingAnalytics analytics,
  ) {
    const dayCount = 14;
    final days = analytics.activityByDay(days: dayCount);
    final total = days.fold<int>(0, (sum, day) => sum + day.plays);
    final maxPlays = days.fold<int>(0, (max, day) => math.max(max, day.plays));
    final maxY = math.max(1, maxPlays).toDouble();
    final yInterval = maxY <= 5 ? 1.0 : (maxY / 4).ceilToDouble();
    final scheme = Theme.of(context).colorScheme;

    return ThemeContainer(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.activity,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.activitySummary(total, dayCount),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 160,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                minY: 0,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: yInterval,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: scheme.outline.withValues(alpha: 0.25),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: yInterval,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        if (value <= 0 || value != value.roundToDouble()) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            '${value.toInt()}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 22,
                      getTitlesWidget: (value, meta) {
                        final index = value.round();
                        if ((value - index).abs() > 0.001 ||
                            index < 0 ||
                            index >= days.length) {
                          return const SizedBox.shrink();
                        }
                        final show =
                            index == 0 ||
                            index == days.length - 1 ||
                            (index % 4 == 0 && days.length - 1 - index >= 2);
                        if (!show) return const SizedBox.shrink();
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            '${days[index].day.day}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(enabled: false),
                barGroups: [
                  for (var i = 0; i < days.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: days[i].plays.toDouble(),
                          width: 6,
                          color: days[i].neutral > 0 && days[i].decided == 0
                              ? AppColors.mustard
                              : scheme.primary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ],
                    ),
                ],
              ),
              duration: const Duration(milliseconds: 250),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameRow(AppLocalizations l10n, RankingGameStat stat, int index) {
    final game = stat.game;
    final subtitleParts = <String>[
      l10n.rankingGameSubtitle(stat.plays, stat.winRate.round()),
      if (!game.isOwned) l10n.scoreOutsideCollection,
      if (game.lastPlayed != null)
        l10n.lastPlayedOn(l10n.formatDate(game.lastPlayed!)),
    ];
    return ListItem(
      key: ValueKey('ranking-game-${game.id}'),
      title: game.title,
      subtitle: subtitleParts.join(' \u2022 '),
      localImagePath: game.imagePath,
      tag: index < 3 ? l10n.rankLabel(index) : null,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      imageSize: 48,
      trailingWidget: Icon(
        Icons.emoji_events,
        color: index < 3
            ? Theme.of(context).colorScheme.tertiary
            : Theme.of(context).colorScheme.secondary,
        size: 20,
      ),
    );
  }
}

class _RankingMetric {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _RankingMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });
}
