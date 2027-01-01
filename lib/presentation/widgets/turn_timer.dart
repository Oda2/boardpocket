import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/i18n.dart';
import '../../data/models/score_session.dart';

/// Per-turn countdown for the player to move. Tap "Pass turn" (or
/// the clock) to hand over; overtime turns red, vibrates and keeps
/// counting up. Each finished turn reports its duration so the
/// result can show the average turn time per player.
class TurnTimer extends StatefulWidget {
  final List<ScoreSessionPlayer> players;
  final int budgetSeconds;
  final void Function(String playerId, Duration turn)? onTurnFinished;
  const TurnTimer({
    super.key,
    required this.players,
    required this.budgetSeconds,
    this.onTurnFinished,
  });

  @override
  State<TurnTimer> createState() => _TurnTimerState();
}

class _TurnTimerState extends State<TurnTimer> {
  Timer? _ticker;
  int _index = 0;
  Duration _elapsed = Duration.zero;
  bool _running = true;
  bool _alerted = false;

  List<ScoreSessionPlayer> get _active =>
      widget.players.where((p) => !p.hasWithdrawn).toList();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!_running || !mounted) return;
      setState(() => _elapsed += const Duration(milliseconds: 250));
      if (!_alerted && _elapsed.inSeconds >= widget.budgetSeconds) {
        _alerted = true;
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.alert);
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _pass() {
    final active = _active;
    if (active.isEmpty) return;
    final current = active[_index % active.length];
    widget.onTurnFinished?.call(current.playerId, _elapsed);
    setState(() {
      _index = (_index + 1) % active.length;
      _elapsed = Duration.zero;
      _alerted = false;
      _running = true;
    });
  }

  String _format(Duration value) {
    final total = value.inSeconds;
    final minutes = total ~/ 60;
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final active = _active;
    if (active.isEmpty) return const SizedBox.shrink();
    final current = active[_index % active.length];
    final remaining = Duration(seconds: widget.budgetSeconds) - _elapsed;
    final overtime = remaining.isNegative;
    final theme = Theme.of(context);
    final color = overtime
        ? theme.colorScheme.error
        : theme.colorScheme.primary;
    return Card(
      key: const ValueKey('turn-timer'),
      color: overtime
          ? theme.colorScheme.errorContainer
          : theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.timerTurnOf(current.playerName),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    overtime
                        ? '${l10n.timerOvertime} +${_format(-remaining)}'
                        : _format(remaining),
                    key: const ValueKey('turn-timer-clock'),
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const ValueKey('turn-timer-pause'),
              tooltip: _running ? l10n.timerPause : l10n.timerResume,
              onPressed: () => setState(() => _running = !_running),
              icon: Icon(
                _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
              ),
            ),
            FilledButton.icon(
              key: const ValueKey('turn-timer-pass'),
              onPressed: _pass,
              icon: const Icon(Icons.skip_next_rounded),
              label: Text(l10n.timerPassTurn),
            ),
          ],
        ),
      ),
    );
  }
}
