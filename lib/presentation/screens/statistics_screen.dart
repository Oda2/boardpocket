import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/price_format.dart';
import '../../data/models/game.dart';
import '../../data/models/score_session.dart';
import '../../data/repositories/score_repository.dart';
import '../../data/services/collection_stats.dart';
import '../providers/game_provider.dart';
import '../widgets/complexity_bar.dart';

/// Statistics that matter: collection summary, H-index, cost per
/// play, dusty games and head-to-head rivalries — all derived
/// from local data. Reached from Settings > Statistics.
class StatisticsScreen extends StatefulWidget {
  /// Test seams: production reads GameProvider + ScoreRepository.
  final List<Game>? gamesOverride;
  final List<ScoreSessionDetail>? matchesOverride;
  final DateTime? nowOverride;

  const StatisticsScreen({
    super.key,
    this.gamesOverride,
    this.matchesOverride,
    this.nowOverride,
  });

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  List<ScoreSessionDetail> _matches = const [];
  bool _loaded = false;
  int _staleDays = 180;

  @override
  void initState() {
    super.initState();
    if (widget.matchesOverride != null) {
      _matches = widget.matchesOverride!;
      _loaded = true;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final provider = context.read<GameProvider>();
      if (provider.allGames.isEmpty && !provider.isLoading) {
        await provider.loadGames();
      }
      final matches = await ScoreRepository().getFinishedHistory();
      if (!mounted) return;
      setState(() {
        _matches = matches;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final games =
        widget.gamesOverride ?? context.watch<GameProvider>().allGames;
    final stats = computeCollectionStats(
      games: games,
      finishedMatches: _matches,
      now: widget.nowOverride ?? DateTime.now(),
      staleDays: _staleDays,
    );
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeaderWithBack(title: l10n.statsTitle),
              Expanded(
                child: !_loaded
                    ? const Center(child: AppLoading())
                    : ListView(
                        key: const ValueKey('statistics-list'),
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 48),
                        children: [
                          _sectionTitle(l10n.statsSummary),
                          _summaryCard(l10n, stats),
                          const SizedBox(height: 28),
                          _sectionTitle(l10n.statsHIndex),
                          _hIndexCard(l10n, stats),
                          const SizedBox(height: 28),
                          _sectionTitle(l10n.statsCostPerPlay),
                          _costCard(l10n, stats),
                          const SizedBox(height: 28),
                          _sectionTitle(l10n.statsStale),
                          Text(
                            l10n.statsStaleDesc,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final days in [90, 180, 365])
                                ChoiceChip(
                                  key: ValueKey('stats-stale-$days'),
                                  label: Text('$days'),
                                  selected: _staleDays == days,
                                  onSelected: (_) =>
                                      setState(() => _staleDays = days),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _staleCard(l10n, stats),
                          const SizedBox(height: 28),
                          _sectionTitle(l10n.statsRivalries),
                          _rivalriesCard(l10n, stats),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
    );
  }

  Widget _card(List<Widget> children) {
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _metric(String value, String label) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _summaryCard(AppLocalizations l10n, CollectionStats stats) {
    return _card([
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _metric('${stats.shelfGames}', l10n.statsShelfGames)),
          Expanded(child: _metric('${stats.totalPlays}', l10n.statsTotalPlays)),
        ],
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _metric('${stats.playedGames}', l10n.statsPlayedGames),
          ),
          Expanded(
            child: _metric('${stats.neverPlayed}', l10n.statsNeverPlayed),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Row(
              children: [
                if (stats.averageComplexity != null) ...[
                  ComplexityBar(value: stats.averageComplexity!),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: _metric(
                    stats.averageComplexity?.toStringAsFixed(1) ?? '—',
                    l10n.statsAvgComplexity,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _metric(formatBrl(stats.investedCents), l10n.statsInvested),
          ),
        ],
      ),
    ]);
  }

  Widget _hIndexCard(AppLocalizations l10n, CollectionStats stats) {
    final theme = Theme.of(context);
    return _card([
      Row(
        children: [
          Text(
            '${stats.hIndex}',
            key: const ValueKey('stats-h-index-value'),
            style: theme.textTheme.displayMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              stats.hIndex == 0
                  ? l10n.statsHIndexEmpty
                  : l10n.statsHIndexDesc(stats.hIndex),
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    ]);
  }

  Widget _costCard(AppLocalizations l10n, CollectionStats stats) {
    if (stats.costPerPlay.isEmpty) {
      return _card([Text(l10n.statsCostPerPlayEmpty)]);
    }
    return _card([
      for (final entry in stats.costPerPlay.take(10))
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(entry.game.title),
          subtitle: Text(
            l10n.statsCostLine(
              formatBrl(entry.game.purchasePriceCents!),
              entry.game.totalPlays,
            ),
          ),
          trailing: Text(
            formatBrl(entry.costCents),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
    ]);
  }

  Widget _staleCard(AppLocalizations l10n, CollectionStats stats) {
    if (stats.staleGames.isEmpty) {
      return _card([Text(l10n.statsStaleEmpty)]);
    }
    return _card([
      for (final entry in stats.staleGames.take(15))
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.hourglass_empty_outlined, size: 20),
          title: Text(entry.game.title),
          subtitle: Text(
            entry.daysSincePlay == null
                ? l10n.statsStaleNever
                : '${l10n.statsStaleDays(entry.daysSincePlay!)} · '
                      '${l10n.statsLastPlayed(MaterialLocalizations.of(context).formatShortDate(entry.game.lastPlayed!))}',
          ),
        ),
    ]);
  }

  Widget _rivalriesCard(AppLocalizations l10n, CollectionStats stats) {
    if (stats.rivalries.isEmpty) {
      return _card([Text(l10n.statsRivalriesEmpty)]);
    }
    return _card([
      for (final rivalry in stats.rivalries.take(10))
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.sports_martial_arts_outlined, size: 20),
          title: Text(
            l10n.statsRivalryLine(
              rivalry.playerA,
              rivalry.winsA,
              rivalry.winsB,
              rivalry.playerB,
              rivalry.matches,
            ),
          ),
        ),
    ]);
  }
}
