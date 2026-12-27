import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import 'images/adaptive_image.dart';

/// Initial-letter avatar in the game-box palette. No photo/color is
/// stored for a person; the color is derived from the name so the
/// same person always wears the same meeple color.
class PersonAvatar extends StatelessWidget {
  final String name;
  final double radius;
  final String? avatar;
  final VoidCallback? onTap;

  const PersonAvatar({
    super.key,
    required this.name,
    this.radius = 20,
    this.avatar,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final backgrounds = [
      scheme.primaryContainer,
      scheme.secondaryContainer,
      scheme.tertiaryContainer,
      scheme.errorContainer,
    ];
    final foregrounds = [
      scheme.onPrimaryContainer,
      scheme.onSecondaryContainer,
      scheme.onTertiaryContainer,
      scheme.onErrorContainer,
    ];
    final trimmed = name.trim();
    final index = trimmed.isEmpty
        ? 0
        : trimmed.codeUnits.fold<int>(0, (sum, unit) => sum + unit) %
              backgrounds.length;
    final avatarValue = avatar?.trim();
    final hasAvatar = avatarValue != null && avatarValue.isNotEmpty;
    // An avatar can also be a plain emoji (no path/URL separators):
    // render it as text instead of trying to load it as an image.
    final isEmoji =
        hasAvatar &&
        avatarValue.characters.length <= 2 &&
        !avatarValue.contains(RegExp(r'[/.:]'));
    final size = radius * 2;
    final content = SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: ColoredBox(
          color: backgrounds[index],
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: Text(
                  isEmoji
                      ? avatarValue
                      : trimmed.isEmpty
                      ? '?'
                      : trimmed.characters.first.toUpperCase(),
                  style: TextStyle(
                    color: foregrounds[index],
                    fontSize: radius * 0.85,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (hasAvatar && !isEmoji)
                // Initial stays underneath while the photo/icon loads
                // or when an offline remote icon cannot be fetched.
                AdaptiveImage(
                  localPath: avatarValue,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  placeholder: const SizedBox.expand(),
                  errorWidget: const SizedBox.expand(),
                ),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).changePhoto,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: content,
      ),
    );
  }
}
