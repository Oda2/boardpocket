import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../images/adaptive_image.dart';
import '../theme_container.dart';
import '../icon_action_button.dart';

class ListItem extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? localImagePath;
  final String? networkImageUrl;
  final String? tag;
  final String? trailingText;
  final Color? trailingTextColor;
  final Widget? trailingWidget;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final List<ListItemAction>? actions;
  final double imageSize;
  final EdgeInsets? margin;
  final EdgeInsets? padding;

  const ListItem({
    super.key,
    required this.title,
    this.subtitle,
    this.localImagePath,
    this.networkImageUrl,
    this.tag,
    this.trailingText,
    this.trailingTextColor,
    this.trailingWidget,
    this.onTap,
    this.onLongPress,
    this.actions,
    this.imageSize = 80,
    this.margin,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final card = ThemeContainer(
      margin: margin ?? const EdgeInsets.only(bottom: 16),
      padding: padding ?? const EdgeInsets.all(16),
      child: Row(
        children: [
          GestureDetector(
            onTap: onTap,
            child: Stack(
              // P1-19: the badge sits at -4/-4; the default hard-edge
              // clip cut its top/left border off.
              clipBehavior: Clip.none,
              children: [
                AdaptiveImage(
                  localPath: localImagePath,
                  networkUrl: networkImageUrl,
                  width: imageSize,
                  height: imageSize,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  title: title,
                ),
                if (tag != null)
                  Positioned(top: -4, left: -4, child: _TagBadge(tag: tag!)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (trailingText != null || trailingWidget != null) ...[
                      const SizedBox(width: 8),
                      // P1-18/19: a long price must shrink instead of
                      // overflowing the row on narrow screens.
                      Flexible(
                        child:
                            trailingWidget ??
                            Text(
                              trailingText!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color:
                                        trailingTextColor ?? AppColors.primary,
                                  ),
                            ),
                      ),
                    ],
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (actions != null && actions!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildActions(context, isDark),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (onLongPress == null) return card;
    // Long-press anywhere on the card (wishlist store options);
    // taps and the action buttons keep working as before.
    return GestureDetector(onLongPress: onLongPress, child: card);
  }

  Widget _buildActions(BuildContext context, bool isDark) {
    // P1-18: Wrap instead of a fixed Row — on narrow screens the
    // actions flow onto a second line instead of overflowing.
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final action in actions!)
          IconActionButton(
            icon: action.icon,
            isDark: isDark,
            size: 36,
            backgroundColor: action.backgroundColor,
            iconColor: action.iconColor,
            tooltip: action.tooltip,
            onTap: action.onTap,
          ),
      ],
    );
  }
}

class _TagBadge extends StatelessWidget {
  final String tag;

  const _TagBadge({required this.tag});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 120),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        tag,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
      ),
    );
  }
}

class ListItemAction {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? iconColor;

  const ListItemAction({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.backgroundColor,
    this.iconColor,
  });
}
