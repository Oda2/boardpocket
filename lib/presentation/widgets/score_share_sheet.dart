import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import '../../core/i18n/i18n.dart';
import '../../data/models/game.dart';
import '../../data/models/score_session.dart';
import '../../data/services/match_reel_encoder.dart';
import '../../core/components/images/adaptive_image.dart';
import '../../data/models/mesa_models.dart';
import '../../data/repositories/mesa_repository.dart';
import '../../data/services/match_share_service.dart';
import 'match_share_card.dart';

typedef MatchFrameCapture = Future<Uint8List?> Function(
  RenderRepaintBoundary boundary,
  double ratio,
);

/// Captures a [RepaintBoundary] as PNG bytes.
Future<Uint8List?> captureMatchFramePng(
  RenderRepaintBoundary boundary,
  double pixelRatio,
) async {
  final image = await boundary.toImage(pixelRatio: pixelRatio);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data?.buffer.asUint8List();
}

/// Opens the match result share sheet (9:16 photo + animated reel).
Future<void> showScoreShareSheet(
  BuildContext context, {
  required ScoreSessionDetail detail,
  Game? game,
  Map<String, String?> avatarsById = const {},
  MatchShareGateway? gateway,
  MatchMediaSource? mediaSource,
  MatchReelEncoder? reelEncoder,
  MatchFrameCapture? capture,
  int? reelFrameCount,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.94,
      child: ScoreShareSheet(
        detail: detail,
        game: game,
        avatarsById: avatarsById,
        gateway: gateway,
        mediaSource: mediaSource,
        reelEncoder: reelEncoder,
        capture: capture,
        reelFrameCount: reelFrameCount,
      ),
    ),
  );
}

enum _ShareTab { photo, reel }

class ScoreShareSheet extends StatefulWidget {
  final ScoreSessionDetail detail;
  final Game? game;
  final Map<String, String?> avatarsById;
  final MatchShareGateway? gateway;
  final MatchMediaSource? mediaSource;
  final MatchReelEncoder? reelEncoder;
  final MatchFrameCapture? capture;
  final int? reelFrameCount;

  const ScoreShareSheet({
    super.key,
    required this.detail,
    this.game,
    this.avatarsById = const {},
    this.gateway,
    this.mediaSource,
    this.reelEncoder,
    this.capture,
    this.reelFrameCount,
  });

  @override
  State<ScoreShareSheet> createState() => _ScoreShareSheetState();
}

