import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/i18n/i18n.dart';
import '../../../core/theme/app_theme.dart';

/// Bottom navigation with the four tabs from the approved mockup:
/// Coleção / Randomizer / Wishlist / Ajustes. The active tab gets a
/// sage pill behind its icon and short localized labels that never
/// truncate. Ranking is not a tab anymore; it is reached from Ajustes,
/// so its route highlights the Ajustes tab.
class BottomTabBar extends StatelessWidget {
  final String activeRoute;

  const BottomTabBar({super.key, required this.activeRoute});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final effectiveRoute = activeRoute == '/ranking'
        ? '/settings'
        : activeRoute;

    final tabs = <(IconData, IconData, String, String)>[
      (
        Icons.grid_view_outlined,
        Icons.grid_view_rounded,
        l10n.tabCollection,
        '/',
      ),
      (
        Icons.casino_outlined,
        Icons.casino_rounded,
        l10n.tabRandomizer,
        '/randomizer',
      ),
      (
        Icons.favorite_border_rounded,
        Icons.favorite_rounded,
        l10n.tabWishlist,
        '/wishlist',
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
    final color = isActive
        ? (isDark ? AppColors.sage : AppColors.sageDark)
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
              // Short labels + scale-down: "Randomizer"/"Colección"
              // fit whole on narrow phones, never ellipsized.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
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
