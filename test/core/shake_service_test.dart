import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/services/shake_service.dart';

void main() {
  group('ShakeDetector', () {
    const detector = ShakeDetector();

    test('computes magnitude of a linear acceleration sample', () {
      const sample = ShakeVector(3, 4, 0);
      expect(sample.magnitude, closeTo(5, 1e-9));
    });

    test('ignores gentle movement below the threshold', () {
      expect(detector.isShake(const ShakeVector(2, 2, 2)), isFalse);
      expect(detector.intensityOf(const ShakeVector(2, 2, 2)), 0);
    });

    test('detects a real shake and scales intensity to 0..1', () {
      expect(detector.isShake(const ShakeVector(15, 0, 0)), isTrue);
      final strong = detector.intensityOf(const ShakeVector(40, 0, 0));
      final mild = detector.intensityOf(const ShakeVector(15, 0, 0));
      expect(mild, inInclusiveRange(0, 1));
      expect(strong, 1);
      expect(mild, lessThan(strong));
    });
  });
}
