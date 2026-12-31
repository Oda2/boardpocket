import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_theme.dart';
import '../../utils/image_paths.dart';
import '../../utils/image_provider.dart';
import '../../../data/services/cover_storage_service.dart';
import '../../../data/services/external_cover_service.dart';

/// Renders a game cover from either a local file path or a remote URL.
///
/// Both are stored in the same `Game.imagePath` field, so the source is
/// detected from the value itself. Use [networkUrl] when you already know the
/// image is remote (for example a search result preview).
class AdaptiveImage extends StatefulWidget {
  final String? localPath;
  final String? networkUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? errorWidget;
  final String? title;

  /// Catalog slug, when known: enables the hosted-cover fallback
  /// (external large cover) ahead of the CDN original.
  final String? catalogSlug;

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
    this.catalogSlug,
  });

  /// Upper bound for the decode size. Past this the memory saved no longer
  /// justifies another resampling pass.
  static const int kMaxDecodeWidth = 2048;

  /// http:// cover links (Wikimedia entries) are blocked as mixed
  /// content on the https Pages site; https works for both hosts.
  static String normalizeCoverUrl(String url) =>
      url.startsWith('http://') ? 'https://${url.substring(7)}' : url;

  /// External large cover (The Board Game Database, resolved by
  /// ExternalCoverService) ahead of the CDN original. Nothing is hosted
  /// by BoardPocket itself.
  /// The one cover URL stored/rendered everywhere: the original
  /// signed URL with https normalization. Never rewrite the geekdo
  /// variant — the signature covers it and the CDN answers 400.
  /// Null/empty stays null.
  static String? canonicalCoverUrl(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    return normalizeCoverUrl(url.trim());
  }

  /// Ordered load candidates for [url]: external large cover when
  /// resolved, then the CDN original. Same order on every surface,
  /// so search and collection show the same art.
  static List<String> coverCandidates(String url, {String? externalUrl}) {
    final normalized = normalizeCoverUrl(url.trim());
    final candidates = <String>[
      if (externalUrl != null && externalUrl.isNotEmpty) externalUrl,
      normalized,
    ];
    return candidates.toSet().toList();
  }

  @override
  State<AdaptiveImage> createState() => _AdaptiveImageState();
}

class _AdaptiveImageState extends State<AdaptiveImage> {
  String? _externalUrl;

  @override
  void initState() {
    super.initState();
    _resolveExternal();
  }

