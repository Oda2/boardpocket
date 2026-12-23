import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import 'dice_geometry.dart';
import 'dice_painter.dart';

/// A physical-looking 3D die rendered with perspective, lighting and real
/// face layouts (pips on the d6, numbers on polyhedral faces).
///
/// When [isRolling] flips to true it tumbles in 3D. The optional
/// [excitation] listenable (0..1) lets a shake gesture speed up the tumble
/// and add wobble while the phone is being shaken. Once the roll settles it
/// slerps into the orientation showing [value] on the front face.
class AnimatedDie extends StatefulWidget {
  final int sides;
  final int value;

  /// Drives the animation. Typically `provider.isRolling`.
  final bool isRolling;

  /// How long the settle animation lasts. Should match the provider's roll
  /// delay so the result lands as soon as the roll resolves.
  final Duration duration;

  final double size;

  /// Optional 0..1 shake energy that makes the tumble more vigorous.
  final ValueListenable<double>? excitation;

  /// Distinguishes multiple dice of the same type so they do not tumble in
  /// lockstep.
  final int seed;

  const AnimatedDie({
    super.key,
    required this.sides,
    required this.value,
    this.isRolling = false,
    this.duration = const Duration(milliseconds: 350),
    this.size = 72,
    this.excitation,
    this.seed = 0,
  });

  @override
  State<AnimatedDie> createState() => _AnimatedDieState();
}

class _Repaint extends ChangeNotifier {
  void ping() => notifyListeners();
}

class _AnimatedDieState extends State<AnimatedDie>
    with SingleTickerProviderStateMixin {
  late final _Repaint _repaint;
  late final Ticker _ticker;
  final DicePose _pose = DicePose();

  Quat _target = Quat.identity;
  Quat _settleFrom = Quat.identity;
  Quat _rollBase = Quat.identity;
  Offset _settleOffset = Offset.zero;
  double _settleLift = 0;

  double _phase = 0;
  double _energy = 0;
  bool _settling = false;
  double _settleElapsed = 0;
  double _settleDuration = 0.35;
  Duration? _lastTick;

  @override
  void initState() {
    super.initState();
    _repaint = _Repaint();
    _ticker = createTicker(_onTick);
    _target = DiceGeometry.of(widget.sides).restOrientationFor(widget.value);
    _pose.orientation = _target;
    widget.excitation?.addListener(_onEnergy);
    _energy = widget.excitation?.value ?? 0;
    if (widget.isRolling) {
      _startRoll();
    }
  }

  @override
  void didUpdateWidget(AnimatedDie oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.excitation != widget.excitation) {
      oldWidget.excitation?.removeListener(_onEnergy);
      widget.excitation?.addListener(_onEnergy);
      _onEnergy();
    }

    if (widget.isRolling) {
      if (!oldWidget.isRolling || oldWidget.sides != widget.sides) {
        _target = DiceGeometry.of(widget.sides)
            .restOrientationFor(widget.value);
        _startRoll();
      }
      return;
    }

    final nextTarget = DiceGeometry.of(widget.sides)
        .restOrientationFor(widget.value);
    final targetChanged =
        oldWidget.sides != widget.sides ||
        oldWidget.value != widget.value ||
        !_sameQuat(nextTarget, _target);

    if (oldWidget.isRolling && !widget.isRolling) {
      _startSettle(nextTarget, widget.duration);
    } else if (targetChanged && !oldWidget.isRolling) {
      final ms = math.min(260, widget.duration.inMilliseconds);
      _startSettle(nextTarget, Duration(milliseconds: math.max(120, ms)));
    } else if (targetChanged) {
      _target = nextTarget;
    }
  }

  static bool _sameQuat(Quat a, Quat b) => a.dot(b).abs() > 0.999999;

  void _onEnergy() {
    _energy = (widget.excitation?.value ?? 0).clamp(0.0, 1.0);
  }

  void _ensureTicker() {
    if (!_ticker.isActive) {
      _lastTick = null;
      _ticker.start();
    }
  }

  void _startRoll() {
    _settling = false;
    _settleElapsed = 0;
    _phase = 0;
    _rollBase = _pose.orientation;
    _pose.lift = 0.7;
    _ensureTicker();
    _repaint.ping();
  }

  void _startSettle(Quat target, Duration duration) {
    _target = target;
    _settleFrom = _pose.orientation;
    _settleOffset = _pose.offset;
    _settleLift = _pose.lift;
    _settleElapsed = 0;
    _settleDuration = math.max(
      0.016,
      duration.inMicroseconds / Duration.microsecondsPerSecond,
    );
    _settling = true;
    _ensureTicker();
    _repaint.ping();
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == null
        ? 0.0
        : ((elapsed - _lastTick!).inMicroseconds /
                  Duration.microsecondsPerSecond)
              .clamp(0.0, 0.05);
    _lastTick = elapsed;

    if (widget.isRolling) {
      // Shake energy speeds up the tumble and adds sideways jitter.
      _phase += dt * (15.0 + 22.0 * _energy);
      final seed = widget.seed.toDouble();
      final spin =
          Quat.fromAxisAngle(Vec3.unitY, _phase + seed * 0.61) *
          Quat.fromAxisAngle(Vec3.unitX, _phase * 0.73 + seed * 1.27) *
          Quat.fromAxisAngle(Vec3.unitZ, _phase * 0.37 + seed * 0.43);
      _pose.orientation = (spin * _rollBase).normalized();
      final amp = widget.size * (0.022 + 0.055 * _energy);
      _pose.offset = Offset(
        math.sin(_phase * 1.9 + seed) * amp,
        -math.sin(_phase * 2.7 + seed * 1.3).abs() * amp * 0.8,
      );
      _pose.scale = 1 + 0.03 * math.sin(_phase * 2.1);
      _pose.lift = 0.55 + 0.45 * _energy;
      _repaint.ping();
      return;
    }

    if (_settling) {
      _settleElapsed += dt;
      final t = (_settleElapsed / _settleDuration).clamp(0.0, 1.0);
      final eased = Curves.easeOutCubic.transform(t);
      _pose.orientation = Quat.slerp(_settleFrom, _target, eased);
      _pose.offset = Offset.lerp(_settleOffset, Offset.zero, eased)!;
      _pose.lift = _settleLift * (1 - eased);
      // Small landing pulse as the die comes to rest.
      _pose.scale = 1 + 0.035 * math.sin(math.pi * t);
      if (t >= 1) {
        _settling = false;
        _pose.orientation = _target;
        _pose.offset = Offset.zero;
        _pose.scale = 1;
        _pose.lift = 0;
        _repaint.ping();
        _ticker.stop();
        _lastTick = null;
        return;
      }
      _repaint.ping();
      return;
    }

    _ticker.stop();
    _lastTick = null;
  }

  @override
  void dispose() {
    widget.excitation?.removeListener(_onEnergy);
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'd${widget.sides}: ${widget.value}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: DicePainter(
                sides: widget.sides,
                pose: _pose,
                isDark: isDark,
                repaint: _repaint,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            // The 100-sided ball's faces are tiny, so its caption carries
            // the rolled number for readability.
            widget.sides == 100 ? 'd100 · ${widget.value}' : 'd${widget.sides}',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
