import 'dart:math' as math;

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
import 'score_replay.dart';

/// Round-by-round score analysis: cumulative score curves, a per-round
/// breakdown and a statistics view derived from the same round data.
class ScoreAnalysisView extends StatefulWidget {
  final ScoreSessionDetail detail;

  const ScoreAnalysisView({super.key, required this.detail});

  @override
  State<ScoreAnalysisView> createState() => _ScoreAnalysisViewState();
}

enum _AnalysisSection { evolution, stats }

enum _StatsSection { general, players }

class _ScoreAnalysisViewState extends State<ScoreAnalysisView> {
  _AnalysisSection _section = _AnalysisSection.evolution;
  _StatsSection _statsSection = _StatsSection.general;
  String? _selectedPlayerId;

  ScoreSessionDetail get detail => widget.detail;

  /// Same registry lookup as the board: session players only carry a
  /// name snapshot, the photo/emoji lives on the registered person.
  Widget _avatar(
    BuildContext context,
    ScoreSessionPlayer player, {
    double radius = 12,
  }) {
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
    return PersonAvatar(
      name: player.playerName,
      avatar: avatar,
      radius: radius,
    );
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
          ScoreReplayDashboard(
            detail: detail,
            series: series,
            colorById: colorById,
            palette: colors,
            avatarBuilder: (context, player, radius) =>
                _avatar(context, player, radius: radius),
          ),
          const SizedBox(height: 24),
          for (var i = 0; i < rounds.length; i++)
            ..._buildRoundCard(context, l10n, i, series, colorById),
        ] else
          _buildStatsSection(context, l10n, colorById, colors),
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

