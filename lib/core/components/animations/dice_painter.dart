import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'dice_geometry.dart';

/// Palette for a physical-looking die: tinted body with readable ink.
class DiePalette {
  final Color base;
  final Color ink;
  final bool pips;

  const DiePalette({required this.base, required this.ink, this.pips = false});

  static DiePalette forSides(int sides) {
    switch (sides) {
      case 4:
        return const DiePalette(
          base: Color(0xFFC9643B),
          ink: Color(0xFFFFF5E8),
        );
      case 6:
        return const DiePalette(
          base: Color(0xFFF6EBD4),
          ink: Color(0xFF35271C),
          pips: true,
        );
      case 8:
        return const DiePalette(
          base: Color(0xFF6F9470),
          ink: Color(0xFFFFF7E8),
        );
      case 10:
        return const DiePalette(
          base: Color(0xFF2F6268),
          ink: Color(0xFFFFF5E8),
        );
      case 12:
        return const DiePalette(
          base: Color(0xFFD8A84A),
          ink: Color(0xFF3B2A12),
        );
      case 20:
        return const DiePalette(
          base: Color(0xFF854257),
          ink: Color(0xFFFFF5E8),
        );
      case 100:
        return const DiePalette(
          base: Color(0xFF5C4E70),
          ink: Color(0xFFFFF5E8),
        );
      default:
        return const DiePalette(
          base: Color(0xFFF6EBD4),
          ink: Color(0xFF35271C),
        );
    }
  }
}

/// Mutable pose read by [DicePainter]. The widget mutates these fields on
/// every tick and pings the painter's repaint listenable, avoiding a widget
/// rebuild per frame.
class DicePose {
  Quat orientation;
  Offset offset;
  double scale;

  /// 0 = resting on the table, 1 = fully lifted while tumbling.
  double lift;

  DicePose({
    this.orientation = Quat.identity,
    this.offset = Offset.zero,
    this.scale = 1,
    this.lift = 0,
  });
}

const Map<int, List<List<int>>> _pipGrids = {
  1: [
    [0, 0],
  ],
  2: [
    [-1, 1],
    [1, -1],
  ],
  3: [
    [-1, 1],
    [0, 0],
    [1, -1],
  ],
  4: [
    [-1, 1],
    [1, 1],
    [-1, -1],
    [1, -1],
  ],
  5: [
    [-1, 1],
    [1, 1],
    [0, 0],
    [-1, -1],
    [1, -1],
  ],
  6: [
    [-1, 1],
    [-1, 0],
    [-1, -1],
    [1, 1],
    [1, 0],
    [1, -1],
  ],
};

final Map<String, TextPainter> _labelCache = {};

