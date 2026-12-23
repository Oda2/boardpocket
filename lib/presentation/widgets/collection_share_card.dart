import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/services/collection_share_service.dart';

/// Opens the share preview sheet for [games]. [gateway] is injectable
/// for tests; production uses share_plus + clipboard fallback.
Future<void> showCollectionShareSheet(
  BuildContext context,
  List<Game> games, {
  ShareGateway? gateway,
  ShareCoverLoader? coverLoader,
  String? userName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => CollectionShareSheet(
      games: games,
      gateway: gateway,
      coverLoader: coverLoader,
    ),
  );
}

/// Preview of the shareable collection card with the share action.
/// Empty collections get an explanatory state instead of a blank card.
class CollectionShareSheet extends StatefulWidget {
  final List<Game> games;
  final ShareGateway? gateway;
  final ShareCoverLoader? coverLoader;
  final String? userName;

  const CollectionShareSheet({
    super.key,
    required this.games,
    this.gateway,
    this.coverLoader,
    this.userName,
  });

  @override
  State<CollectionShareSheet> createState() => _CollectionShareSheetState();
}

class _CollectionShareSheetState extends State<CollectionShareSheet> {
  final GlobalKey _cardKey = GlobalKey();
  bool _sharing = false;
  Map<String, Uint8List> _coverBytes = const {};
  String? _userName;
  bool _loadingCovers = true;
  late final Future<void> _coversReady;

  /// P2-02: loader owned by this sheet (closed in dispose) unless
  /// one was injected by the caller/test.
  ShareCoverLoader? _ownedLoader;

  @override
  void initState() {
    super.initState();
    _coversReady = _loadCovers();
    _userName = widget.userName;
    if (_userName == null) {
      SettingsRepository()
          .getUserName()
          .then((name) {
            if (mounted && name.isNotEmpty) setState(() => _userName = name);
          })
          .catchError((_) {});
    }
  }

  Future<void> _loadCovers() async {
    final data = CollectionShareData.fromGames(widget.games);
    try {
      final loader =
          widget.coverLoader ?? (_ownedLoader ??= ShareCoverLoader());
      final bytes = await loader.load(data.coverGames);
      if (mounted) setState(() => _coverBytes = bytes);
    } catch (_) {
      // Fallback tiles render without bytes.
    } finally {
      if (mounted) setState(() => _loadingCovers = false);
    }
  }

  ShareGateway get _gateway => widget.gateway ?? const SharePlusGateway();

  @override
  void dispose() {
    _ownedLoader?.close();
    super.dispose();
  }

  Future<void> _share(CollectionShareData data) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final l10n = AppLocalizations.of(context);
    final text = data.shareText(l10n);
    try {
      await _coversReady;
      if (!mounted) return;
      // Covers already painted in the preview (button only enables
      // after loading), so the capture includes them.
      final png = await _captureCardPng();
      if (png == null) throw StateError('Card capture failed');
      await _gateway.sharePng(
        pngBytes: png,
        text: text,
        subject: l10n.shareCollection,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      // Web browsers without file sharing (and any capture failure)
      // land here: copy the caption so the user can still paste it.
      await _gateway.copyText(text);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.shareCopiedFallback)));
      Navigator.of(context).pop();
    }
  }

  Future<Uint8List?> _captureCardPng() async {
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes?.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = CollectionShareData.fromGames(widget.games);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.shareCollection,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            if (data.isEmpty)
              EmptyState(
                illustration: const OwlIllustration(size: 120),
                icon: Icons.share_outlined,
                title: l10n.shareEmptyTitle,
                subtitle: l10n.shareEmptyDesc,
              )
            else ...[
              Center(
                child: RepaintBoundary(
                  key: _cardKey,
                  child: CollectionShareCard(
                    data: data,
                    coverBytes: _coverBytes,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              AppButton(
                key: const ValueKey('share-collection-confirm'),
                label: l10n.shareButton,
                icon: Icons.share_outlined,
                isLoading: _sharing || _loadingCovers,
                onPressed: _loadingCovers ? null : () => _share(data),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The shareable card itself: cream paper, Fraunces title, brand
/// logo, totals and up to six covers — the European game-box look,
/// always in the light palette so the shared PNG reads the same
/// whatever theme the app is in.
class CollectionShareCard extends StatelessWidget {
  final CollectionShareData data;

  /// Preloaded cover bytes by game id, rendered with Image.memory
  /// so they are part of the captured PNG on every platform.
  final Map<String, Uint8List> coverBytes;
  final String? userName;

  const CollectionShareCard({
    super.key,
    required this.data,
    this.coverBytes = const {},
    this.userName,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Theme(
      data: AppTheme.lightTheme,
      child: Container(
        width: 340,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.backgroundLight,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BrandLogo(),
            const SizedBox(height: 16),
            Text(
              (userName == null || userName!.trim().isEmpty)
                  ? l10n.shareCardTitle
                  : l10n.shareCardTitleOf(userName!.trim()),
              style: GoogleFonts.fraunces(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: AppColors.textLight,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 72,
              height: 3,
              decoration: BoxDecoration(
                color: AppColors.mustard,
                borderRadius: BorderRadius.circular(9999),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _Stat(value: data.totalGames, label: l10n.gamesLabel),
                _Stat(value: data.totalPlays, label: l10n.plays),
                _Stat(value: data.totalWins, label: l10n.wins),
              ],
            ),
            if (data.coverGames.isNotEmpty) ...[
              const SizedBox(height: 20),
              _CoverGrid(games: data.coverGames, coverBytes: coverBytes),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final int value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: GoogleFonts.fraunces(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppColors.petrol,
              height: 1.1,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondaryLight,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverGrid extends StatelessWidget {
  final List<Game> games;
  final Map<String, Uint8List> coverBytes;
  const _CoverGrid({required this.games, required this.coverBytes});

  @override
  Widget build(BuildContext context) {
    // Always three columns: a single game gets one compact tile
    // instead of a full-width empty block, and six covers make two
    // tidy rows. Height follows the content, never stretches.
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.68,
      ),
      itemCount: games.length,
      itemBuilder: (context, index) {
        final game = games[index];
        final bytes = coverBytes[game.id];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: bytes != null
                    ? Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                        errorBuilder: (_, _, _) =>
                            CoverFallback(title: game.title),
                      )
                    : CoverFallback(title: game.title),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              game.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 1.15,
                color: AppColors.textLight,
              ),
            ),
          ],
        );
      },
    );
  }
}
