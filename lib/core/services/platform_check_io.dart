import 'dart:io';

/// True on the platforms where sensors_plus exposes a live accelerometer and
/// the shake gesture makes sense (Android phones/tablets and iPhone/iPad).
bool get isMobileSensorPlatform => Platform.isAndroid || Platform.isIOS;