  Widget _buildStatsSection(
    BuildContext context,
    AppLocalizations l10n,
    Map<String, Color> colorById,
    List<Color> colors,
  ) {
    final analytics = ScoreAnalytics.analyze(detail);
    final placements = ScoreEngine.placements(detail);
    final totals = ScoreEngine.totals(detail);
    final hasRanking =
        detail.session.status == 'finished' ||
        totals.values.any((value) => value != 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStatsSwitch(l10n),
        const SizedBox(height: 16),
        if (_statsSection == _StatsSection.general)
          _buildGeneralSection(
            context,
            l10n,
            analytics,
            placements,
            colorById,
            colors,
            hasRanking,
          )
        else
          _buildPlayersSection(
            context,
            l10n,
            analytics,
            placements,
            hasRanking,
          ),
      ],
    );
  }

  Widget _buildStatsSwitch(AppLocalizations l10n) {
    return SegmentedButton<_StatsSection>(
      key: const ValueKey('score-analysis-stats-sections'),
      expandedInsets: EdgeInsets.zero,
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: _StatsSection.general,
          icon: const Icon(Icons.dashboard_outlined),
          label: Text(
            l10n.scoreAnalysisStatsGeneral,
            key: const ValueKey('score-analysis-stats-general'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        ButtonSegment(
          value: _StatsSection.players,
          icon: const Icon(Icons.people_outline),
          label: Text(
            l10n.scoreAnalysisStatsByPlayer,
            key: const ValueKey('score-analysis-stats-players'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
      selected: {_statsSection},
      onSelectionChanged: (value) =>
          setState(() => _statsSection = value.first),
    );
  }

  Widget _buildGeneralSection(
    BuildContext context,
    AppLocalizations l10n,
    MatchScoreAnalytics analytics,
    Map<String, int> placements,
    Map<String, Color> colorById,
    List<Color> colors,
    bool showRanking,
  ) {
    final theme = Theme.of(context);
    final names = {
      for (final player in detail.players) player.playerId: player.playerName,
    };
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
        if (analytics.players.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            l10n.scoreAnalysisPointsShare,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          ThemeContainer(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (var i = 0; i < analytics.players.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _buildShareRow(
                    context,
                    l10n,
                    analytics.players[i],
                    placements[analytics.players[i].playerId] ?? 0,
                    colorById[analytics.players[i].playerId] ??
                        colors[i % colors.length],
                    showRanking: showRanking,
                  ),
                ],
              ],
            ),
          ),
        ],
        if (analytics.rounds.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            l10n.scoreAnalysisRoundSummary,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          ThemeContainer(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (var i = 0; i < analytics.rounds.length; i++) ...[
                  if (i > 0) const Divider(height: 20),
                  _buildRoundSummaryRow(context, l10n, analytics, i, names),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildShareRow(
    BuildContext context,
    AppLocalizations l10n,
    PlayerScoreAnalytics stats,
    int placement,
    Color color, {
    bool showRanking = false,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final player = _sessionPlayer(stats.playerId, stats.playerName);
    final showCrown = showRanking && RankingCrown.supports(placement);
    return Row(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            PlacementBadge(placement: placement, size: 24),
            if (showCrown)
              Positioned(
                right: -6,
                top: -6,
                child: RankingCrown(
                  key: ValueKey('analysis-rank-crown-${stats.playerId}'),
                  placement: placement,
                  size: 16,
                ),
              ),
          ],
        ),
        const SizedBox(width: 8),
        _avatar(context, player, radius: 13),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      stats.playerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${stats.total}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 38,
                    child: Text(
                      '${stats.pointsSharePercent.round()}%',
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (stats.pointsSharePercent / 100).clamp(0.0, 1.0),
                  minHeight: 6,
                  color: color,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRoundSummaryRow(
    BuildContext context,
    AppLocalizations l10n,
    MatchScoreAnalytics analytics,
    int roundIndex,
    Map<String, String> names,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final round = analytics.rounds[roundIndex];
    String namesFor(List<String> ids) => [
      for (final id in ids)
        if ((names[id] ?? '').isNotEmpty) names[id]!,
    ].join(', ');
    final bestNames = namesFor(round.bestIds);
    final leaderIds = analytics.leadersByRound.length > roundIndex
        ? analytics.leadersByRound[roundIndex]
        : const <String>[];
    final leaderNames = namesFor(leaderIds);
    final leaderTotal =
        leaderIds.isEmpty || analytics.cumulativeByRound.length <= roundIndex
        ? 0
        : analytics.cumulativeByRound[roundIndex][leaderIds.first] ?? 0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: scheme.primaryContainer,
          child: Text(
            '${roundIndex + 1}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                bestNames.isEmpty
                    ? l10n.scoreAnalysisRoundBlank
                    : l10n.scoreRoundBest(bestNames),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (leaderNames.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  l10n.scoreAnalysisRoundLeader(leaderNames, leaderTotal),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlayersSection(
    BuildContext context,
    AppLocalizations l10n,
    MatchScoreAnalytics analytics,
    Map<String, int> placements,
    bool hasRanking,
  ) {
    final theme = Theme.of(context);
    if (analytics.players.isEmpty) return const SizedBox.shrink();
    final selected = analytics.players.firstWhere(
      (player) => player.playerId == _selectedPlayerId,
      orElse: () => analytics.players.first,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.scoreAnalysisStatsPlayers, style: theme.textTheme.titleLarge),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final player in analytics.players)
              ChoiceChip(
                key: ValueKey('score-analysis-player-${player.playerId}'),
                selected: player.playerId == selected.playerId,
                showCheckmark: false,
                avatar: _avatar(
                  context,
                  _sessionPlayer(player.playerId, player.playerName),
                  radius: 10,
                ),
                label: Text('${player.playerName} · ${player.total}'),
                onSelected: (_) =>
                    setState(() => _selectedPlayerId = player.playerId),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _buildPlayerStatsCard(
          context,
          l10n,
          analytics,
          selected,
          placements[selected.playerId] ?? 0,
          showRanking: hasRanking,
        ),
      ],
    );
  }

  ScoreSessionPlayer _sessionPlayer(String playerId, String playerName) {
    return detail.players.firstWhere(
      (player) => player.playerId == playerId,
      orElse: () => ScoreSessionPlayer(
        sessionId: detail.session.id,
        playerId: playerId,
        playerName: playerName,
        seatOrder: 0,
      ),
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
    final scheme = theme.colorScheme;
    final sessionPlayer = _sessionPlayer(stats.playerId, stats.playerName);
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
              l10n.scoreAnalysisStdDev,
              l10n.formatDecimal(stats.standardDeviation),
            ),
            (
              l10n.scoreAnalysisPlayerRoundsLed,
              l10n.scoreAnalysisRoundsLed(
                stats.roundsLed,
                analytics.roundCount,
              ),
            ),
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
          if (stats.cumulativeScores.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              l10n.scoreAnalysisPlayerHistory,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < stats.cumulativeScores.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.55,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n.scoreAnalysisRoundChip(
                        i + 1,
                        _formatPoints(
                          stats.roundScores.length > i
                              ? stats.roundScores[i]
                              : 0,
                        ),
                        stats.cumulativeScores[i],
                        stats.positions.length > i ? stats.positions[i] : 0,
                      ),
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ],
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
}
