import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

/// Encoded vertical reel ready to share.
class MatchReelOutput {
  final Uint8List bytes;
  final String mimeType;
  final String extension;
  final bool isVideo;

  const MatchReelOutput({
    required this.bytes,
    required this.mimeType,
    required this.extension,
    required this.isVideo,
  });
}

/// Turns captured vertical PNG frames into a shareable video file.
abstract class MatchReelEncoder {
  Future<MatchReelOutput> encode({
    required List<Uint8List> pngFrames,
    required int width,
    required int height,
    required int fps,
  });
}

/// Uses the native H.264 encoder (MediaCodec / AVAssetWriter) on
/// Android and iOS; falls back to an animated GIF elsewhere (desktop,
/// web or whenever the platform encoder is unavailable).
class PlatformMatchReelEncoder implements MatchReelEncoder {
  final MethodChannel channel;
  final MatchReelEncoder fallback;
  final Duration nativeTimeout;

  const PlatformMatchReelEncoder({
    this.channel = const MethodChannel('boardpocket/video_reel'),
    this.fallback = const GifMatchReelEncoder(),
    this.nativeTimeout = const Duration(seconds: 45),
  });

  @override
  Future<MatchReelOutput> encode({
    required List<Uint8List> pngFrames,
    required int width,
    required int height,
    required int fps,
  }) async {
    if (pngFrames.isEmpty) {
      throw StateError('No frames to encode');
    }
    try {
      final result = await channel
          .invokeMethod<Uint8List>('encodeReel', {
            'frames': pngFrames,
            'width': width,
            'height': height,
            'fps': fps,
          })
          .timeout(nativeTimeout);
      if (result != null && result.isNotEmpty) {
        return MatchReelOutput(
          bytes: result,
          mimeType: 'video/mp4',
          extension: 'mp4',
          isVideo: true,
        );
      }
    } catch (_) {
      // Missing plugin (desktop/web), native failure or timeout: use GIF.
    }
    return fallback.encode(
      pngFrames: pngFrames,
      width: width,
      height: height,
      fps: fps,
    );
  }
}

/// Pure-Dart animated GIF fallback. Keeps the export useful on web
/// and desktop where no MP4 encoder plugin exists.
///
/// Runs the heavy decode/quantize/encode work off the UI isolate on
/// native/desktop and caps the number of frames so long reels do not
/// freeze the app.
class GifMatchReelEncoder implements MatchReelEncoder {
  const GifMatchReelEncoder();

  static const int maxFrames = 24;
  static const int maxWidth = 360;

  @override
  Future<MatchReelOutput> encode({
    required List<Uint8List> pngFrames,
    required int width,
    required int height,
    required int fps,
  }) async {
    if (pngFrames.isEmpty) {
      throw StateError('No frames to encode');
    }
    final bytes = await compute(_encodeGifJob, <String, Object>{
      'frames': pngFrames,
      'fps': fps,
    });
    if (bytes.isEmpty) {
      throw StateError('Could not encode reel frames');
    }
    return MatchReelOutput(
      bytes: bytes,
      mimeType: 'image/gif',
      extension: 'gif',
      isVideo: false,
    );
  }
}

Uint8List _encodeGifJob(Map<String, Object> job) {
  final frames = job['frames'] as List<Uint8List>;
  final fps = (job['fps'] as int?) ?? 15;
  return _encodeGifFrames(frames, fps);
}

Uint8List _encodeGifFrames(List<Uint8List> pngFrames, int fps) {
  if (pngFrames.isEmpty) {
    throw StateError('No frames to encode');
  }
  // Sample down to at most [GifMatchReelEncoder.maxFrames] frames so
  // the pure-Dart quantizer stays fast instead of blocking for minutes.
  final step = (pngFrames.length / GifMatchReelEncoder.maxFrames).ceil().clamp(
    1,
    pngFrames.length,
  );
  final sampled = <Uint8List>[
    for (var i = 0; i < pngFrames.length; i += step) pngFrames[i],
  ];
  if (sampled.isEmpty) sampled.add(pngFrames.last);
  final effectiveFps = (fps / step).clamp(1.0, 50.0);
  final delay = (100 / effectiveFps).round().clamp(2, 100);
  final encoder = img.GifEncoder(
    delay: delay,
    repeat: 0,
    quantizerType: img.QuantizerType.octree,
    dither: img.DitherKernel.none,
  );
  var added = 0;
  for (final png in sampled) {
    var frame = img.decodePng(png);
    if (frame == null) continue;
    if (frame.width > GifMatchReelEncoder.maxWidth) {
      final targetHeight =
          (frame.height * GifMatchReelEncoder.maxWidth / frame.width).round();
      frame = img.copyResize(
        frame,
        width: GifMatchReelEncoder.maxWidth,
        height: targetHeight,
        interpolation: img.Interpolation.average,
      );
    }
    encoder.addFrame(frame);
    added++;
  }
  final bytes = encoder.finish();
  if (added == 0 || bytes == null || bytes.isEmpty) {
    throw StateError('Could not encode reel frames');
  }
  return bytes;
}
