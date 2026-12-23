import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Watercolor illustrations for the "European game box" identity.
///
/// Workaround: the illustrations ship as base64 text files
/// (`assets/illustrations/<name>.webp.b64`) because the tooling used to
/// publish this change could only send UTF-8 files to GitHub, not binary
/// assets. When possible, replace the `.b64` files with the original
/// `.webp` binaries and load them with [Image.asset] directly; the public
/// widgets below can keep the same API.
/// Loads and caches the base64 illustration assets.
///
/// Public (instead of private) so tests can cover decode/cache/error paths.
class IllustrationLoader {
  static final Map<String, Future<Uint8List?>> _cache = {};

  @visibleForTesting
  static void clearCache() => _cache.clear();

  static Future<Uint8List?> load(String assetPath) {
    return _cache.putIfAbsent(assetPath, () async {
      try {
        final encoded = await rootBundle.loadString(assetPath);
        return base64Decode(encoded.replaceAll(RegExp(r'\s'), ''));
      } catch (e) {
        debugPrint('Illustration failed to load ($assetPath): $e');
        return null;
      }
    });
  }
}

class _Base64Illustration extends StatelessWidget {
  final String assetPath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget fallback;

  const _Base64Illustration({
    required this.assetPath,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    required this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: IllustrationLoader.load(assetPath),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return fallback;
        return Image.memory(
          bytes,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, _, _) => fallback,
        );
      },
    );
  }
}

/// Owl reading a rulebook — used in empty states.
class OwlIllustration extends StatelessWidget {
  final double size;

  const OwlIllustration({super.key, this.size = 180});

  @override
  Widget build(BuildContext context) {
    return _Base64Illustration(
      assetPath: 'assets/illustrations/owl_empty_state.webp.b64',
      width: size,
      height: size,
      fallback: SizedBox(
        width: size,
        height: size,
        child: Icon(
          Icons.menu_book_outlined,
          size: size * 0.5,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Row of watercolor meeples — decorative banner, rounded corners.
class MeeplesBanner extends StatelessWidget {
  final double height;

  const MeeplesBanner({super.key, this.height = 96});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: _Base64Illustration(
        assetPath: 'assets/illustrations/meeples_banner.webp.b64',
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        fallback: SizedBox(height: height),
      ),
    );
  }
}

/// Warm paper background, like the approved mockup: visible paper
/// texture, an aged vignette and discreet hand-drawn ornaments (leaf
/// sprigs, dice, meeples, a dotted arc) hugging the edges so the
/// content stays clean. Used by every screen, light and dark; the
/// ornaments only deepen in alpha in the dark theme.
class PaperBackground extends StatelessWidget {
  final Widget child;

  const PaperBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                // The print read as flat cream: the texture needs to
                // actually show, like the mockup's aged paper.
                opacity: isDark ? 0.10 : 0.50,
                child: _Base64Illustration(
                  assetPath: 'assets/illustrations/paper_texture.webp.b64',
                  fit: BoxFit.cover,
                  fallback: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          // Vignette: edges deepen like the mockup's aged paper frame.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 1.15,
                    colors: [
                      Colors.transparent,
                      (isDark ? Colors.black : AppColors.primaryDark)
                          .withValues(alpha: isDark ? 0.28 : 0.12),
                    ],
                    stops: const [0.70, 1.0],
                  ),
                ),
              ),
            ),
          ),
          // Leaf sprigs, dice and meeples along the edges.
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: PaperOrnamentsPainter(isDark: isDark),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Edge ornaments for [PaperBackground], drawn (not assets) so they
/// follow the palette in both themes and never need new binaries.
/// Everything sits in the outer margins at low alpha: decoration,
/// never competition with cards or text.
class PaperOrnamentsPainter extends CustomPainter {
  final bool isDark;

  const PaperOrnamentsPainter({required this.isDark});

