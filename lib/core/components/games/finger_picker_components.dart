import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

/// Touch-circle colors for the finger picker: the same natural inks
/// as the rest of the app (terracotta, sage, mustard, petrol, wine
/// and their tints), never the old neon rainbow on black. Ten
/// entries so a full table (12+ fingers in the wild) still gets
/// distinct colors; every finger also carries its number badge.
class FingerPickerPalette {
  const FingerPickerPalette._();

  static const List<Color> colors = [
    AppColors.primary, // terracotta
    AppColors.sageDark, // sage
    AppColors.mustard, // mustard
    AppColors.petrol, // petrol
    AppColors.wine, // wine
    Color(0xFF7A4E9E), // violet
    Color(0xFF2E7D6B), // teal green
    Color(0xFFD97B29), // amber
    Color(0xFF3E6FB0), // blue
    Color(0xFFB03A5B), // raspberry
    Color(0xFF6B8E23), // olive
    Color(0xFF8C5A2B), // brown
    Color(0xFF546E7A), // slate
    Color(0xFFAD1457), // magenta
    Color(0xFF00838F), // cyan dark
    Color(0xFF5D4037), // cocoa
  ];

  static Color colorFor(int index) => colors[index % colors.length];
}

class CountdownOverlay extends StatelessWidget {
  final int count;
  final String label;
  final Animation<double> animation;

  const CountdownOverlay({
    super.key,
    required this.count,
    required this.label,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: AnimatedBuilder(
        animation: animation,
        builder: (_, _) => Container(
          width: 180,
          height: 180,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface.withValues(alpha: 0.82),
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.55),
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryDark.withValues(alpha: 0.18),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$count',
                  style: theme.textTheme.displayLarge?.copyWith(
                    fontSize: 72,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FingerPointer extends StatelessWidget {
  final Offset position;
  final Color color;
  final bool isSelected;

  /// 1-based badge so fingers are identifiable even when colors
  /// repeat past the palette size or look alike.
  final int? number;

  /// True when another finger won: this one fades back.
  final bool isDimmed;

  const FingerPointer({
    super.key,
    required this.position,
    required this.color,
    this.isSelected = false,
    this.number,
    this.isDimmed = false,
  });

  @override
  Widget build(BuildContext context) {
    final effective = isDimmed
        ? Color.lerp(color, const Color(0xFF9E958A), 0.75)!
        : color;
    return Positioned(
      left: position.dx - 34,
      top: position.dy - 34,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 350),
        opacity: isDimmed ? 0.28 : 1,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 450),
          curve: Curves.elasticOut,
          scale: isSelected ? 1.55 : 1,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (isSelected) const _WinnerConfetti(),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: effective.withValues(alpha: isSelected ? 1 : 0.88),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? AppColors.mustard
                        : AppColors.surfaceLight,
                    width: isSelected ? 5 : 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: effective.withValues(
                        alpha: isSelected ? 0.65 : 0.40,
                      ),
                      blurRadius: isSelected ? 28 : 14,
                      spreadRadius: isSelected ? 6 : 1,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  isSelected ? Icons.emoji_events : Icons.touch_app,
                  color: AppColors.surfaceLight,
                  size: isSelected ? 32 : 26,
                ),
              ),
              if (number != null)
                Positioned(
                  right: -6,
                  top: -6,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      shape: BoxShape.circle,
                      border: Border.all(color: effective, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$number',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: effective,
                        height: 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Confetti dots radiating around the winning finger.
class _WinnerConfetti extends StatelessWidget {
  const _WinnerConfetti();

  @override
  Widget build(BuildContext context) {
    const dots = [
      AppColors.mustard,
      AppColors.primary,
      AppColors.sageDark,
      AppColors.petrol,
      AppColors.wine,
    ];
    return SizedBox(
      width: 68,
      height: 68,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < 12; i++)
            Positioned(
              left: 34 + 52 * math.cos(i * math.pi / 6) - 4,
              top: 34 + 52 * math.sin(i * math.pi / 6) - 4,
              child: Container(
                width: i.isEven ? 8 : 6,
                height: i.isEven ? 8 : 6,
                decoration: BoxDecoration(
                  color: dots[i % dots.length],
                  shape: i % 3 == 0 ? BoxShape.rectangle : BoxShape.circle,
                  borderRadius: i % 3 == 0 ? BorderRadius.circular(2) : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class FingerPickerHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  /// Localized "Winner!" / "Selecting..." — passed in so this
  /// component never hardcodes English again.
  final String winnerLabel;
  final String selectingLabel;
  final bool isSelecting;
  final bool hasWinner;

  const FingerPickerHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.winnerLabel,
    required this.selectingLabel,
    this.isSelecting = false,
    this.hasWinner = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned(
      top: MediaQuery.of(context).padding.top + 72,
      left: 24,
      right: 24,
      child: Column(
        children: [
          Text(
            title.toUpperCase(),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
              letterSpacing: 4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasWinner
                ? winnerLabel
                : isSelecting
                ? selectingLabel
                : subtitle,
            // Fraunces, like every other screen title in the project.
            style: theme.textTheme.headlineMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class FingerPickerCanvas extends StatelessWidget {
  final Widget child;
  final PointerDownEventListener? onPointerDown;
  final PointerMoveEventListener? onPointerMove;
  final PointerUpEventListener? onPointerUp;
  final PointerCancelEventListener? onPointerCancel;

  const FingerPickerCanvas({
    super.key,
    required this.child,
    this.onPointerDown,
    this.onPointerMove,
    this.onPointerUp,
    this.onPointerCancel,
  });

  @override
  Widget build(BuildContext context) {
    // Transparent: the paper background (texture + ornaments) is
    // painted by PaperBackground behind this canvas, in whichever
    // theme the user picked — no more black void.
    return Listener(
      onPointerDown: onPointerDown,
      onPointerMove: onPointerMove,
      onPointerUp: onPointerUp,
      onPointerCancel: onPointerCancel,
      behavior: HitTestBehavior.opaque,
      child: Stack(children: [child]),
    );
  }
}
