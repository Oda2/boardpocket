import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_theme.dart';
import '../../utils/image_paths.dart';
import '../../utils/image_provider.dart';

/// Renders a game cover from either a local file path or a remote URL.
///
/// Both are stored in the same `Game.imagePath` field, so the source is
/// detected from the value itself. Use [networkUrl] when you already know the
/// image is remote (for example a search result preview).
class AdaptiveImage extends StatelessWidget {
  final String? localPath;
  final String? networkUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? errorWidget;
  final String? title;

  const AdaptiveImage({
    super.key,
    this.localPath,
    this.networkUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
    this.title,
  });

  /// Upper bound for the decode size. Past this the memory saved no longer
  /// justifies another resampling pass.
  static const int kMaxDecodeWidth = 2048;

  @override
  Widget build(BuildContext context) {
    // Decode at display size. Without cacheWidth/cacheHeight Flutter decodes
    // the full-resolution bitmap, so a 4000x3000 photo costs ~48 MB of RAM per
    // card - which is what made huge covers choke the collection grid, mostly
    // on the web where there is no native thumbnail cache to lean on.
    return LayoutBuilder(
      builder: (context, constraints) {
        final target = _decodeWidth(context, constraints);
        return _wrap(_buildImage(context, target));
      },
    );
  }

  /// Largest width the image will actually be painted at, in device pixels.
  int? _decodeWidth(BuildContext context, BoxConstraints constraints) {
    var logical = width;
    if (logical == null || !logical.isFinite || logical <= 0) {
      logical = constraints.maxWidth.isFinite && constraints.maxWidth > 0
          ? constraints.maxWidth
          : null;
    }
    if (logical == null) return null;

    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final pixels = (logical * ratio).ceil();
    return pixels > kMaxDecodeWidth ? kMaxDecodeWidth : pixels;
  }

  Widget _wrap(Widget image) {
    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return image;
  }

  Widget _buildImage(BuildContext context, int? cacheWidth) {
    final remote = networkUrl?.isNotEmpty == true
        ? networkUrl!
        : (localPath != null && isRemoteImagePath(localPath!)
              ? localPath!
              : null);

    if (remote != null) {
      return _remoteImage(remote, cacheWidth);
    }

    final provider = resolveImageProvider(localPath ?? '');
    if (provider != null) {
      return Image(
        image: ResizeImage(provider, width: cacheWidth),
        width: width,
        height: height,
        fit: fit,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _buildError(),
      );
    }

    return _buildPlaceholder();
  }