  @override
  void didUpdateWidget(AdaptiveImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.catalogSlug != widget.catalogSlug) {
      _externalUrl = null;
      _resolveExternal();
    }
  }

  void _resolveExternal() {
    final title = widget.title;
    if (title == null || title.isEmpty) return;
    // Legacy games/wishlist items have no catalog slug; derive it
    // from the title so they resolve too instead of staying 64px.
    final slug = (widget.catalogSlug == null || widget.catalogSlug!.isEmpty)
        ? ExternalCoverService.slugify(title)
        : widget.catalogSlug!;
    if (slug.isEmpty) return;
    ExternalCoverService.instance.resolve(slug, title).then((url) {
      if (mounted && url != null) setState(() => _externalUrl = url);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Decode at display size. Without cacheWidth/cacheHeight Flutter decodes
    // the full-resolution bitmap, so a 4000x3000 photo costs ~48 MB of RAM per
    // card - which is what made huge covers choke the collection grid, mostly
    // on the web where there is no native thumbnail cache to lean on.
    //
    // Only fall back to LayoutBuilder when the width is unknown and the
    // source is not an inline data URI. LayoutBuilder cannot report dry
    // layout/intrinsics, and AlertDialog wraps its content in IntrinsicWidth:
    // a built-in avatar (or any explicitly sized image) inside a dialog
    // would otherwise crash the dialog layout. Inline data images need no
    // decode width at all.
    final hasDataUri =
        _dataUriValue(widget.networkUrl) != null ||
        _dataUriValue(widget.localPath) != null;
    final explicitWidth = widget.width;
    if (hasDataUri ||
        (explicitWidth != null &&
            explicitWidth.isFinite &&
            explicitWidth > 0)) {
      return _wrap(_buildImage(context, _decodeWidth(context, null)));
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final target = _decodeWidth(context, constraints);
        return _wrap(_buildImage(context, target));
      },
    );
  }

  /// Largest width the image will actually be painted at, in device pixels.
  int? _decodeWidth(BuildContext context, BoxConstraints? constraints) {
    var logical = widget.width;
    if (logical == null || !logical.isFinite || logical <= 0) {
      final maxWidth = constraints?.maxWidth;
      logical = maxWidth != null && maxWidth.isFinite && maxWidth > 0
          ? maxWidth
          : null;
    }
    if (logical == null) return null;

    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final pixels = (logical * ratio).ceil();
    return pixels > AdaptiveImage.kMaxDecodeWidth
        ? AdaptiveImage.kMaxDecodeWidth
        : pixels;
  }

  Widget _wrap(Widget image) {
    if (widget.borderRadius != null) {
      return ClipRRect(borderRadius: widget.borderRadius!, child: image);
    }
    return image;
  }

  Widget _buildImage(BuildContext context, int? cacheWidth) {
    final dataSource =
        _dataUriValue(widget.networkUrl) ?? _dataUriValue(widget.localPath);
    if (dataSource != null) return _dataImage(dataSource);
    final remote = widget.networkUrl?.isNotEmpty == true
        ? widget.networkUrl!
        : (widget.localPath != null && isRemoteImagePath(widget.localPath!)
              ? widget.localPath!
              : null);

    if (remote != null) {
      return _remoteImage(remote, cacheWidth);
    }

    // P0-05: relative durable images (covers/<file>, avatars/<file>)
    // resolve against the app documents directory.
    if (widget.localPath != null &&
        CoverStorageService.isRelativeImagePath(widget.localPath!)) {
      return FutureBuilder<String?>(
        future: CoverStorageService().resolveRelativeImage(widget.localPath!),
        builder: (context, snapshot) {
          // Null on web (P2-15): relative covers have no file there.
          final resolved = snapshot.data;
          final provider = resolved == null
              ? null
              : resolveImageProvider(resolved);
          if (provider == null) return _buildPlaceholder();
          return Image(
            image: ResizeImage(provider, width: cacheWidth),
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
            errorBuilder: (context, error, stackTrace) => _buildError(),
          );
        },
      );
    }

    final provider = resolveImageProvider(widget.localPath ?? '');
    if (provider != null) {
      return Image(
        image: ResizeImage(provider, width: cacheWidth),
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _buildError(),
      );
    }

    return _buildPlaceholder();
  }

  static String? _dataUriValue(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.startsWith('data:') ? trimmed : null;
  }

  Widget _dataImage(String dataUri) {
    final comma = dataUri.indexOf(',');
    Uint8List? bytes;
    if (comma > 0) {
      try {
        bytes = base64Decode(dataUri.substring(comma + 1));
      } catch (_) {
        bytes = null;
      }
    }
    if (bytes == null || bytes.isEmpty) return _buildPlaceholder();
    return Image.memory(
      bytes,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _buildError(),
    );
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
  /// is the cover that lands in the collection.
  ///
  /// Measured 2026-12-20: geekdo URLs are signed per variant, so
  /// rewriting `__micro` to `__medium`/`__large` returns HTTP 400 for
  /// 20/20 sampled games (Catan included) — the only loadable CDN
  /// cover is the signed 64px micro original. Do not reintroduce
  /// variant rewriting. Quality comes from the hosted fallback
  /// ([hostedCoverUrl], generated by tool/fetch_covers.py), then the
  /// CDN original, then the illustrated initial.
  Widget _remoteImage(String url, int? cacheWidth, {int candidate = 0}) {
    final candidates = AdaptiveImage.coverCandidates(
      url,
      externalUrl: _externalUrl,
    );
    final current = candidates[candidate.clamp(0, candidates.length - 1)];
    return Image.network(
      current,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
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

  Widget _buildLoading(ImageChunkEvent? loadingProgress) {
    return Container(
      width: widget.width,
      height: widget.height,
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
      widget.placeholder ??
      CoverFallback(
        title: widget.title,
        width: widget.width,
        height: widget.height,
      );

  Widget _buildError() =>
      widget.errorWidget ??
      CoverFallback(
        title: widget.title,
        width: widget.width,
        height: widget.height,
      );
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
