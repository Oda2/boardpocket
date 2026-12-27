import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';

/// Gold, silver and bronze crown used to highlight the top three
/// places in the Score Keeper. Placed over the person's avatar.
class RankingCrown extends StatelessWidget {
  final int placement;
  final double size;

  const RankingCrown({super.key, required this.placement, this.size = 22});

  static const Color gold = Color(0xFFD4A017);
  static const Color silver = Color(0xFF9AA5B1);
  static const Color bronze = Color(0xFFB87333);

  static Color? colorFor(int placement) => switch (placement) {
    1 => gold,
    2 => silver,
    3 => bronze,
    _ => null,
  };

  static Color foregroundFor(int placement) => switch (placement) {
    1 => const Color(0xFF3B2B00),
    2 => const Color(0xFF1F2937),
    3 => Colors.white,
    _ => Colors.white,
  };

  static bool supports(int placement) => placement >= 1 && placement <= 3;

  @override
  Widget build(BuildContext context) {
    final color = colorFor(placement);
    if (color == null) return const SizedBox.shrink();
    final label = AppLocalizations.of(context).rankLabel(placement - 1);
    return Semantics(
      label: label,
      child: Tooltip(
        message: label,
        child: Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(size * 0.18),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).colorScheme.surface,
            border: Border.all(color: color, width: 1.5),
          ),
          child: CustomPaint(painter: _CrownPainter(color)),
        ),
      ),
    );
  }
}

class _CrownPainter extends CustomPainter {
  final Color color;

  const _CrownPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final crown = Path()
      ..moveTo(w * 0.14, h * 0.72)
      ..lineTo(w * 0.06, h * 0.24)
      ..lineTo(w * 0.34, h * 0.48)
      ..lineTo(w * 0.50, h * 0.10)
      ..lineTo(w * 0.66, h * 0.48)
      ..lineTo(w * 0.94, h * 0.24)
      ..lineTo(w * 0.86, h * 0.72)
      ..close();
    canvas.drawPath(crown, paint);

    final band = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.14, h * 0.78, w * 0.72, h * 0.16),
      Radius.circular(w * 0.05),
    );
    canvas.drawRRect(band, paint);
  }

  @override
  bool shouldRepaint(_CrownPainter oldDelegate) => oldDelegate.color != color;
}

/// Circular placement badge. Top three places use the medal colors;
/// everyone else keeps the theme's primary badge.
class PlacementBadge extends StatelessWidget {
  final int placement;
  final double size;

  const PlacementBadge({super.key, required this.placement, this.size = 28});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final medal = RankingCrown.colorFor(placement);
    final background = medal ?? scheme.primary;
    final foreground = medal != null
        ? RankingCrown.foregroundFor(placement)
        : scheme.onPrimary;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Text(
        '$placement',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}