TextPainter _labelPainter(int sides, int label) {
  final key = '$sides:$label';
  return _labelCache.putIfAbsent(key, () {
    final ink = DiePalette.forSides(sides).ink;
    final tp = TextPainter(
      text: TextSpan(
        text: '$label',
        style: TextStyle(
          fontSize: 1,
          height: 1,
          fontWeight: FontWeight.w800,
          color: ink,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    return tp;
  });
}

/// Custom painter that projects a real 3D die mesh with perspective,
/// backface culling, per-facet lighting, pips on the d6 and face numbers
/// on the polyhedral dice.
class DicePainter extends CustomPainter {
  final int sides;
  final DicePose pose;
  final bool isDark;

  DicePainter({
    required this.sides,
    required this.pose,
    required this.isDark,
    required Listenable repaint,
  }) : super(repaint: repaint);

  static const double _cameraZ = 4.5;
  static const double _focal = 3.5;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final width = math.min(size.width, size.height);
    final mesh = DiceGeometry.of(sides);
    final palette = DiePalette.forSides(sides);
    final q = pose.orientation;

    final center = Offset(size.width / 2, size.height * 0.46) + pose.offset;
    final k = width * 0.42 * pose.scale;

    double factorFor(double z) => _focal / (_cameraZ - z);
    Offset project(Vec3 p, double z) {
      final f = factorFor(z);
      return Offset(center.dx + p.x * f * k, center.dy - p.y * f * k);
    }

    // Soft contact shadow on the table.
    final lift = pose.lift.clamp(0.0, 1.0);
    final shadowWidth = width * (0.34 - 0.08 * lift) * pose.scale;
    final shadowCenter = Offset(
      size.width / 2 + pose.offset.dx * 0.45,
      size.height * 0.87,
    );
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.30 - 0.17 * lift)
      ..maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        width * (0.045 + 0.02 * lift),
      );
    canvas.drawOval(
      Rect.fromCenter(
        center: shadowCenter,
        width: shadowWidth * 2,
        height: shadowWidth * 0.68,
      ),
      shadowPaint,
    );

    // Rotate and project every vertex once.
    final rotated = <Vec3>[];
    final depths = <double>[];
    final projected = <Offset>[];
    for (final v in mesh.vertices) {
      final r = q.rotate(v);
      rotated.add(r);
      depths.add(r.z);
      projected.add(project(r, r.z));
    }

    final lightDir = const Vec3(-0.35, 0.68, 0.80).normalized();

    // Visible faces sorted back-to-front.
    final visible = <_VisibleFace>[];
    for (final face in mesh.faces) {
      final normal = q.rotate(face.normal);
      if (normal.z <= 0.015) continue;
      var zSum = 0.0;
      for (final i in face.vertexIndices) {
        zSum += depths[i];
      }
      visible.add(
        _VisibleFace(
          face: face,
          normal: normal,
          depth: zSum / face.vertexIndices.length,
        ),
      );
    }
    visible.sort((a, b) => a.depth.compareTo(b.depth));

    for (final item in visible) {
      final face = item.face;
      final path = Path();
      for (var i = 0; i < face.vertexIndices.length; i++) {
        final p = projected[face.vertexIndices[i]];
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();

      final light = item.normal.dot(lightDir).clamp(0.0, 1.0);
      final brightness = 0.50 + 0.50 * light;
      final tone = Color.lerp(
        Color.lerp(palette.base, Colors.black, 0.48),
        Color.lerp(palette.base, Colors.white, 0.16),
        brightness,
      )!;

      final bounds = path.getBounds();
      if (bounds.isEmpty) continue;
      final fill = Paint()
        ..shader = ui.Gradient.linear(bounds.topLeft, bounds.bottomRight, [
          Color.lerp(tone, Colors.white, 0.10)!,
          Color.lerp(tone, Colors.black, 0.10)!,
        ]);
      canvas.drawPath(path, fill);

      // Facet edge: a crisp, slightly darker bevel.
      final edgePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = math.max(1.0, width * 0.012)
        ..color = Color.lerp(
          palette.base,
          Colors.black,
          0.55,
        )!.withValues(alpha: 0.72);
      canvas.drawPath(path, edgePaint);

      if (item.normal.z < 0.12) continue;
      if (palette.pips) {
        _paintPips(
          canvas: canvas,
          mesh: mesh,
          face: face,
          q: q,
          palette: palette,
          project: project,
          k: k,
        );
      } else {
        _paintNumber(
          canvas: canvas,
          sides: sides,
          face: face,
          q: q,
          project: project,
          center: center,
        );
      }
    }
  }

  void _paintPips({
    required Canvas canvas,
    required DieMesh mesh,
    required DieFace face,
    required Quat q,
    required DiePalette palette,
    required Offset Function(Vec3 p, double z) project,
    required double k,
  }) {
    final grid = _pipGrids[face.label] ?? const [];
    final spacing = face.inradius * 0.50;
    final pipRadius = face.inradius * 0.145;
    final pipPaint = Paint()..color = palette.ink.withValues(alpha: 0.94);
    for (final cell in grid) {
      final point =
          face.center +
          face.right * (cell[0] * spacing) +
          face.up * (cell[1] * spacing);
      final r = q.rotate(point);
      final p = project(r, r.z);
      final radius = pipRadius * (_focal / (_cameraZ - r.z)) * k;
      canvas.drawCircle(p, radius, pipPaint);
    }
  }

  void _paintNumber({
    required Canvas canvas,
    required int sides,
    required DieFace face,
    required Quat q,
    required Offset Function(Vec3 p, double z) project,
    required Offset center,
  }) {
    final centerRot = q.rotate(face.center);
    final c2 = project(centerRot, centerRot.z);

    final rPoint = centerRot + q.rotate(face.right) * face.inradius;
    final uPoint = centerRot + q.rotate(face.up) * face.inradius;
    final r2 = project(rPoint, rPoint.z) - c2;
    final u2 = project(uPoint, uPoint.z) - c2;

    // Skip labels on faces squeezed to a sliver by perspective.
    if (r2.distance < 0.5 || u2.distance < 0.5) return;

    final tp = _labelPainter(sides, face.label);
    // Fit the label inside the face: the face inradius is one local unit.
    final maxWidth = 1.55;
    final maxHeight = 1.35;
    final fitWidth = maxWidth / math.max(tp.width, 0.01);
    final fitHeight = maxHeight / math.max(tp.height, 0.01);
    final fontLocal = math.min(0.95, math.min(fitWidth, fitHeight));

    final transform = Matrix4.identity()
      ..setEntry(0, 0, r2.dx)
      ..setEntry(1, 0, r2.dy)
      ..setEntry(0, 1, -u2.dx)
      ..setEntry(1, 1, -u2.dy)
      ..setEntry(0, 3, c2.dx)
      ..setEntry(1, 3, c2.dy);

    canvas.save();
    canvas.transform(transform.storage);
    canvas.scale(fontLocal);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DicePainter oldDelegate) {
    return oldDelegate.sides != sides ||
        oldDelegate.isDark != isDark ||
        oldDelegate.pose != pose;
  }
}

class _VisibleFace {
  final DieFace face;
  final Vec3 normal;
  final double depth;

  const _VisibleFace({
    required this.face,
    required this.normal,
    required this.depth,
  });
}