  /// Base ornament alpha; individual pieces vary around it.
  double get _alpha => isDark ? 0.14 : 0.20;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    _speckles(canvas, size);
    _dottedArc(canvas, size);
    final sprigLength = math.min(190.0, size.height * 0.26);
    // Top-right sprig hanging in, like the mockup's owl corner foliage.
    _sprig(
      canvas,
      Offset(size.width + 8, -14),
      angle: math.pi * 0.72,
      length: sprigLength,
    );
    // Left edge, mid-height, reaching in and down.
    _sprig(
      canvas,
      Offset(-12, size.height * 0.42),
      angle: math.pi * 0.30,
      length: sprigLength * 0.72,
    );
    // Bottom-left sprig growing up beside the die and meeple.
    _sprig(
      canvas,
      Offset(-10, size.height + 10),
      angle: -math.pi * 0.38,
      length: sprigLength * 0.85,
    );
    // Right edge, upper third, echoing the top-right foliage.
    _sprig(
      canvas,
      Offset(size.width + 10, size.height * 0.30),
      angle: math.pi * 0.78,
      length: sprigLength * 0.58,
    );
    // Bottom edge: die + meeple, the mockup's tabletop corner.
    _die(
      canvas,
      Offset(40, size.height - 54),
      size: 42,
      rotation: -0.16,
      pips: 5,
    );
    _meeple(
      canvas,
      Offset(94, size.height - 50),
      size: 48,
      color: AppColors.primary,
    );
    // Right edge echoes, smaller so the eye rests on the content.
    _meeple(
      canvas,
      Offset(size.width - 30, size.height * 0.66),
      size: 40,
      color: AppColors.sageDark,
    );
    _die(
      canvas,
      Offset(size.width - 34, size.height - 64),
      size: 34,
      rotation: 0.22,
      pips: 3,
    );
  }

  /// Sparse paper grain: deterministic so it never shimmers between
  /// frames or repaints.
  void _speckles(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (isDark ? AppColors.mustard : AppColors.primaryDark).withValues(
        alpha: isDark ? 0.05 : 0.06,
      );
    var seed = 0x2F6E2B1;
    double next() {
      seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
      return seed / 0x7FFFFFFF;
    }

    for (var i = 0; i < 110; i++) {
      final center = Offset(next() * size.width, next() * size.height);
      canvas.drawCircle(center, 0.6 + next() * 0.9, paint);
    }
  }

  /// Dotted arc sweeping from the top-right, as in the mockup.
  void _dottedArc(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.80, -size.height * 0.04);
    final radius = size.width * 0.36;
    final paint = Paint()
      ..color = AppColors.mustard.withValues(alpha: isDark ? 0.22 : 0.32);
    for (var i = 0; i <= 14; i++) {
      final angle = 0.45 + i * 0.085;
      final dot =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      canvas.drawCircle(dot, 2.0, paint);
    }
  }

  /// A curved stem with alternating leaves, drawn from [origin] along
  /// [angle] (radians, 0 = pointing right, positive = clockwise).
  void _sprig(
    Canvas canvas,
    Offset origin, {
    required double angle,
    required double length,
  }) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.rotate(angle);
    final stem = Paint()
      ..color = AppColors.sageDark.withValues(alpha: _alpha + 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final bend = length * 0.16;
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(length * 0.5, bend, length, bend * 0.4),
      stem,
    );
    const leafColors = [
      AppColors.sageDark,
      AppColors.sage,
      AppColors.mustard,
      AppColors.primaryLight,
    ];
    for (var i = 0; i < 6; i++) {
      final t = 0.16 + i * 0.15;
      // Point on the stem's quadratic curve.
      final x = length * t;
      final y = 2 * (1 - t) * t * bend + t * t * bend * 0.4;
      final leafLength = length * (0.30 - i * 0.028);
      _leaf(
        canvas,
        Offset(x, y),
        angle: i.isEven ? -0.72 : 0.72,
        length: leafLength,
        color: leafColors[i % leafColors.length],
      );
    }
    canvas.restore();
  }

  void _leaf(
    Canvas canvas,
    Offset origin, {
    required double angle,
    required double length,
    required Color color,
  }) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.rotate(angle);
    final width = length * 0.36;
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(length * 0.38, -width, length, 0)
      ..quadraticBezierTo(length * 0.38, width, 0, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: _alpha));
    canvas.drawLine(
      Offset.zero,
      Offset(length * 0.92, 0),
      Paint()
        ..color = color.withValues(alpha: _alpha + 0.10)
        ..strokeWidth = 1.2,
    );
    canvas.restore();
  }

  void _die(
    Canvas canvas,
    Offset center, {
    required double size,
    required double rotation,
    required int pips,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size,
      height: size,
    );
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(size * 0.22));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = AppColors.surfaceLight.withValues(
          alpha: isDark ? 0.05 : 0.35,
        ),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = AppColors.primary.withValues(alpha: _alpha + 0.10)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    final pipPaint = Paint()
      ..color = AppColors.primary.withValues(alpha: _alpha + 0.12);
    final o = size * 0.26;
    final spots = switch (pips) {
      3 => [Offset(-o, -o), Offset.zero, Offset(o, o)],
      _ => [
        Offset(-o, -o),
        Offset(o, -o),
        Offset.zero,
        Offset(-o, o),
        Offset(o, o),
      ],
    };
    for (final spot in spots) {
      canvas.drawCircle(spot, size * 0.075, pipPaint);
    }
    canvas.restore();
  }

  void _meeple(
    Canvas canvas,
    Offset center, {
    required double size,
    required Color color,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(size);
    final paint = Paint()..color = color.withValues(alpha: _alpha + 0.04);
    canvas.drawCircle(const Offset(0, -0.34), 0.20, paint);
    final body = Path()
      ..moveTo(-0.45, 0.02)
      ..quadraticBezierTo(-0.46, -0.14, -0.30, -0.16)
      ..lineTo(-0.16, -0.18)
      ..quadraticBezierTo(-0.14, 0.10, -0.20, 0.44)
      ..lineTo(-0.05, 0.44)
      ..lineTo(0, 0.18)
      ..lineTo(0.05, 0.44)
      ..lineTo(0.20, 0.44)
      ..quadraticBezierTo(0.14, 0.10, 0.16, -0.18)
      ..lineTo(0.30, -0.16)
      ..quadraticBezierTo(0.46, -0.14, 0.45, 0.02)
      ..quadraticBezierTo(0.44, 0.14, 0.28, 0.12)
      ..lineTo(0.18, 0.10)
      ..lineTo(-0.18, 0.10)
      ..quadraticBezierTo(-0.44, 0.14, -0.45, 0.02)
      ..close();
    canvas.drawPath(body, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperOrnamentsPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Owl perched in the top-right corner, edges feathered with a radial
/// mask so the square illustration melts into the paper (no visible
/// box edge like the empty-state print showed).
class OwlCorner extends StatelessWidget {
  final double size;
  const OwlCorner({super.key, this.size = 118});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ShaderMask(
        shaderCallback: (rect) => const RadialGradient(
          center: Alignment(0.25, -0.1),
          radius: 0.95,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0.0, 0.62, 1.0],
        ).createShader(rect),
        blendMode: BlendMode.dstIn,
        child: OwlIllustration(size: size),
      ),
    );
  }
}
