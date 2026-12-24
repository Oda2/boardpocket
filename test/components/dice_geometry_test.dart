import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/components/animations/dice_geometry.dart';

void main() {
  group('DiceGeometry', () {
    const expectedFaces = {4: 4, 6: 6, 8: 8, 10: 10, 12: 12, 20: 20, 100: 100};

    test('builds every die type with the right number of faces', () {
      for (final entry in expectedFaces.entries) {
        final mesh = DiceGeometry.of(entry.key);
        expect(
          mesh.faces.length,
          entry.value,
          reason: 'd${entry.key} should have ${entry.value} faces',
        );
        expect(mesh.faces.map((f) => f.label).toSet().length, entry.value);
      }
    });

    test('has labels from 1..sides on each die', () {
      for (final sides in expectedFaces.keys) {
        final labels = DiceGeometry.of(sides).faces.map((f) => f.label).toSet();
        expect(labels, {for (var i = 1; i <= sides; i++) i});
      }
    });

    test('d6 opposite faces sum to seven', () {
      final mesh = DiceGeometry.of(6);
      for (final face in mesh.faces) {
        final opposite = mesh.faces.firstWhere(
          (f) => f.normal.dot(face.normal) < -0.99,
        );
        expect(face.label + opposite.label, 7);
      }
    });

    test('rest orientation turns the chosen face toward the camera', () {
      for (final sides in expectedFaces.keys) {
        final mesh = DiceGeometry.of(sides);
        final value = sides == 100 ? 73 : (sides ~/ 2) + 1;
        final q = mesh.restOrientationFor(value);
        final face = mesh.faceForValue(value);
        final normal = q.rotate(face.normal);
        expect(normal.z, greaterThan(0.75), reason: 'd$sides face $value');
        final up = q.rotate(face.up);
        expect(up.y, greaterThan(0.5), reason: 'd$sides face $value upright');
      }
    });

    test('slerp keeps unit length and reaches the target', () {
      final a = Quat.identity;
      final b = Quat.fromAxisAngle(const Vec3(0, 1, 0), 1.4);
      expect(Quat.slerp(a, b, 0).dot(a).abs(), closeTo(1, 1e-6));
      expect(Quat.slerp(a, b, 1).dot(b).abs(), closeTo(1, 1e-6));
      final mid = Quat.slerp(a, b, 0.5);
      expect(
        mid.x * mid.x + mid.y * mid.y + mid.z * mid.z + mid.w * mid.w,
        closeTo(1, 1e-6),
      );
    });
  });
}
