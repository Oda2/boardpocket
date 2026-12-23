import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/display_format.dart';
import '../../data/models/game.dart';
import '../../data/repositories/interfaces/game_repository_interface.dart';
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
    if (provider.games.isEmpty && !provider.isLoading) {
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
      final games = await widget.repository!.getAll();
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _injectedGames = games;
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

  static List<Game> _sorted(List<Game> games) {
    return [...games]..sort((a, b) {
      final byPlays = b.totalPlays.compareTo(a.totalPlays);
      return byPlays != 0
          ? byPlays
          : a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = widget.repository == null
        ? context.watch<GameProvider>()
        : null;
    final games = _sorted(provider?.games ?? _injectedGames);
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
                    : _buildContent(l10n, isDark, games),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(AppLocalizations l10n, bool isDark, List<Game> games) {
    // P1-24: CustomScrollView + SliverList.builder so a large
    // collection only builds the ranking rows on screen, instead of
    // every ListItem up front inside a SingleChildScrollView.
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildStatisticsSummary(l10n, isDark, games),
                const SizedBox(height: 32),
                Text(
                  l10n.statistics,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 24),
                _buildWinLossChart(isDark, l10n, games),
                const SizedBox(height: 32),
                _buildMostPlayedChart(l10n, isDark, games),
                const SizedBox(height: 32),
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
            itemCount: games.length,
            itemBuilder: (context, index) =>
                _buildGameRow(l10n, games[index], index),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _buildStatisticsSummary(
    AppLocalizations l10n,
    bool isDark,
    List<Game> games,
  ) {
    final totalPlays = games.fold<int>(0, (sum, g) => sum + g.totalPlays);
    final totalWins = games.fold<int>(0, (sum, g) => sum + g.wins);
    final totalLosses = games.fold<int>(0, (sum, g) => sum + g.losses);

    return ThemeContainer(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            icon: Icons.sports_esports,
            value: totalPlays.toString(),
            label: l10n.totalPlays,
            color: AppColors.primary,
          ),
          _buildStatItem(
            icon: Icons.emoji_events,
            value: totalWins.toString(),
            label: l10n.wins,
            color: Theme.of(context).colorScheme.secondary,
          ),
          _buildStatItem(
            icon: Icons.thumb_down,
            value: totalLosses.toString(),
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

  Widget _buildWinLossChart(
    bool isDark,
    AppLocalizations l10n,
    List<Game> games,
  ) {
    final totalWins = games.fold<int>(0, (sum, g) => sum + g.wins);
    final totalLosses = games.fold<int>(0, (sum, g) => sum + g.losses);
    final totalGames = totalWins + totalLosses;

    if (totalGames == 0) {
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

    // totalGames > 0 here (zero case returned above).
    final winPercentage = (totalWins / totalGames) * 100;
    final titleStyle = Theme.of(context).textTheme.titleSmall
        ?.copyWith(color: Colors.white);
    // P1-24: a zero side (e.g. wins but no losses yet) must not become
    // a zero-value pie section — fl_chart still tries to paint its
    // "0%" title over the other section.
    final sections = <PieChartSectionData>[
      if (totalWins > 0)
        PieChartSectionData(
          value: totalWins.toDouble(),
          title: formatPercent(winPercentage),
          color: AppColors.sageDark,
          radius: 50,
          titleStyle: titleStyle,
        ),
      if (totalLosses > 0)
        PieChartSectionData(
          value: totalLosses.toDouble(),
          title: formatPercent(100 - winPercentage),
          color: AppColors.wine,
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

  Widget _buildMostPlayedChart(
    AppLocalizations l10n,
    bool isDark,
    List<Game> games,
  ) {
    final topGames = games.take(5).toList();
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
          ...topGames.map(
            (game) => _buildGameBar(game, games.first.totalPlays),
          ),
        ],
      ),
    );
  }

  Widget _buildGameBar(Game game, int maxPlaysCount) {
    final maxPlays = maxPlaysCount.toDouble();
    final percentage = maxPlays > 0 ? game.totalPlays / maxPlays : 0.0;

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
                  game.title,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${game.totalPlays}',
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

  Widget _buildGameRow(AppLocalizations l10n, Game game, int index) {
    return ListItem(
      title: game.title,
      subtitle: l10n.rankingGameSubtitle(game.totalPlays, game.winRate.round()),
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
