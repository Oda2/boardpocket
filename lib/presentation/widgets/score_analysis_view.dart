import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/person_avatar.dart';
import '../../core/components/theme_container.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/score_session.dart';
import '../../data/services/score_engine.dart';
import '../../data/services/score_rules.dart';
import '../providers/player_provider.dart';

/// Round-by-round score analysis: cumulative score curves per player and a
/// per-round breakdown with points scored and running totals.
class ScoreAnalysisView extends StatelessWidget {
  final ScoreSessionDetail detail;

  const ScoreAnalysisView({super.key, required this.detail});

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
        _buildChartCard(context, l10n, series, colorById, colors),
        const SizedBox(height: 24),
        for (var i = 0; i < rounds.length; i++)
          ..._buildRoundCard(context, l10n, i, series, colorById),
      ],
    );
  }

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
              radius: 3,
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
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => scheme.inverseSurface,
                    getTooltipItems: (touchedSpots) => [
                      for (final spot in touchedSpots)
                        LineTooltipItem(
                          '${orderedPlayers[spot.barIndex].playerName}: '
                          '${spot.y.round()}',
                          TextStyle(
                            color: scheme.onInverseSurface,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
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
        ScoreRules.of(detail.session.scoringRule).lowerIsBetter ||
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
            for (final entry in sortedEntries)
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
                      width: 76,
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
