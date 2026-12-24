import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'images/adaptive_image.dart';

/// Circular profile avatar: photo when one is set, initial otherwise.
///
/// P1-28: no `dart:io`/`Image.file` here — that crashed at runtime on
/// web. [AdaptiveImage] resolves local paths through the platform
/// image provider (file on native, placeholder on web) and remote
/// URLs through the network, falling back to the initial on error.
class ProfileAvatar extends StatelessWidget {
  final String? name;
  final VoidCallback? onTap;
  final double size;
  final String? imagePath;
  final String? imageUrl;

  const ProfileAvatar({
    super.key,
    this.name,
    this.onTap,
    this.size = 40,
    this.imagePath,
    this.imageUrl,
  });

  String get _initial {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return 'U';
    // First rune, not substring(0, 1): a name starting with an emoji
    // or other surrogate pair must not render a broken half-character.
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final label = name?.trim();
    return Semantics(
      container: true,
      label: (label == null || label.isEmpty) ? null : label,
      button: onTap != null,
      onTap: onTap,
      child: ExcludeSemantics(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(size / 2),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.2),
                width: 2,
              ),
            ),
            child: _buildContent(),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    final local = imagePath?.trim();
    final remote = imageUrl?.trim();
    final hasImage =
        (local != null && local.isNotEmpty) ||
        (remote != null && remote.isNotEmpty);
    if (!hasImage) return _buildInitial();

    final inner = size > 4 ? size - 4 : size;
    return ClipRRect(
      borderRadius: BorderRadius.circular(inner / 2),
      // Initial underneath: the avatar is never blank while the photo
      // loads, and a missing/unreadable file (or a local path on web)
      // simply leaves the initial showing.
      child: Stack(
        fit: StackFit.expand,
        children: [
          _buildInitial(),
          AdaptiveImage(
            localPath: (local == null || local.isEmpty) ? null : local,
            networkUrl: (remote == null || remote.isEmpty) ? null : remote,
            width: inner,
            height: inner,
            fit: BoxFit.cover,
            // No title: AdaptiveImage would otherwise try to resolve a
            // hosted game cover for the person's name.
            placeholder: const SizedBox.expand(),
            errorWidget: const SizedBox.expand(),
          ),
        ],
      ),
    );
  }

  Widget _buildInitial() {
    return Center(
      child: Text(
        _initial,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.4,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
