import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Complexity/weight on the 0–5 scale (1.1, 2.7, …) as a vertical
/// bar: the fill rises from the bottom like a thermometer, so a
/// light game reads short and a heavy one tall — the same concept
/// as the weight number shown on the detail/cards.
class ComplexityBar extends StatelessWidget {
  final double value;
  final double height;
  final double width;

  const ComplexityBar({
    super.key,
    required this.value,
    this.height = 28,
    this.width = 10,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fraction = (value.clamp(0, 5) / 5).toDouble();
    return Container(
      key: const ValueKey('complexity-bar'),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(width / 2),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          heightFactor: fraction == 0 ? 0.04 : fraction,
          widthFactor: 1,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.mustard,
              borderRadius: BorderRadius.circular(width / 2),
            ),
          ),
        ),
      ),
    );
  }
}

/// Editable vertical bar for complexity 0–5 in 0.1 steps: tap or
/// drag along the track. Replaces the 1–5 stars, which truncated
/// weights like 1.1 to a single star.
class ComplexityBarInput extends StatelessWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final String valueLabel;

  const ComplexityBarInput({
    super.key,
    required this.value,
    required this.onChanged,
    required this.valueLabel,
  });

  static const double _trackHeight = 180;

  void _update(Offset local) {
    final fraction = 1 - (local.dy / _trackHeight).clamp(0.0, 1.0);
    final stepped = (fraction * 50).round() / 10;
    if (stepped != value) onChanged(stepped.clamp(0, 5).toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      key: const ValueKey('complexity-bar-input'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final tick in [5, 4, 3, 2, 1, 0])
              SizedBox(
                height: _trackHeight / 5,
                child: Center(
                  child: Text(
                    '$tick',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 12),
        Semantics(
          slider: true,
          value: value.toStringAsFixed(1),
          increasedValue: (value + 0.1).clamp(0, 5).toStringAsFixed(1),
          decreasedValue: (value - 0.1).clamp(0, 5).toStringAsFixed(1),
          onIncrease: () =>
              onChanged(((value * 10).round() + 1).clamp(0, 50) / 10),
          onDecrease: () =>
              onChanged(((value * 10).round() - 1).clamp(0, 50) / 10),
          child: GestureDetector(
            key: const ValueKey('complexity-bar-track'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _update(details.localPosition),
            onVerticalDragUpdate: (details) => _update(details.localPosition),
            child: SizedBox(
              width: 56,
              height: _trackHeight,
              child: Center(
                child: ComplexityBar(
                  value: value,
                  height: _trackHeight,
                  width: 22,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value.toStringAsFixed(1),
                key: const ValueKey('complexity-bar-value'),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              Text(
                valueLabel,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
