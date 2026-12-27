import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/person_avatar.dart';
import '../../core/components/ranking_crown.dart';
import '../../core/components/theme_container.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/score_session.dart';
import '../../data/services/score_analytics.dart';
import '../../data/services/score_engine.dart';
import '../../data/services/score_rules.dart';
import '../providers/player_provider.dart';

/// Round-by-round score analysis: cumulative score curves, a per-round
/// breakdown and a statistics view derived from the same round data.
class ScoreAnalysisView extends StatefulWidget {
  final ScoreSessionDetail detail;

  const ScoreAnalysisView({super.key, required this.detail});

  @override
  State<ScoreAnalysisView> createState() => _ScoreAnalysisViewState();
}

enum _AnalysisSection { evolution, stats }

class _ScoreAnalysisViewState extends State<ScoreAnalysisView> {
  _AnalysisSection _section = _AnalysisSection.evolution;

  ScoreSessionDetail get detail => widget.detail;

  /// Same registry lookup as the board: session players only carry a
  /// name snapshot, the photo/emoji lives on the registered person.
  Widget _avatar(BuildContext context, ScoreSessionPlayer player) {
    String? avatar;
    try {
      final provider = Provider.of<PlayerProvider>(context, listen: true);
      for (final person in provider.players) {
        if (person.id == player.playerId) {
          avatar = person.avatar;
          break;
        }
      }
    } on ProviderNotFoundException {
      avatar = null;
    }
    return PersonAvatar(name: player.playerName, avatar: avatar, radius: 12);
  }

