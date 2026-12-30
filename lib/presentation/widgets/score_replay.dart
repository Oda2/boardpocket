import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/components/ranking_crown.dart';
import '../../core/components/theme_container.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/score_session.dart';
import '../../data/services/score_engine.dart';
import '../../data/services/score_rules.dart';

typedef ScoreAvatarBuilder = Widget Function(
  BuildContext context,
  ScoreSessionPlayer player,
  double radius,
);

/// Remembers, per match detail, whether the automatic replay already
/// played through once. Returning to the analysis tab later shows the
/// final result instead of replaying everything again.
final Expando<bool> _replayPlayed = Expando<bool>('scoreReplayPlayed');

/// Explicitly re-arms the automatic replay for [detail], used when the
/// user taps the "Match replay" button on the finished scoreboard.
void resetScoreReplay(ScoreSessionDetail detail) {
  _replayPlayed[detail] = false;
}

/// One frame of the round-by-round replay: totals interpolate between
/// rounds while the round label and per-round deltas follow the current
/// step. Used to animate the final match dashboard like a step-by-step
/// results screen.
class _ReplayFrame {
  final bool started;
  final bool finished;
  final int roundIndex;
  final int currentRound;
  final Map<String, double> reveals;
  final Map<String, double> totals;
  final Map<String, int> roundPoints;

  const _ReplayFrame({
    required this.started,
    required this.finished,
    required this.roundIndex,
    required this.currentRound,
    required this.reveals,
    required this.totals,
    required this.roundPoints,
  });
}

/// Animated evolution chart for the score analysis. When the match is
/// finished it replays the rounds one by one: the standings reorder
/// with the players' avatars while the cumulative curves grow to the
/// final result. A restart button lets the table watch it again.
class ScoreReplayDashboard extends StatefulWidget {
  final ScoreSessionDetail detail;
  final Map<String, List<int>> series;
  final Map<String, Color> colorById;
  final List<Color> palette;
  final ScoreAvatarBuilder avatarBuilder;

  const ScoreReplayDashboard({
    super.key,
    required this.detail,
    required this.series,
    required this.colorById,
    required this.palette,
    required this.avatarBuilder,
  });

  @override
  State<ScoreReplayDashboard> createState() => _ScoreReplayDashboardState();
}

