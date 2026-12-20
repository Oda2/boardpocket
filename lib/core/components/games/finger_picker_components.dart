import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Touch-circle colors for the finger picker: the same natural inks
/// as the rest of the app (terracotta, sage, mustard, petrol, wine
/// and their tints), never the old neon rainbow on black. Ten
/// entries so a full table still gets distinct fingers.
class FingerPickerPalette {
  const FingerPickerPalette._();

  static const List<Color> colors = [
    AppColors.primary, // terracotta
    AppColors.sageDark, // sage
    AppColors.mustard, // mustard
    AppColors.petrol, // petrol
    AppColors.wine, // wine
    AppColors.primaryLight,
    AppColors.sage,
    Color(0xFF4A7A80), // petrol tint
    Color(0xFF9A5568), // wine tint
    AppColors.primaryDark,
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

  const FingerPointer({
    super.key,
    required this.position,
    required this.color,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: position.dx - 34,
      top: position.dy - 34,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          color: color.withValues(alpha: isSelected ? 0.98 : 0.88),
          shape: BoxShape.circle,
          // Cream ring, like a wooden token on the paper table.
          border: Border.all(color: AppColors.surfaceLight, width: 3),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.40),
              blurRadius: 14,
              spreadRadius: 1,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Center(
          child: Icon(Icons.touch_app, color: AppColors.surfaceLight, size: 26),
        ),
      ),
    );
  }
}

class WinnerDisplay extends StatelessWidget {
  final Color color;
  final Animation<double> animation;

  const WinnerDisplay({
    super.key,
    required this.color,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        return Transform.scale(
          scale: animation.value,
          child: Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.surfaceLight, width: 4),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.45),
                  blurRadius: 30,
                  spreadRadius: 6,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Icon(
              Icons.celebration,
              color: AppColors.surfaceLight,
              size: 60,
            ),
          ),
        );
      },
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