  List<Color> _palette(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return [
      scheme.primary,
      scheme.secondary,
      scheme.tertiary,
      scheme.error,
      const Color(0xFF2F5D62),
      const Color(0xFF7B3B4F),
      const Color(0xFF6A4C93),
      const Color(0xFF2D7D9A),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rounds = detail.rounds;
    if (rounds.isEmpty) {
      return ThemeContainer(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Text(
            l10n.scoreAnalysisEmpty,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final series = ScoreEngine.cumulativeSeries(detail);
    final colors = _palette(context);
    // Colors follow seat order so lines keep their identity even as the
    // standings reorder during the match.
    final colorById = {
      for (var i = 0; i < detail.players.length; i++)
        detail.players[i].playerId: colors[i % colors.length],
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionSwitch(l10n),
        const SizedBox(height: 12),
        _buildInsights(context, l10n),
        const SizedBox(height: 16),
        if (_section == _AnalysisSection.evolution) ...[
          _buildChartCard(context, l10n, series, colorById, colors),
          const SizedBox(height: 24),
          for (var i = 0; i < rounds.length; i++)
            ..._buildRoundCard(context, l10n, i, series, colorById),
        ] else
          _buildStatsSection(context, l10n),
      ],
    );
  }

  Widget _buildSectionSwitch(AppLocalizations l10n) {
    return SegmentedButton<_AnalysisSection>(
      key: const ValueKey('score-analysis-sections'),
      expandedInsets: EdgeInsets.zero,
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: _AnalysisSection.evolution,
          icon: const Icon(Icons.show_chart),
          label: Text(
            l10n.scoreAnalysisSectionEvolution,
            key: const ValueKey('score-analysis-tab-evolution'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        ButtonSegment(
          value: _AnalysisSection.stats,
          icon: const Icon(Icons.query_stats),
          label: Text(
            l10n.scoreAnalysisSectionStats,
            key: const ValueKey('score-analysis-tab-stats'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
      selected: {_section},
      onSelectionChanged: (value) => setState(() => _section = value.first),
    );
  }

  /// Curated reading of the match: the few sentences that actually
  /// describe how the game is going, instead of raw numbers alone.
  Widget _buildInsights(BuildContext context, AppLocalizations l10n) {
    final analytics = ScoreAnalytics.analyze(detail);
    if (analytics.players.isEmpty) return const SizedBox.shrink();
    final leader = analytics.players.first;
    final tied = analytics.players.where((p) => p.gapToLeader == 0).length > 1;
    final items = <(IconData, String)>[
      if (tied)
        (Icons.balance, l10n.scoreAnalysisTiedLead)
      else if (analytics.players.length > 1)
        (
          Icons.emoji_events_outlined,
          l10n.scoreAnalysisLeaderGap(leader.playerName, analytics.finalMargin),
        ),
      if (analytics.leaderComeback > 0)
        (
          Icons.replay,
          l10n.scoreAnalysisComeback(
            leader.playerName,
            analytics.leaderComeback,
          ),
        ),
      if (analytics.leadChanges > 0)
        (
          Icons.swap_horiz,
          '${l10n.scoreAnalysisLeadChanges}: ${analytics.leadChanges}',
        ),
    ];
    // Hottest hand: best recent average clearly above own average.
    PlayerScoreAnalytics? hottest;
    for (final player in analytics.players) {
      final delta = player.trendDelta;
      if (delta == null || delta <= 0) continue;
      if (hottest == null || delta > (hottest.trendDelta ?? 0)) {
        hottest = player;
      }
    }
    if (hottest != null && analytics.roundCount >= 4) {
      items.add((
        Icons.local_fire_department_outlined,
        l10n.scoreAnalysisHottest(
          hottest.playerName,
          l10n.formatDecimal(hottest.recentAverage),
        ),
      ));
    }
    final projected = leader.projectedRoundsToTarget;
    if (projected != null && projected > 0) {
      items.add((
        Icons.flag_outlined,
        l10n.scoreAnalysisProjection(leader.playerName, projected),
      ));
    }
    if (detail.session.mode == ScoreMode.fixedRounds &&
        detail.session.totalRounds != null) {
      final left = detail.session.totalRounds! - analytics.roundCount;
      if (left > 0) {
        items.add((Icons.hourglass_bottom, l10n.scoreAnalysisRoundsLeft(left)));
      }
    }
    if (items.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return ThemeContainer(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.scoreAnalysisInsights,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final (icon, text) in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatsSection(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final analytics = ScoreAnalytics.analyze(detail);
    final names = {
      for (final player in detail.players) player.playerId: player.playerName,
    };
    final placements = ScoreEngine.placements(detail);
    final totals = ScoreEngine.totals(detail);
    final hasRanking =
        detail.session.status == 'finished' ||
        totals.values.any((value) => value != 0);
    String namesFor(List<String> ids) => [
      for (final id in ids)
        if ((names[id] ?? '').isNotEmpty) names[id]!,
    ].join(', ');
    final mostLedNames = namesFor(analytics.mostRoundsLedPlayerIds);
    final streakNames = namesFor(analytics.longestStreakPlayerIds);
    final bestRoundDetail =
        analytics.bestRoundPlayerName != null &&
            analytics.bestRoundNumber != null
        ? '${analytics.bestRoundPlayerName} · '
              '${l10n.scoreRound(analytics.bestRoundNumber!)}'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.scoreAnalysisStatsOverview,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        ThemeContainer(
          padding: const EdgeInsets.all(16),
          child: _statGrid(context, [
            _statTile(
              context,
              label: l10n.scoreAnalysisRounds,
              value: '${analytics.roundCount}',
            ),
            _statTile(
              context,
              label: l10n.scoreAnalysisAvgTable,
              value: l10n.formatDecimal(analytics.averagePointsPerRound),
            ),
            _statTile(
              context,
              label: l10n.scoreAnalysisFinalMargin,
              value: '${analytics.finalMargin}',
            ),
            _statTile(
              context,
              label: l10n.scoreAnalysisBestRound,
              value: analytics.bestRoundPoints == null
                  ? '—'
                  : _formatPoints(analytics.bestRoundPoints!),
              detail: bestRoundDetail,
            ),
            _statTile(
              context,
              label: l10n.scoreAnalysisMostLed,
              value: mostLedNames.isEmpty ? '—' : mostLedNames,
              detail: mostLedNames.isEmpty
                  ? null
                  : l10n.scoreAnalysisRoundsLed(
                      analytics.mostRoundsLedCount,
                      analytics.roundCount,
                    ),
            ),
            _statTile(
              context,
              label: l10n.scoreAnalysisLeadChanges,
              value: '${analytics.leadChanges}',
            ),
            _statTile(
              context,
              label: l10n.scoreAnalysisLongestStreak,
              value: streakNames.isEmpty ? '—' : streakNames,
              detail: streakNames.isEmpty
                  ? null
                  : l10n.scoreAnalysisStreak(analytics.longestStreakCount),
            ),
          ]),
        ),
        const SizedBox(height: 24),
        Text(l10n.scoreAnalysisStatsPlayers, style: theme.textTheme.titleLarge),
        const SizedBox(height: 10),
        for (final player in analytics.players)
          _buildPlayerStatsCard(
            context,
            l10n,
            analytics,
            player,
            placements[player.playerId] ?? 0,
            showRanking: hasRanking,
          ),
      ],
    );
  }

  Widget _buildPlayerStatsCard(
    BuildContext context,
    AppLocalizations l10n,
    MatchScoreAnalytics analytics,
    PlayerScoreAnalytics stats,
    int placement, {
    bool showRanking = false,
  }) {
    final theme = Theme.of(context);
    final sessionPlayer = detail.players.firstWhere(
      (player) => player.playerId == stats.playerId,
      orElse: () => ScoreSessionPlayer(
        sessionId: detail.session.id,
        playerId: stats.playerId,
        playerName: stats.playerName,
        seatOrder: 0,
      ),
    );
    final showCrown = showRanking && RankingCrown.supports(placement);
    final winPercent = analytics.roundCount == 0
        ? 0
        : ((stats.roundWins / analytics.roundCount) * 100).round();
    final bestRoundDetail = stats.bestRoundNumber == null
        ? null
        : l10n.scoreRound(stats.bestRoundNumber!);

    return ThemeContainer(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  PlacementBadge(
                    key: ValueKey('analysis-placement-${stats.playerId}'),
                    placement: placement,
                    size: 28,
                  ),
                  if (showCrown)
                    Positioned(
                      right: -7,
                      top: -7,
                      child: RankingCrown(
                        key: ValueKey('analysis-rank-crown-${stats.playerId}'),
                        placement: placement,
                        size: 20,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              _avatar(context, sessionPlayer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  stats.playerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${stats.total}',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _gapChip(context, l10n, stats),
              const SizedBox(width: 8),
              Expanded(child: _sparkline(context, stats)),
            ],
          ),
          if (stats.pointsToTarget != null &&
              (detail.session.targetScore ?? 0) > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (stats.total / detail.session.targetScore!).clamp(
                  0.0,
                  1.0,
                ),
                minHeight: 8,
              ),
            ),
          ],
          const SizedBox(height: 10),
          _metricRows(context, [
            (
              l10n.scoreAnalysisAvgRound,
              l10n.formatDecimal(stats.averagePerRound),
            ),
            (l10n.scoreAnalysisRecent, l10n.formatDecimal(stats.recentAverage)),
            if (stats.trendDelta != null)
              (
                l10n.scoreAnalysisTrend,
                '${stats.trendDelta! > 0
                        ? '↑'
                        : stats.trendDelta! < 0
                        ? '↓'
                        : '→'} '
                    '${l10n.formatDecimal(stats.trendDelta!.abs())}',
              ),
            if (stats.consistencyPercent != null)
              (l10n.scoreAnalysisConsistency, '${stats.consistencyPercent}%'),
            (
              l10n.scoreAnalysisRoundWins,
              '${stats.roundWins}/${analytics.roundCount} · $winPercent%',
            ),
            (l10n.scoreAnalysisZeroRounds, '${stats.zeroRounds}'),
            (
              l10n.scoreAnalysisBestRound,
              stats.bestRoundPoints == null
                  ? '—'
                  : '${_formatPoints(stats.bestRoundPoints!)}'
                        '${bestRoundDetail == null ? '' : ' · $bestRoundDetail'}',
            ),
            (
              l10n.scoreAnalysisWorstRound,
              stats.worstRoundPoints == null
                  ? '—'
                  : _formatPoints(stats.worstRoundPoints!),
            ),
            (l10n.scoreAnalysisBestStreak, '${stats.bestWinStreak}'),
            (l10n.scoreAnalysisShare, '${stats.pointsSharePercent.round()}%'),
            if (stats.pointsToTarget != null)
              (
                l10n.scoreAnalysisToTarget,
                stats.projectedRoundsToTarget == null
                    ? '${stats.pointsToTarget}'
                    : '${stats.pointsToTarget} · '
                          '${l10n.scoreAnalysisProjected(stats.projectedRoundsToTarget!)}',
              ),
          ]),
        ],
      ),
    );
  }

  Widget _gapChip(
    BuildContext context,
    AppLocalizations l10n,
    PlayerScoreAnalytics stats,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final leading = stats.gapToLeader == 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: leading
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        leading
            ? l10n.scoreAnalysisLeading
            : l10n.scoreAnalysisGapLeader(stats.gapToLeader),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: leading ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  /// Tiny per-round bars: the shape of the match at a glance.
  /// Bars keep a fixed width (capped total) so two rounds do not
  /// stretch into one giant block next to the gap chip.
  Widget _sparkline(BuildContext context, PlayerScoreAnalytics stats) {
    final scheme = Theme.of(context).colorScheme;
    final scores = stats.roundScores;
    if (scores.isEmpty) return const SizedBox.shrink();
    final maxAbs = scores.fold<int>(1, (m, v) => math.max(m, v.abs()));
    const barWidth = 10.0;
    const gap = 3.0;
    final width = math.min(
      156.0,
      scores.length * barWidth + (scores.length - 1) * gap,
    );
    return Align(
      alignment: Alignment.centerRight,
      child: SizedBox(
        width: width,
        height: 28,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < scores.length; i++) ...[
              if (i > 0) const SizedBox(width: gap),
              Expanded(
                child: Container(
                  height: math.max(3, 28 * scores[i].abs() / maxAbs),
                  decoration: BoxDecoration(
                    color: scores[i] == 0
                        ? scheme.outline.withValues(alpha: 0.4)
                        : scores[i] < 0
                        ? scheme.error
                        : scheme.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Uniform mini-cards, same pattern as the match overview:
  /// label on top (up to two lines, never squeezed beside the
  /// value), value below. The old label+value row truncated
  /// almost every label with an ellipsis on a phone.
  Widget _metricRows(BuildContext context, List<(String, String)> metrics) {
    return _statGrid(context, [
      for (final (label, value) in metrics)
        _statTile(context, label: label, value: value),
    ]);
  }

  /// Grid of stat tiles with equal heights within each row, so
  /// cards with a detail line do not look fatter than their
  /// neighbours.
  Widget _statGrid(BuildContext context, List<Widget> tiles) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 460 ? 3 : 2;
        final rows = <Widget>[];
        for (var start = 0; start < tiles.length; start += columns) {
          final rowTiles = tiles.sublist(
            start,
            math.min(start + columns, tiles.length),
          );
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < columns; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: i < rowTiles.length
                          ? rowTiles[i]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              rows[i],
            ],
          ],
        );
      },
    );
  }

  Widget _statTile(
    BuildContext context, {
    required String label,
    required String value,
    String? detail,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Reserve two label lines in every tile so values line
          // up across the row even when labels wrap differently.
          SizedBox(
            height: 30,
            child: Align(
              alignment: Alignment.topLeft,
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.25,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 2),
            Text(
              detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _formatPoints(int points) =>
      points > 0 ? '+$points' : '$points';

  Widget _buildChartCard(
    BuildContext context,
    AppLocalizations l10n,
    Map<String, List<int>> series,
    Map<String, Color> colorById,
    List<Color> palette,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final totals = ScoreEngine.totals(detail);
    final orderedPlayers = ScoreEngine.standings(detail);
    final roundCount = detail.rounds.length;
    final allValues = series.values.expand((values) => values).toList();
    final lowest = allValues.isEmpty
        ? 0.0
        : allValues.reduce((a, b) => a < b ? a : b).toDouble();
    final highest = allValues.isEmpty
        ? 0.0
        : allValues.reduce((a, b) => a > b ? a : b).toDouble();
    final span = (highest - lowest).abs();
    final minY = lowest < 0 ? lowest - (span == 0 ? 10.0 : span * 0.1) : 0.0;
    final maxY = highest + (span == 0 ? 10.0 : span * 0.15);
    final yInterval = _niceInterval(maxY - minY);
    final labelStep = math.max(1, (roundCount / 6).ceil());
    final targetValue =
        detail.session.mode == ScoreMode.target &&
            detail.session.status != 'finished' &&
            (detail.session.targetScore ?? 0) > 0
        ? detail.session.targetScore!.toDouble()
        : null;
    final targetLine =
        targetValue != null && targetValue >= minY && targetValue <= maxY
        ? targetValue
        : null;

    final bars = [
      for (final player in orderedPlayers)
        LineChartBarData(
          isCurved: true,
          curveSmoothness: 0.2,
          color: colorById[player.playerId],
          barWidth: 3,
          isStrokeCapRound: true,
          dotData: FlDotData(
            show: roundCount <= 12,
            getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
              radius: index == roundCount - 1 ? 4.5 : 3,
              color: colorById[player.playerId] ?? scheme.primary,
              strokeWidth: 1.5,
              strokeColor: scheme.surface,
            ),
          ),
          belowBarData: BarAreaData(show: false),
          spots: [
            for (var i = 0; i < roundCount; i++)
              FlSpot(
                (i + 1).toDouble(),
                (series[player.playerId]?[i] ?? 0).toDouble(),
              ),
          ],
        ),
    ];

    return ThemeContainer(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.scoreAnalysisTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.scoreAnalysisSubtitle,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 220,
            child: LineChart(
              LineChartData(
                minX: 0.5,
                maxX: (roundCount + 0.5).toDouble(),
                minY: minY,
                maxY: maxY,
                clipData: const FlClipData.all(),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: yInterval,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: scheme.outline.withValues(alpha: 0.45),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    bottom: BorderSide(color: scheme.outline),
                    left: BorderSide(color: scheme.outline),
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        final round = value.round();
                        if ((value - round).abs() > 0.001 ||
                            round < 1 ||
                            round > roundCount) {
                          return const SizedBox.shrink();
                        }
                        final show =
                            (round - 1) % labelStep == 0 || round == roundCount;
                        if (!show) return const SizedBox.shrink();
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            '$round',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: yInterval,
                      reservedSize: 44,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          _compactNumber(value),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ),
                  ),
                ),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    if (targetLine != null)
                      HorizontalLine(
                        y: targetLine,
                        color: scheme.tertiary,
                        strokeWidth: 1.5,
                        dashArray: const [6, 4],
                        label: HorizontalLineLabel(
                          show: true,
                          alignment: Alignment.topRight,
                          padding: const EdgeInsets.only(right: 4, bottom: 2),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.tertiary,
                                fontWeight: FontWeight.w700,
                              ),
                          labelResolver: (_) =>
                              '${l10n.scoreTarget} ${targetLine.round()}',
                        ),
                      ),
                  ],
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => scheme.inverseSurface,
                    tooltipPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    tooltipMargin: 8,
                    getTooltipItems: (touchedSpots) => [
                      for (final spot in touchedSpots)
                        _chartTooltipItem(
                          l10n,
                          scheme,
                          orderedPlayers[spot.barIndex],
                          spot,
                        ),
                    ],
                  ),
                ),
                lineBarsData: bars,
              ),
              duration: const Duration(milliseconds: 250),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              for (final player in orderedPlayers)
                _legendItem(
                  context,
                  colorById[player.playerId] ?? palette.first,
                  player,
                  totals[player.playerId] ?? 0,
                ),
            ],
          ),
        ],
      ),
    );
  }

