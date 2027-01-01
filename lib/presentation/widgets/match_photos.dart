import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/components/images/adaptive_image.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/mesa_models.dart';
import '../../data/repositories/mesa_repository.dart';
import '../../data/services/platform_files.dart';

/// Table photos for a match. Files are copied into the app
/// documents folder and stay only on this device (web keeps a data
/// URI in local storage); nothing is uploaded.
class MatchPhotos extends StatefulWidget {
  final String sessionId;
  final bool readOnly;
  final MesaRepository? repository;

  /// Injectable picker for tests.
  final Future<XFile?> Function(ImageSource source)? picker;

  /// Injectable documents directory for tests.
  final String? documentsPath;
  const MatchPhotos({
    super.key,
    required this.sessionId,
    this.readOnly = false,
    this.repository,
    this.picker,
    this.documentsPath,
  });

  @override
  State<MatchPhotos> createState() => _MatchPhotosState();
}

class _MatchPhotosState extends State<MatchPhotos> {
  late final MesaRepository _repo = widget.repository ?? MesaRepository();
  List<MatchPhoto> _photos = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final photos = await _repo.photos(widget.sessionId);
      if (!mounted) return;
      setState(() {
        _photos = photos;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _add(ImageSource source) async {
    final picker = widget.picker;
    final picked = picker != null
        ? await picker(source)
        : await ImagePicker().pickImage(
            source: source,
            maxWidth: 1920,
            imageQuality: 88,
          );
    if (picked == null) return;
    final id = MesaRepository.newId('photo');
    String storedPath;
    if (kIsWeb) {
      final bytes = await picked.readAsBytes();
      storedPath = 'data:image/jpeg;base64,${base64Encode(bytes)}';
    } else {
      final docsPath =
          widget.documentsPath ??
          (await getApplicationDocumentsDirectory()).path;
      final ext = picked.path.contains('.')
          ? picked.path.split('.').last
          : 'jpg';
      storedPath = '$docsPath/match_photos/${widget.sessionId}/$id.$ext';
      await copyPlatformFile(picked.path, storedPath);
    }
    await _repo.addPhoto(
      MatchPhoto(
        id: id,
        sessionId: widget.sessionId,
        filePath: storedPath,
        createdAt: DateTime.now(),
      ),
    );
    await _load();
  }

  Future<void> _chooseSource(AppLocalizations l10n) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('match-photo-gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.photosGallery),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
            ListTile(
              key: const ValueKey('match-photo-camera'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.photosCamera),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null) await _add(source);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_loaded) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      key: const ValueKey('match-photos'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l10n.photosTitle, style: theme.textTheme.titleMedium),
            ),
            if (!widget.readOnly)
              TextButton.icon(
                key: const ValueKey('match-photo-add'),
                onPressed: () => _chooseSource(l10n),
                icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                label: Text(l10n.photosAdd),
              ),
          ],
        ),
        Text(
          l10n.photosLocalNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        if (_photos.isEmpty)
          Text(l10n.photosEmpty, style: theme.textTheme.bodyMedium)
        else
          SizedBox(
            height: 104,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final photo = _photos[index];
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 104,
                        height: 104,
                        child: AdaptiveImage(
                          localPath: photo.filePath,
                          title: l10n.photosTitle,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    if (!widget.readOnly)
                      Positioned(
                        top: 2,
                        right: 2,
                        child: IconButton.filledTonal(
                          key: ValueKey('match-photo-delete-${photo.id}'),
                          tooltip: l10n.photosDelete,
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            await _repo.deletePhoto(photo.id);
                            if (!kIsWeb &&
                                !photo.filePath.startsWith('data:')) {
                              await deletePlatformFile(photo.filePath);
                            }
                            await _load();
                          },
                          icon: const Icon(Icons.close_rounded, size: 16),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}