  /// Cover URLs from the catalog point at the BoardGameGeek image CDN
  /// (`cf.geekdo-images.com`) in the tiny `__micro` 64x64 variant.
  /// That CDN sends no CORS headers, so on Flutter web the default
  /// fetch-based loader is blocked by the browser and every cover fell
  /// back to the placeholder (mobile was unaffected). Loading through
  /// an HTML <img> element ([WebHtmlElementStrategy.prefer]) displays
  /// cross-origin images without CORS; on mobile it is a no-op.
  ///
  /// Every surface (catalog search, confirmation, collection, detail)
  /// renders the same [canonicalCoverUrl], so the cover the user picks
  /// is the cover that lands in the collection. Candidates are tried
  /// largest-first (`__large` 1024, then `__medium` 500, then the
  /// original signed URL): the signed geekdo URL sometimes rejects a
  /// rewritten variant, and only then do we fall back — never upscale
  /// the 64px micro variant when a larger one loads.
  Widget _remoteImage(String url, int? cacheWidth, {int candidate = 0}) {
    final candidates = coverCandidates(url);
    final current = candidates[candidate.clamp(0, candidates.length - 1)];
    return Image.network(
      current,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: cacheWidth,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) return child;
        return _buildLoading(null);
      },
      errorBuilder: (context, error, stackTrace) {
        if (candidate + 1 < candidates.length) {
          return _remoteImage(url, cacheWidth, candidate: candidate + 1);
        }
        return _buildError();
      },
    );
  }

  /// http:// cover links (Wikimedia entries) are blocked as mixed
  /// content on the https Pages site; https works for both hosts.
  static String normalizeCoverUrl(String url) =>
      url.startsWith('http://') ? 'https://${url.substring(7)}' : url;

  /// The one cover URL stored/rendered everywhere: geekdo thumbnails
  /// canonicalize to the `__large` variant, other URLs only get the
  /// https normalization. Null/empty stays null.
  static String? canonicalCoverUrl(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final normalized = normalizeCoverUrl(url.trim());
    return _geekdoVariant(normalized, 'large', '1024x1024') ?? normalized;
  }

  /// Ordered load candidates for [url]: large, medium, original.
  static List<String> coverCandidates(String url) {
    final normalized = normalizeCoverUrl(url.trim());
    final candidates = <String>[
      ?_geekdoVariant(normalized, 'large', '1024x1024'),
      ?_geekdoVariant(normalized, 'medium', '500x500'),
      normalized,
    ];
    return candidates.toSet().toList();
  }

  static String? _geekdoVariant(String url, String variant, String size) {
    if (!url.contains('cf.geekdo-images.com')) return null;
    final match = RegExp(
      r'__(micro|small|thumb|medium|large|original|itemrep)/',
    ).firstMatch(url);
    if (match == null) return null;
    var result = url.replaceFirst(match.group(0)!, '__$variant/');
    result = result.replaceFirst(RegExp(r'fit-in/\d+x\d+'), 'fit-in/$size');
    return result == url ? null : result;
  }

  /// Back-compat: `__micro` (64x64) -> `__large` variant, or null when
  /// the URL is not a geekdo thumbnail URL.
  static String? upgradeGeekdoUrl(String url) =>
      _geekdoVariant(normalizeCoverUrl(url), 'large', '1024x1024');

  Widget _buildLoading(ImageChunkEvent? loadingProgress) {
    return Container(
      width: width,
      height: height,
      color: AppColors.primary.withValues(alpha: 0.1),
      child: Center(
        child: CircularProgressIndicator(
          value:
              loadingProgress != null &&
                  loadingProgress.expectedTotalBytes != null
              ? loadingProgress.cumulativeBytesLoaded /
                    loadingProgress.expectedTotalBytes!
              : null,
          strokeWidth: 2,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildPlaceholder() =>
      placeholder ?? CoverFallback(title: title, width: width, height: height);

  Widget _buildError() =>
      errorWidget ?? CoverFallback(title: title, width: width, height: height);
}

/// Illustrated stand-in for a missing/failed cover: the game's initial
/// in Fraunces over a watercolor-wash gradient from the palette,
/// picked deterministically from the title. Never a generic icon.
class CoverFallback extends StatelessWidget {
  final String? title;
  final double? width;
  final double? height;

  const CoverFallback({super.key, this.title, this.width, this.height});

  static const _washes = [
    (AppColors.sage, AppColors.petrol),
    (AppColors.primaryLight, AppColors.wine),
    (AppColors.mustard, AppColors.primary),
    (AppColors.petrol, AppColors.sageDark),
    (AppColors.wine, AppColors.primaryDark),
  ];

  String get _initial {
    final t = (title ?? '').trim();
    if (t.isEmpty) return '?';
    // Skip leading articles/numbers noise: first letter wins.
    for (final rune in t.runes) {
      final ch = String.fromCharCode(rune);
      if (RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(ch)) return ch.toUpperCase();
    }
    return t[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hash = (title ?? '').codeUnits.fold(0, (a, c) => a + c);
    final (from, to) = _washes[hash % _washes.length];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            from.withValues(alpha: isDark ? 0.55 : 0.75),
            to.withValues(alpha: isDark ? 0.65 : 0.9),
          ],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : 96.0;
          return Center(
            child: Text(
              _initial,
              style: GoogleFonts.fraunces(
                fontSize: (size * 0.52).clamp(20, 96),
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.92),
              ),
            ),
          );
        },
      ),
    );
  }
}
