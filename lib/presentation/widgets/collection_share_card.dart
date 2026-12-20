import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/services/collection_share_service.dart';

/// Opens the share preview sheet for [games]. [gateway] is injectable
/// for tests; production uses share_plus + clipboard fallback.
Future<void> showCollectionShareSheet(
  BuildContext context,
  List<Game> games, {
  ShareGateway? gateway,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => CollectionShareSheet(games: games, gateway: gateway),
  );
}

/// Preview of the shareable collection card with the share action.
/// Empty collections get an explanatory state instead of a blank card.
class CollectionShareSheet extends StatefulWidget {
  final List<Game> games;
  final ShareGateway? gateway;

  const CollectionShareSheet({super.key, required this.games, this.gateway});

  @override
  State<CollectionShareSheet> createState() => _CollectionShareSheetState();
}

class _CollectionShareSheetState extends State<CollectionShareSheet> {
  final GlobalKey _cardKey = GlobalKey();
  bool _sharing = false;

  ShareGateway get _gateway => widget.gateway ?? const SharePlusGateway();

  Future<void> _share(CollectionShareData data) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final l10n = AppLocalizations.of(context);
    final text = data.shareText(l10n);
    try {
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
                  child: CollectionShareCard(data: data),
                ),
              ),
              const SizedBox(height: 20),
              AppButton(
                key: const ValueKey('share-collection-confirm'),
                label: l10n.shareButton,
                icon: Icons.share_outlined,
                isLoading: _sharing,
                onPressed: () => _share(data),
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

  const CollectionShareCard({super.key, required this.data});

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
              l10n.shareCardTitle,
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
              _CoverGrid(games: data.coverGames),
            ],
            const SizedBox(height: 20),
            Text(
              l10n.shareCardFooter,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondaryLight,
              ),
            ),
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
  const _CoverGrid({required this.games});

  @override
  Widget build(BuildContext context) {
    final columns = games.length >= 3 ? 3 : games.length;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.85,
      ),
      itemCount: games.length,
      itemBuilder: (context, index) {
        final game = games[index];
        return AdaptiveImage(
          localPath: game.imagePath,
          title: game.title,
          catalogSlug: game.catalogSlug,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        );
      },
    );
  }
}
