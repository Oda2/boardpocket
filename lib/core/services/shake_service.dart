import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

import 'platform_check.dart';

/// Linear acceleration sample (gravity removed) in m/s².
class ShakeVector {
  final double x;
  final double y;
  final double z;

  const ShakeVector(this.x, this.y, this.z);

  double get magnitude => math.sqrt(x * x + y * y + z * z);
}

/// Pure gesture tuning shared by the shake-to-roll screen and its tests.
class ShakeDetector {
  /// Linear acceleration needed to count as an intentional shake (~1.2 g).
  final double threshold;

  /// How long the device must stay quiet before the dice are released.
  final Duration quietPeriod;

  const ShakeDetector({
    this.threshold = 12.0,
    this.quietPeriod = const Duration(milliseconds: 380),
  });

  bool isShake(ShakeVector sample) => sample.magnitude >= threshold;

  /// Normalizes a sample to 0..1 for the tumble animation.
  double intensityOf(ShakeVector sample) {
    const fullScale = 28.0;
    return ((sample.magnitude - threshold) / (fullScale - threshold)).clamp(
      0.0,
      1.0,
    );
  }
}

/// Source of acceleration samples. Abstracted so the screen can be tested
/// with a fake stream and desktop/web builds never touch the plugin.
abstract class ShakeSource {
  bool get isSupported;
  Stream<ShakeVector> get events;
}

class DeviceShakeSource implements ShakeSource {
  const DeviceShakeSource();

  @override
  bool get isSupported => isMobileSensorPlatform;

  @override
  Stream<ShakeVector> get events =>
      userAccelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
          .map((e) => ShakeVector(e.x, e.y, e.z));
}
