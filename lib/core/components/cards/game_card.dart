import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../../utils/category_normalize.dart';
import '../images/adaptive_image.dart';

/// Collection card in the "game box" direction: cover with a category
/// badge, serif title (up to two lines), metadata at 12px minimum and an
/// optional plays/wins footer. Localized strings are passed in so the
/// card stays presentation-only.
class GameCard extends StatelessWidget {
  final String title;
  final String? imagePath;
  final String players;
  final String time;
  final String? category;
  final String? complexityLabel;
  final String? playsLabel;
  final String? winsLabel;
  final VoidCallback? onTap;
  final double? width;
  final double? height;
  final String? catalogSlug;

  const GameCard({
    super.key,
    required this.title,
    this.imagePath,
    required this.players,
    required this.time,
    this.category,
    this.complexityLabel,
    this.playsLabel,
    this.winsLabel,
    this.onTap,
    this.width,
    this.height,
    this.catalogSlug,
  });

  static const _badgeColors = [
    AppColors.sageDark,
    AppColors.petrol,
    AppColors.wine,
    AppColors.primaryDark,
  ];

  Color get _badgeColor {
    // P2-13: variant spellings share the badge color.
    final key = categoryKey(category ?? '');
    final hash = key.codeUnits.fold(0, (sum, c) => sum + c);
    return _badgeColors[hash % _badgeColors.length];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final surface = Theme.of(context).colorScheme.surface;
    final border = Theme.of(context).colorScheme.outline;
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;

    return Semantics(
      button: onTap != null,
      label: title,
      // P1-31: shadow on the outer box, surface/border on the
      // Material/Ink layer, so the InkWell ripple paints above the
      // card instead of underneath an opaque Container.
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    // Wide box-art framing like the mockup covers; a tall
                    // crop was cutting titles off the artwork.
                    aspectRatio: 16 / 10,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AdaptiveImage(
                          localPath: imagePath,
                          width: width,
                          title: title,
                          catalogSlug: catalogSlug,
                        ),
                        if (category != null && category!.isNotEmpty)
                          Positioned(
                            left: 8,
                            top: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _badgeColor,
                                borderRadius: BorderRadius.circular(9999),
                              ),
                              child: Text(
                                category!,
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // Very small cards (dense grids, split screen) drop to
                        // a single-line title and hide the footer instead of
                        // overflowing or shrinking the font.
                        final compact = constraints.maxHeight < 95;
                        // Short grid cards (aspect 0.70) keep a one-line
                        // title so title + meta + two-line footer fit
                        // without overflowing; tall/wide cards keep two.
                        final oneLineTitle = constraints.maxHeight < 130;
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: oneLineTitle ? 1 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontFamily:
                                      theme.textTheme.headlineSmall?.fontFamily,
                                  fontSize: 17,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 10,
                                runSpacing: 2,
                                children: [
                                  _Meta(
                                    icon: Icons.people_outline,
                                    text: players,
                                    color: secondary,
                                    maxWidth: constraints.maxWidth - 24,
                                  ),
                                  _Meta(
                                    icon: Icons.schedule_outlined,
                                    text: time,
                                    color: secondary,
                                    maxWidth: constraints.maxWidth - 24,
                                  ),
                                  if (complexityLabel != null)
                                    _Meta(
                                      icon: Icons.bar_chart_rounded,
                                      text: complexityLabel!,
                                      color: secondary,
                                      maxWidth: constraints.maxWidth - 24,
                                    ),
                                ],
                              ),
                              if (playsLabel != null && !compact) ...[
                                const Spacer(),
                                Divider(height: 8, color: border),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        playsLabel!,
                                        maxLines: 2,
                                        softWrap: true,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: secondary,
                                              height: 1.15,
                                            ),
                                      ),
                                    ),
                                    if (winsLabel != null) ...[
                                      Icon(
                                        Icons.emoji_events,
                                        size: 14,
                                        color: theme.colorScheme.tertiary,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          winsLabel!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSurface,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final double maxWidth;

  const _Meta({
    required this.icon,
    required this.text,
    required this.color,
    required this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.primary),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth - 18),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
