import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/i18n/i18n.dart';
import '../../../core/theme/app_theme.dart';

/// Bottom navigation with four tabs: Collection / Score / Randomizer
/// / Settings. The score keeper is a first-class tab; Wishlist is a
/// category inside Collection and People is reachable from Score and
/// Settings. The active tab gets a sage pill behind its icon; labels
/// ellipsize at full font size rather than shrinking.
class BottomTabBar extends StatelessWidget {
  final String activeRoute;

  const BottomTabBar({super.key, required this.activeRoute});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final effectiveRoute = switch (activeRoute) {
      '/ranking' => '/settings',
      '/wishlist' => '/',
      '/randomizer-score' ||
      '/score-join' ||
      '/score-history' ||
      '/people' => '/score',
      _ => activeRoute,
    };

    final tabs = <(IconData, IconData, String, String)>[
      (
        Icons.grid_view_outlined,
        Icons.grid_view_rounded,
        l10n.tabCollection,
        '/',
      ),
      (
        Icons.scoreboard_outlined,
        Icons.scoreboard_rounded,
        l10n.tabScore,
        '/score',
      ),
      (
        Icons.casino_outlined,
        Icons.casino_rounded,
        l10n.tabRandomizer,
        '/randomizer',
      ),
      (
        Icons.settings_outlined,
        Icons.settings_rounded,
        l10n.tabSettings,
        '/settings',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          // On wide (desktop) layouts the content column grows, but
          // the four tabs stay grouped in the middle instead of
          // spreading edge to edge.
          child: Center(
            // heightFactor: a plain Center in a bottomNavigationBar
            // expands to the full screen height and covers the body.
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Row(
                children: [
                  for (final (icon, activeIcon, label, route) in tabs)
                    _TabItem(
                      icon: icon,
                      activeIcon: activeIcon,
                      label: label,
                      isActive: effectiveRoute == route,
                      onTap: () => context.go(route),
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

class _TabItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _TabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Label/icon sit on the sage pill below: onSecondaryContainer is
    // the readable foreground for that fill in both brightnesses
    // (secondary itself drops under 4.5:1 on the pill in light).
    final color = isActive
        ? Theme.of(context).colorScheme.onSecondaryContainer
        : Theme.of(context).colorScheme.onSurfaceVariant;

    return Expanded(
      child: Semantics(
        button: true,
        selected: isActive,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                key: isActive ? const ValueKey('active-tab-pill') : null,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.sage.withValues(alpha: isDark ? 0.35 : 0.45)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Icon(
                  isActive ? activeIcon : icon,
                  color: color,
                  size: 24,
                ),
              ),
              const SizedBox(height: 2),
              // P1-30: ellipsize at full font size instead of
              // FittedBox-shrinking the label into tiny type on
              // narrow phones / large fonts. The Semantics label
              // above still carries the full tab name.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
