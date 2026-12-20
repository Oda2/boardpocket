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

  const AppSearchBar({
    super.key,
    required this.hint,
    this.onChanged,
    this.onFilterTap,
    this.filterTooltip,
    this.controller,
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
            suffixIcon: onFilterTap == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Material(
                      color: AppColors.sage.withValues(alpha: 0.35),
                      shape: const CircleBorder(),
                      child: IconButton(
                        key: const ValueKey('search-filter-button'),
                        tooltip: filterTooltip,
                        onPressed: onFilterTap,
                        icon: const Icon(
                          Icons.tune_rounded,
                          color: AppColors.sageDark,
                          size: 20,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        padding: EdgeInsets.zero,
                      ),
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
}
