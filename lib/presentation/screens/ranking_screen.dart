import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/game.dart';
import '../../data/repositories/game_repository.dart';
import '../../data/repositories/interfaces/game_repository_interface.dart';
import '../widgets/bottom_tab_bar.dart';

class RankingScreen extends StatefulWidget {
  /// Injectable for tests; defaults to the real repository in production.
  /// Typed on the interface so any repository implementation can be injected.
  final IGameRepository? repository;

  const RankingScreen({super.key, this.repository});

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  List<Game> _games = [];
  bool _isLoading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _loadGames();
  }

  Future<void> _loadGames() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final repository = widget.repository ?? GameRepository();
      final games = await repository.getAll();
      games.sort((a, b) => b.totalPlays.compareTo(a.totalPlays));
      if (!mounted) return;
      setState(() {
        _games = games;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(l10n, isDark),
            Expanded(
              child: _isLoading
                  ? const Center(child: AppLoading())
                  : _loadFailed
                  ? EmptyState(
                      icon: Icons.error_outline,
                      title: l10n.loadError,
                      action: ElevatedButton(
                        onPressed: _loadGames,
                        child: Text(l10n.tryAgain),
                      ),
                    )
                  : _games.isEmpty
                  ? EmptyState(
                      icon: Icons.emoji_events_outlined,
                      title: l10n.noGamesYet,
                      subtitle: l10n.addGamesToSeeRanking,
                    )
                  : _buildContent(l10n, isDark),
            ),
            const BottomTabBar(activeRoute: '/ranking'),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n, bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            l10n.ranking,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          IconActionButton(
            icon: Icons.refresh,
            isDark: isDark,
            onTap: _loadGames,
          ),
        ],
      ),
    );
  }

  Widget _buildContent(AppLocalizations l10n, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStatisticsSummary(l10n, isDark),
          const SizedBox(height: 32),
          Text(
            l10n.statistics,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 24),
          _buildWinLossChart(isDark, l10n),
          const SizedBox(height: 32),
          _buildMostPlayedChart(l10n, isDark),
          const SizedBox(height: 32),
          Text(
            l10n.gamesRanking,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 16),
          _buildGamesList(isDark),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildStatisticsSummary(AppLocalizations l10n, bool isDark) {
    final totalPlays = _games.fold<int>(0, (sum, g) => sum + g.totalPlays);
    final totalWins = _games.fold<int>(0, (sum, g) => sum + g.wins);
    final totalLosses = _games.fold<int>(0, (sum, g) => sum + g.losses);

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
            color: Colors.green,
          ),
          _buildStatItem(
            icon: Icons.thumb_down,
            value: totalLosses.toString(),
            label: l10n.losses,
            color: Colors.red,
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
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWinLossChart(bool isDark, AppLocalizations l10n) {
    final totalWins = _games.fold<int>(0, (sum, g) => sum + g.wins);
    final totalLosses = _games.fold<int>(0, (sum, g) => sum + g.losses);
    final totalGames = totalWins + totalLosses;

    if (totalGames == 0) {
      return ThemeContainer(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Text(
            l10n.noGamesPlayedYet,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: Colors.grey),
          ),
        ),
      );
    }

    final winPercentage = totalGames > 0 ? (totalWins / totalGames) * 100 : 0;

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
                sections: [
                  PieChartSectionData(
                    value: totalWins.toDouble(),
                    title: '${winPercentage.toStringAsFixed(0)}%',
                    color: Colors.green,
                    radius: 50,
                    titleStyle: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: Colors.white),
                  ),
                  PieChartSectionData(
                    value: totalLosses.toDouble(),
                    title: '${(100 - winPercentage).toStringAsFixed(0)}%',
                    color: Colors.red,
                    radius: 50,
                    titleStyle: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendItem('Wins', Colors.green),
              const SizedBox(width: 24),
              _buildLegendItem('Losses', Colors.red),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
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

  Widget _buildMostPlayedChart(AppLocalizations l10n, bool isDark) {
    final topGames = _games.take(5).toList();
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
          ...topGames.map((game) => _buildGameBar(game)),
        ],
      ),
    );
  }

  Widget _buildGameBar(Game game) {
    final maxPlays = _games.first.totalPlays.toDouble();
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

  Widget _buildGamesList(bool isDark) {
    return Column(
      children: _games.asMap().entries.map((entry) {
        final index = entry.key;
        final game = entry.value;
        return ListItem(
          title: game.title,
          subtitle:
              '${game.totalPlays} plays • ${game.winRate.toStringAsFixed(0)}% win rate',
          localImagePath: game.imagePath,
          tag: index < 3 ? _getRankLabel(index) : null,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          imageSize: 48,
          trailingWidget: Icon(
            Icons.emoji_events,
            color: index < 3 ? Colors.amber : Colors.grey,
            size: 20,
          ),
        );
      }).toList(),
    );
  }

  String _getRankLabel(int index) {
    if (index == 0) return '1st';
    if (index == 1) return '2nd';
    if (index == 2) return '3rd';
    return '';
  }
}