  LineTooltipItem _chartTooltipItem(
    AppLocalizations l10n,
    ColorScheme scheme,
    ScoreSessionPlayer player,
    FlSpot spot,
  ) {
    final roundIndex = spot.x.round() - 1;
    final round = roundIndex >= 0 && roundIndex < detail.rounds.length
        ? detail.rounds[roundIndex]
        : null;
    final delta = round == null
        ? 0
        : ScoreEngine.roundPoints(detail, round)[player.playerId] ?? 0;
    final line = round == null
        ? '${player.playerName} · ${spot.y.round()}'
        : '${player.playerName} ${_formatPoints(delta)} → ${spot.y.round()}';
    return LineTooltipItem(
      line,
      TextStyle(
        color: scheme.onInverseSurface,
        fontWeight: FontWeight.w600,
        fontSize: 12,
        height: 1.3,
      ),
    );
  }

  Widget _legendItem(
    BuildContext context,
    Color color,
    ScoreSessionPlayer player,
    int total,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        _avatar(context, player),
        const SizedBox(width: 6),
        Text(
          '${player.playerName} ($total)',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  List<Widget> _buildRoundCard(
    BuildContext context,
    AppLocalizations l10n,
    int roundIndex,
    Map<String, List<int>> series,
    Map<String, Color> colorById,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final round = detail.rounds[roundIndex];
    final points = ScoreEngine.roundPoints(detail, round);
    final lowest =
        ScoreRules.of(
          detail.session.scoringRule,
          customCategories: detail.session.customCategories,
        ).lowerIsBetter ||
        detail.session.mode == ScoreMode.lowest;
    final hasAnyPoints = points.values.any((value) => value != 0);
    final bestIds = hasAnyPoints
        ? ScoreEngine.roundBestIds(detail, roundIndex)
        : const <String>[];
    final bestNames = [
      for (final player in detail.players)
        if (bestIds.contains(player.playerId)) player.playerName,
    ];
    final seatById = {
      for (final player in detail.players) player.playerId: player.seatOrder,
    };
    final sortedEntries = points.entries.toList()
      ..sort((a, b) {
        final byPoints = lowest
            ? a.value.compareTo(b.value)
            : b.value.compareTo(a.value);
        return byPoints != 0
            ? byPoints
            : (seatById[a.key] ?? 0).compareTo(seatById[b.key] ?? 0);
      });
    final nameById = {
      for (final player in detail.players) player.playerId: player.playerName,
    };

    return [
      ThemeContainer(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: scheme.primaryContainer,
                  child: Text(
                    '${roundIndex + 1}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.scoreRound(roundIndex + 1),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (bestNames.isNotEmpty)
                  Flexible(
                    child: Text(
                      l10n.scoreRoundBest(bestNames.join(', ')),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            for (final entry in sortedEntries.where((e) => e.value != 0))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: colorById[entry.key] ?? scheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _avatar(
                      context,
                      detail.players.firstWhere(
                        (player) => player.playerId == entry.key,
                        orElse: () => ScoreSessionPlayer(
                          sessionId: detail.session.id,
                          playerId: entry.key,
                          playerName: nameById[entry.key] ?? '',
                          seatOrder: 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        nameById[entry.key] ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      '${entry.value > 0 ? '+' : ''}${entry.value}',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 64,
                      child: Text(
                        l10n.scoreTotalAfter(
                          series[entry.key]?[roundIndex] ?? 0,
                        ),
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            if (sortedEntries.any((e) => e.value == 0))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.scoreAnalysisZeroPlayers(
                    sortedEntries
                        .where((e) => e.value == 0)
                        .map((e) => nameById[e.key] ?? '')
                        .join(', '),
                  ),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  static double _niceInterval(double span) {
    if (span <= 0) return 1;
    final raw = span / 4;
    final magnitude = math
        .pow(10, (math.log(raw) / math.ln10).floor())
        .toDouble();
    final normalized = raw / magnitude;
    final nice = normalized <= 1
        ? 1
        : normalized <= 2
        ? 2
        : normalized <= 5
        ? 5
        : 10;
    return math.max(1, nice * magnitude).toDouble();
  }

  static String _compactNumber(double value) {
    final rounded = value.round();
    if (rounded.abs() >= 1000) {
      final thousands = rounded / 1000;
      final text = thousands == thousands.roundToDouble()
          ? thousands.toStringAsFixed(0)
          : thousands.toStringAsFixed(1);
      return '${text}k';
    }
    return '$rounded';
  }
}