class _ScoreShareSheetState extends State<ScoreShareSheet>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boundaryKey = GlobalKey();
  late final MatchShareData _data;
  late final AnimationController _reelController;
  MatchMediaLoader? _ownedMediaLoader;
  late final MatchMediaSource _mediaSource;
  MatchMedia _media = const MatchMedia();
  _ShareTab _tab = _ShareTab.photo;
  bool _loadingMedia = true;
  bool _sharing = false;
  double? _manualProgress;
  double? _exportProgress;
  bool _finalizing = false;
  List<MatchPhoto> _tablePhotos = const [];

  MatchShareGateway get _gateway =>
      widget.gateway ?? const SharePlusMatchGateway();

  @override
  void initState() {
    super.initState();
    _data = MatchShareData.fromDetail(
      widget.detail,
      avatarsById: widget.avatarsById,
      game: widget.game,
    );
    _reelController = AnimationController(
      vsync: this,
      duration: MatchReelTimeline.duration,
    );
    _mediaSource =
        widget.mediaSource ?? (_ownedMediaLoader = MatchMediaLoader());
    _loadMedia();
    _loadTablePhotos();
  }

  Future<void> _loadTablePhotos() async {
    try {
      final photos = await MesaRepository().photos(widget.detail.session.id);
      if (mounted) setState(() => _tablePhotos = photos);
    } catch (_) {}
  }

  Future<void> _loadMedia() async {
    try {
      final media = await _mediaSource.load(_data, game: widget.game);
      if (mounted) setState(() => _media = media);
    } catch (_) {
      // Fallback avatars and illustrated cover keep the card complete.
    } finally {
      if (mounted) setState(() => _loadingMedia = false);
    }
  }

  @override
  void dispose() {
    _ownedMediaLoader?.close();
    _reelController.dispose();
    super.dispose();
  }

  void _selectTab(_ShareTab tab) {
    if (_tab == tab || _sharing) return;
    setState(() => _tab = tab);
    if (tab == _ShareTab.reel) {
      _reelController.forward(from: 0);
    } else {
      _reelController.stop();
    }
  }

  void _replay() {
    if (_sharing) return;
    _reelController.forward(from: 0);
  }

  Future<Uint8List?> _capture(double ratio) async {
    final boundary =
        _boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final capture = widget.capture ?? captureMatchFramePng;
    return capture(boundary, ratio);
  }

  Future<void> _share() async {
    if (_sharing) return;
    final l10n = AppLocalizations.of(context);
    final text = _data.shareText(l10n);
    final subject = l10n.scoreShareResult;
    setState(() {
      _sharing = true;
      _exportProgress = null;
      _finalizing = false;
    });
    try {
      if (_tab == _ShareTab.photo) {
        final png = await _capture(3.0);
        if (png == null || png.isEmpty) {
          throw StateError('Card capture failed');
        }
        await _gateway.shareFile(
          bytes: png,
          fileName: 'boardpocket_match.png',
          mimeType: 'image/png',
          text: text,
          subject: subject,
        );
      } else {
        _reelController.stop();
        final total = (widget.reelFrameCount ?? MatchReelTimeline.frameCount)
            .clamp(2, 400);
        final frames = <Uint8List>[];
        for (var i = 0; i < total; i++) {
          final progress = i / (total - 1);
          if (!mounted) throw StateError('Sheet closed');
          setState(() {
            _manualProgress = progress;
            _exportProgress = (i + 1) / total;
          });
          await WidgetsBinding.instance.endOfFrame;
          final png = await _capture(2.0);
          if (png == null || png.isEmpty) {
            throw StateError('Reel frame capture failed');
          }
          frames.add(png);
        }
        if (mounted) {
          setState(() {
            _finalizing = true;
            _exportProgress = null;
          });
        }
        final encoder = widget.reelEncoder ?? const PlatformMatchReelEncoder();
        final output = await encoder.encode(
          pngFrames: frames,
          width: 720,
          height: 1280,
          fps: MatchReelTimeline.fps,
        );
        await _gateway.shareFile(
          bytes: output.bytes,
          fileName: 'boardpocket_match_reel.${output.extension}',
          mimeType: output.mimeType,
          text: text,
          subject: subject,
        );
      }
      if (mounted) {
        setState(() {
          _sharing = false;
          _exportProgress = null;
          _manualProgress = null;
          _finalizing = false;
        });
        Navigator.of(context).pop();
      }
    } catch (_) {
      await _gateway.copyText(text);
      if (!mounted) return;
      setState(() {
        _sharing = false;
        _exportProgress = null;
        _manualProgress = null;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.shareCopiedFallback)));
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isReel = _tab == _ShareTab.reel;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.scoreShareResultTitle,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: l10n.cancel,
                  onPressed: _sharing
                      ? null
                      : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<_ShareTab>(
              key: const ValueKey('score-share-tabs'),
              expandedInsets: EdgeInsets.zero,
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: _ShareTab.photo,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(
                    l10n.scoreShareTabPhoto,
                    key: const ValueKey('score-share-tab-photo'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment(
                  value: _ShareTab.reel,
                  icon: const Icon(Icons.movie_creation_outlined),
                  label: Text(
                    l10n.scoreShareTabVideo,
                    key: const ValueKey('score-share-tab-video'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (value) => _selectTab(value.first),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: RepaintBoundary(
                            key: _boundaryKey,
                            child: SizedBox(
                              width: kMatchShareLogicalSize.width,
                              height: kMatchShareLogicalSize.height,
                              child: isReel
                                  ? AnimatedBuilder(
                                      animation: _reelController,
                                      builder: (context, _) => MatchReelFrame(
                                        data: _data,
                                        media: _media,
                                        progress:
                                            _manualProgress ??
                                            _reelController.value,
                                      ),
                                    )
                                  : Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        MatchShareCard(
                                          data: _data,
                                          media: _media,
                                        ),
                                        if (_tablePhotos.isNotEmpty)
                                          Positioned(
                                            left: 16,
                                            right: 16,
                                            bottom: 16,
                                            child: SizedBox(
                                              height: 72,
                                              child: Row(
                                                key: const ValueKey(
                                                  'share-table-photos',
                                                ),
                                                children: [
                                                  for (final photo
                                                      in _tablePhotos.take(4))
                                                    Expanded(
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              right: 6,
                                                            ),
                                                        child: ClipRRect(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                10,
                                                              ),
                                                          child: AdaptiveImage(
                                                            localPath:
                                                                photo.filePath,
                                                            title: '',
                                                            fit: BoxFit.cover,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                      if (_loadingMedia)
                        const Positioned(
                          top: 10,
                          right: 10,
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      if (isReel && !_sharing)
                        Positioned(
                          bottom: 8,
                          right: 8,
                          child: IconButton.filledTonal(
                            key: const ValueKey('score-share-replay'),
                            tooltip: l10n.scoreReplayRestart,
                            onPressed: _replay,
                            icon: const Icon(Icons.replay_rounded),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (isReel)
              SizedBox(
                height: 24,
                child: AnimatedBuilder(
                  animation: _reelController,
                  builder: (context, _) => Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: _finalizing
                                ? null
                                : _manualProgress ??
                                      _reelController.value.clamp(0.0, 1.0),
                            minHeight: 5,
                          ),
                        ),
                      ),
                      if (_finalizing) ...[
                        const SizedBox(width: 10),
                        Text(
                          l10n.scoreShareFinalizingVideo,
                          key: const ValueKey('score-share-finalizing'),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ] else if (_exportProgress != null) ...[
                        const SizedBox(width: 10),
                        Text(
                          '${(_exportProgress! * 100).round().clamp(0, 100)}%',
                          key: const ValueKey('score-share-export-progress'),
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              const SizedBox(height: 24),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: ValueKey(
                isReel
                    ? 'score-share-video-button'
                    : 'score-share-photo-button',
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _sharing || _loadingMedia ? null : _share,
              icon: _sharing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      isReel
                          ? Icons.movie_creation_outlined
                          : Icons.ios_share_rounded,
                    ),
              label: Text(
                isReel
                    ? (_finalizing
                          ? l10n.scoreShareFinalizingVideo
                          : _exportProgress != null
                          ? l10n.scoreShareGeneratingVideo(
                              (_exportProgress! * 100).round().clamp(0, 100),
                            )
                          : l10n.scoreShareShareVideo)
                    : l10n.scoreShareSharePhoto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
