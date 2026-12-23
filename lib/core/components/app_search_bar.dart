import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Pill search field. When [onFilterTap] is set, a sage filter button
/// sits *inside* the field on the right, as in the approved mockup,
/// instead of floating beside it.
class AppSearchBar extends StatelessWidget {
  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onFilterTap;
  final String? filterTooltip;
  final TextEditingController? controller;

  /// Optional second action inside the field (e.g. barcode scan),
  /// rendered like the filter button, to its left.
  final VoidCallback? onActionTap;
  final IconData? actionIcon;
  final String? actionTooltip;
  final Key? actionKey;

  const AppSearchBar({
    super.key,
    required this.hint,
    this.onChanged,
    this.onFilterTap,
    this.filterTooltip,
    this.controller,
    this.onActionTap,
    this.actionIcon,
    this.actionTooltip,
    this.actionKey,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: scheme.outline),
        ),
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: scheme.onSurfaceVariant),
            prefixIcon: Icon(Icons.search, color: scheme.onSurfaceVariant),
            suffixIcon: (onFilterTap == null && onActionTap == null)
                ? null
                : Padding(
                    // 2 + the 4dp clear ring inside the 48dp target
                    // keeps the circle 6dp from the pill edge.
                    padding: const EdgeInsets.only(right: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onActionTap != null)
                          _circleButton(
                            context,
                            key: actionKey,
                            tooltip: actionTooltip,
                            onPressed: onActionTap,
                            icon: actionIcon ?? Icons.qr_code_scanner,
                          ),
                        // No spacer: each 48dp target already carries
                        // 4dp of clear space around its 40dp circle.
                        if (onFilterTap != null)
                          _circleButton(
                            context,
                            key: const ValueKey('search-filter-button'),
                            tooltip: filterTooltip,
                            onPressed: onFilterTap,
                            icon: Icons.tune_rounded,
                          ),
                      ],
                    ),
                  ),
            suffixIconConstraints: const BoxConstraints(
              minWidth: 50,
              minHeight: 48,
            ),
            // P1-32: the Container above draws the pill border.
            // Every border slot must be cleared, not just [border]:
            // the theme's enabled/focused borders would otherwise
            // paint a second outline inside it (and its fill would
            // cover the container color).
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ),
    );
  }

  Widget _circleButton(
    BuildContext context, {
    Key? key,
    String? tooltip,
    required VoidCallback? onPressed,
    required IconData icon,
  }) {
    // P1-29: 48dp touch target around the unchanged 40dp circle.
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.sage.withValues(alpha: 0.35),
            shape: BoxShape.circle,
          ),
        ),
        IconButton(
          key: key,
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(
            icon,
            color: Theme.of(context).colorScheme.secondary,
            size: 20,
          ),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}
