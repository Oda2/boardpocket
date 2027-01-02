import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Diagonal "EMPRESTADO" ribbon over a game cover, like a sticker
/// on the box. Purely visual; the tap goes to the card underneath.
class LoanRibbon extends StatelessWidget {
  final String label;

  /// 1 on collection cards; larger on the detail cover.
  final double scale;
  const LoanRibbon({super.key, required this.label, this.scale = 1});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ClipRect(
        child: Align(
          alignment: Alignment.topRight,
          child: Transform.translate(
            offset: Offset(28 * scale, 14 * scale),
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                key: const ValueKey('loan-ribbon'),
                width: 130 * scale,
                padding: EdgeInsets.symmetric(vertical: 3 * scale),
                color: const Color(0xFFC05A2E),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10 * scale,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
