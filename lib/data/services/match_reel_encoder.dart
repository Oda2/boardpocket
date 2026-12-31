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

  const PlatformMatchReelEncoder({
    this.channel = const MethodChannel('boardpocket/video_reel'),
    this.fallback = const GifMatchReelEncoder(),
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
      final result = await channel.invokeMethod<Uint8List>('encodeReel', {
        'frames': pngFrames,
        'width': width,
        'height': height,
        'fps': fps,
      });
      if (result != null && result.isNotEmpty) {
        return MatchReelOutput(
          bytes: result,
          mimeType: 'video/mp4',
          extension: 'mp4',
          isVideo: true,
        );
      }
    } catch (_) {
      // Missing plugin (desktop/web) or native failure: use the GIF.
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
class GifMatchReelEncoder implements MatchReelEncoder {
  const GifMatchReelEncoder();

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
    final delay = (100 / fps.clamp(1, 50)).round().clamp(1, 100);
    final encoder = img.GifEncoder(
      delay: delay,
      repeat: 0,
      quantizerType: img.QuantizerType.octree,
      dither: img.DitherKernel.none,
    );
    var added = 0;
    for (final png in pngFrames) {
      var frame = img.decodePng(png);
      if (frame == null) continue;
      if (frame.width > 360) {
        final targetHeight = (frame.height * 360 / frame.width).round();
        frame = img.copyResize(
          frame,
          width: 360,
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
    return MatchReelOutput(
      bytes: bytes,
      mimeType: 'image/gif',
      extension: 'gif',
      isVideo: false,
    );
  }
}
