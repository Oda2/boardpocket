import 'package:flutter/material.dart';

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
                    padding: const EdgeInsets.only(right: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onActionTap != null)
                          _circleButton(
                            key: actionKey,
                            tooltip: actionTooltip,
                            onPressed: onActionTap,
                            icon: actionIcon ?? Icons.qr_code_scanner,
                          ),
                        if (onActionTap != null && onFilterTap != null)
                          const SizedBox(width: 6),
                        if (onFilterTap != null)
                          _circleButton(
                            key: const ValueKey('search-filter-button'),
                            tooltip: filterTooltip,
                            onPressed: onFilterTap,
                            icon: Icons.tune_rounded,
                          ),
                      ],
                    ),
                  ),
            suffixIconConstraints: const BoxConstraints(
              minWidth: 52,
              minHeight: 40,
            ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ),
    );
  }

  Widget _circleButton({
    Key? key,
    String? tooltip,
    required VoidCallback? onPressed,
    required IconData icon,
  }) {
    return Material(
      color: AppColors.sage.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: IconButton(
        key: key,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: AppColors.sageDark, size: 20),
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