class _ScoreReplayDashboardState extends State<ScoreReplayDashboard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  ScoreSessionDetail get detail => widget.detail;
  int get _roundCount => detail.rounds.length;
  bool get _isFinal => detail.session.status == 'finished';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _replayDuration(_roundCount),
    );
    final alreadyPlayed = _replayPlayed[detail] ?? false;
    if (_isFinal && _roundCount > 0 && !alreadyPlayed) {
      _replayPlayed[detail] = true;
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant ScoreReplayDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldDetail = oldWidget.detail;
    final changed =
        oldDetail.session.id != detail.session.id ||
        oldDetail.rounds.length != _roundCount ||
        oldDetail.session.status != detail.session.status;
    if (!changed) return;
    _controller.duration = _replayDuration(_roundCount);
    final alreadyPlayed = _replayPlayed[detail] ?? false;
    if (_isFinal && _roundCount > 0 && !alreadyPlayed) {
      _replayPlayed[detail] = true;
      _controller.forward(from: 0);
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Longer matches play faster per round so the replay stays snappy.
  static Duration _replayDuration(int rounds) {
    final perRound = rounds <= 6
        ? 1100
        : rounds <= 12
        ? 850
        : rounds <= 20
        ? 650
        : 500;
    return Duration(milliseconds: math.max(1, rounds * perRound));
  }

  void _togglePlayback() {
    if (_controller.isAnimating) {
      _controller.stop();
    } else if (_controller.isCompleted) {
      _controller.forward(from: 0);
    } else {
      _controller.forward();
    }
    setState(() {});
  }

  void _restart() {
    _controller.forward(from: 0);
    setState(() {});
  }

  _ReplayFrame _frameFor(double progress) {
    final rounds = _roundCount;
    final p = progress.clamp(0.0, 1.0);
    final finished = p >= 1.0;
    final step = p * rounds;
    final roundIndex = finished
        ? rounds - 1
        : math.min(rounds - 1, step.floor());
    final local = finished ? 1.0 : step - roundIndex;
    // Each player's points are revealed one at a time (seat order)
    // during the first part of the round; then the new totals hold for
    // a beat before the next round starts.
    const revealWindow = 0.7;
    final orderedPlayers = [...detail.players]
      ..sort((a, b) => a.seatOrder.compareTo(b.seatOrder));
    final playerCount = orderedPlayers.length;
    final started = p > 0;
    final reveals = <String, double>{};
    final totals = <String, double>{};
    for (var i = 0; i < playerCount; i++) {
      final player = orderedPlayers[i];
      final id = player.playerId;
      final start = (i / playerCount) * revealWindow;
      final end = ((i + 1) / playerCount) * revealWindow;
      final localReveal = ((local - start) / (end - start)).clamp(0.0, 1.0);
      final reveal = Curves.easeOutCubic.transform(localReveal);
      reveals[id] = reveal;
      final values = widget.series[id] ?? const <int>[];
      final previous = roundIndex == 0 ? 0 : values[roundIndex - 1];
      final target = values[roundIndex];
      totals[id] = previous + (target - previous) * reveal;
    }
    final round = started ? detail.rounds[roundIndex] : null;
    return _ReplayFrame(
      started: started,
      finished: finished,
      roundIndex: roundIndex,
      currentRound: started ? roundIndex + 1 : 0,
      reveals: reveals,
      totals: totals,
      roundPoints: round == null
          ? const <String, int>{}
          : ScoreEngine.roundPoints(detail, round),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => _buildCard(context),
    );
  }

  Widget _buildCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final progress = _isFinal ? _controller.value : 1.0;
    final frame = _frameFor(progress);
    final replay = _isFinal && _roundCount > 0;
    final orderedPlayers = ScoreEngine.standings(detail);
    final roundCount = _roundCount;
    final allValues = widget.series.values.expand((values) => values).toList();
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
          color: widget.colorById[player.playerId],
          barWidth: 3,
          isStrokeCapRound: true,
          dotData: FlDotData(
            show: roundCount <= 12,
            getDotPainter: (spot, percent, bar, index) {
              final lastIndex = frame.started ? frame.roundIndex : 0;
              return FlDotCirclePainter(
                radius: index == lastIndex ? 4.5 : 3,
                color: widget.colorById[player.playerId] ?? scheme.primary,
                strokeWidth: 1.5,
                strokeColor: scheme.surface,
              );
            },
          ),
          belowBarData: BarAreaData(show: false),
          spots: _spotsFor(player, frame),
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
          if (replay) ...[
            const SizedBox(height: 14),
            _buildReplayControls(context, l10n, frame),
            const SizedBox(height: 12),
            _buildStandings(context, frame),
          ],
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              const chartHeight = 220.0;
              // Left titles reserve 44px and the border adds 1px, so
              // the plot area starts at 45px and ends 1px above the
              // bottom margin.
              const leftPad = 45.0;
              const bottomPad = 28.0;
              const markerSize = 26.0;
              final plotWidth = math.max(1.0, constraints.maxWidth - leftPad);
              final plotHeight = math.max(1.0, chartHeight - bottomPad - 1);
              double pixelX(double round) {
                final fraction = (round - 0.5) / math.max(1, roundCount);
                return leftPad + fraction * plotWidth;
              }

              double pixelY(double value) {
                final fraction =
                    ((value - minY) / math.max(0.0001, maxY - minY)).clamp(
                      0.0,
                      1.0,
                    );
                return (1 - fraction) * plotHeight;
              }

              return SizedBox(
                height: chartHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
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
                                      (round - 1) % labelStep == 0 ||
                                      round == roundCount;
                                  if (!show) return const SizedBox.shrink();
                                  return SideTitleWidget(
                                    meta: meta,
                                    child: Text(
                                      '$round',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall,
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
                                getTitlesWidget: (value, meta) =>
                                    SideTitleWidget(
                                      meta: meta,
                                      child: Text(
                                        _compactNumber(value),
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall,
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
                                    padding: const EdgeInsets.only(
                                      right: 4,
                                      bottom: 2,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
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
                        duration: replay
                            ? Duration.zero
                            : const Duration(milliseconds: 250),
                      ),
                    ),
                    for (final player in orderedPlayers)
                      _buildChartAvatar(
                        context,
                        scheme,
                        player,
                        frame,
                        pixelX,
                        pixelY,
                        markerSize,
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              for (final player in orderedPlayers)
                _legendItem(
                  context,
                  widget.colorById[player.playerId] ?? widget.palette.first,
                  player,
                  (frame.totals[player.playerId] ?? 0).round(),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChartAvatar(
    BuildContext context,
    ColorScheme scheme,
    ScoreSessionPlayer player,
    _ReplayFrame frame,
    double Function(double) pixelX,
    double Function(double) pixelY,
    double markerSize,
  ) {
    final spots = _spotsFor(player, frame);
    final spot = spots.last;
    final color = widget.colorById[player.playerId] ?? scheme.primary;
    final left = (pixelX(spot.x) - markerSize / 2).clamp(0.0, 10000.0);
    final top = (pixelY(spot.y) - markerSize / 2).clamp(0.0, 10000.0);
    return Positioned(
      key: ValueKey('score-replay-chart-avatar-${player.playerId}'),
      left: left,
      top: top,
      width: markerSize,
      height: markerSize,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.all(1),
          decoration: BoxDecoration(
            color: scheme.surface,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: 0.25),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: widget.avatarBuilder(context, player, 10),
        ),
      ),
    );
  }

  List<FlSpot> _spotsFor(ScoreSessionPlayer player, _ReplayFrame frame) {
    if (!frame.started) {
      return const [FlSpot(1, 0)];
    }
    final values = widget.series[player.playerId] ?? const <int>[];
    final spots = <FlSpot>[];
    for (var i = 0; i < frame.roundIndex; i++) {
      spots.add(FlSpot((i + 1).toDouble(), values[i].toDouble()));
    }
    spots.add(
      FlSpot(
        (frame.roundIndex + 1).toDouble(),
        frame.totals[player.playerId] ?? 0,
      ),
    );
    return spots;
  }

  Widget _buildReplayControls(
    BuildContext context,
    AppLocalizations l10n,
    _ReplayFrame frame,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isAnimating = _controller.isAnimating;
    final label = !frame.started
        ? l10n.scoreReplayStart
        : frame.finished
        ? l10n.scoreReplayFinal
        : l10n.scoreReplayRound(frame.currentRound, _roundCount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        frame.finished
                            ? Icons.emoji_events
                            : Icons.play_circle_outline,
                        size: 16,
                        color: scheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          label,
                          key: const ValueKey('score-replay-round-label'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              key: const ValueKey('score-replay-restart'),
              tooltip: l10n.scoreReplayRestart,
              onPressed: _restart,
              icon: const Icon(Icons.replay),
              visualDensity: VisualDensity.compact,
            ),
            if (!frame.finished)
              IconButton(
                key: const ValueKey('score-replay-toggle'),
                tooltip: isAnimating
                    ? l10n.scoreReplayPause
                    : l10n.scoreReplayPlay,
                onPressed: _togglePlayback,
                icon: Icon(isAnimating ? Icons.pause : Icons.play_arrow),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: _controller.value,
            minHeight: 4,
          ),
        ),
      ],
    );
  }

  Widget _buildStandings(BuildContext context, _ReplayFrame frame) {
    final players = [...detail.players];
    final lowerIsBetter =
        ScoreRules.of(
          detail.session.scoringRule,
          customCategories: detail.session.customCategories,
        ).lowerIsBetter ||
        detail.session.mode == ScoreMode.lowest;
    players.sort((a, b) {
      final totalA = frame.totals[a.playerId] ?? 0;
      final totalB = frame.totals[b.playerId] ?? 0;
      final byTotal = lowerIsBetter
          ? totalA.compareTo(totalB)
          : totalB.compareTo(totalA);
      return byTotal != 0 ? byTotal : a.seatOrder.compareTo(b.seatOrder);
    });
    final placements = <String, int>{};
    for (var i = 0; i < players.length; i++) {
      final id = players[i].playerId;
      final total = frame.totals[id] ?? 0;
      if (i > 0) {
        final previousId = players[i - 1].playerId;
        final previousTotal = frame.totals[previousId] ?? 0;
        if ((total - previousTotal).abs() < 0.0001) {
          placements[id] = placements[previousId]!;
        } else {
          placements[id] = i + 1;
        }
      } else {
        placements[id] = 1;
      }
    }
    const rowHeight = 50.0;
    const gap = 6.0;
    final height =
        players.length * rowHeight + math.max(0, players.length - 1) * gap;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          for (var i = 0; i < players.length; i++)
            AnimatedPositioned(
              key: ValueKey('score-replay-row-${players[i].playerId}'),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              top: i * (rowHeight + gap),
              left: 0,
              right: 0,
              height: rowHeight,
              child: _buildStandingRow(
                context,
                players[i],
                placements[players[i].playerId] ?? i + 1,
                frame,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStandingRow(
    BuildContext context,
    ScoreSessionPlayer player,
    int placement,
    _ReplayFrame frame,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = widget.colorById[player.playerId] ?? widget.palette.first;
    final total = (frame.totals[player.playerId] ?? 0).round();
    final delta = frame.roundPoints[player.playerId] ?? 0;
    final reveal = frame.reveals[player.playerId] ?? 0;
    final showDelta = frame.started && reveal > 0.05 && delta != 0;
    final highlight = showDelta;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: highlight
            ? scheme.primaryContainer.withValues(alpha: 0.55)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlight
              ? scheme.primary.withValues(alpha: 0.35)
              : Colors.transparent,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 26,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          PlacementBadge(placement: placement, size: 20),
          const SizedBox(width: 8),
          widget.avatarBuilder(context, player, 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              player.playerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (showDelta) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: delta < 0
                    ? scheme.errorContainer
                    : scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${delta > 0 ? '+' : ''}$delta',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: delta < 0
                      ? scheme.onErrorContainer
                      : scheme.onSecondaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            '$total',
            key: ValueKey('score-replay-score-${player.playerId}'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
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
        widget.avatarBuilder(context, player, 12),
        const SizedBox(width: 6),
        Text(
          '${player.playerName} ($total)',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  static String _formatPoints(int points) =>
      points > 0 ? '+$points' : '$points';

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
