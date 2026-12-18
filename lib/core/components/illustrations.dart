import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

/// Warm paper texture over the scaffold background.
///
/// In the light theme the texture shows at low opacity; in the dark theme
/// it is barely visible so the deep green-brown background stays dominant.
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
                opacity: isDark ? 0.05 : 0.35,
                child: _Base64Illustration(
                  assetPath: 'assets/illustrations/paper_texture.webp.b64',
                  fit: BoxFit.cover,
                  fallback: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
