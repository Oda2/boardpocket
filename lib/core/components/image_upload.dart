import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'images/adaptive_image.dart';
import '../i18n/i18n.dart';
import '../theme/app_theme.dart';
import '../../data/services/cover_storage_service.dart';

/// Cover picker used by the add/edit game form.
///
/// Shows the current cover (local file or remote URL) and lets the user either
/// pick a new one from the device or search the web for one.
class ImageUpload extends StatelessWidget {
  final String? imagePath;
  final String? hintText;
  final double height;
  final ValueChanged<String?> onImageSelected;
  final VoidCallback? onSearchTap;

  /// Called when the user clears the current cover.
  final ValueChanged<String?>? onImageRemoved;

  const ImageUpload({
    super.key,
    this.imagePath,
    this.hintText,
    this.height = 200,
    required this.onImageSelected,
    this.onSearchTap,
    this.onImageRemoved,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imagePath != null && imagePath!.isNotEmpty;

    return GestureDetector(
      onTap: () => _pickImage(context),
      child: AspectRatio(
        // Box-art framing: wide 16/10 area, artwork contained whole
        // instead of center-cropped (titles were being cut off).
        aspectRatio: 16 / 10,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.3),
              width: 2,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasImage)
                  AdaptiveImage(localPath: imagePath, fit: BoxFit.contain)
                else
                  _buildPlaceholder(context),
                if (hasImage) ...[
                  if (onSearchTap != null)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: _ActionButton(
                        icon: Icons.image_search,
                        tooltip: AppLocalizations.of(context).searchOnline,
                        onPressed: onSearchTap!,
                      ),
                    ),
                  if (onImageRemoved != null)
                    Positioned(
                      right: onSearchTap != null ? 56 : 8,
                      bottom: 8,
                      child: _ActionButton(
                        icon: Icons.delete_outline,
                        tooltip: AppLocalizations.of(context).removeCover,
                        onPressed: () => onImageRemoved!(null),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholder(BuildContext context) {
    // Leftovers: at 320dp the 16/10 area is ~170dp tall and the
    // placeholder column (64dp badge + label + search button)
    // overflowed it by 14px. Scale down to fit instead; no-op
    // when there is room.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add_a_photo,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              hintText ?? AppLocalizations.of(context).uploadImage,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (onSearchTap != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: onSearchTap,
                icon: const Icon(Icons.image_search, size: 20),
                label: Text(AppLocalizations.of(context).searchOnline),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(BuildContext context) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      // P0-05: never store the picker's temp/blob path — copy the
      // cover to durable storage first.
      final stored = await CoverStorageService().persistPickedImage(pickedFile);
      onImageSelected(stored);
    }
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: Tooltip(
          message: tooltip,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
        ),
      ),
    );
  }
}
