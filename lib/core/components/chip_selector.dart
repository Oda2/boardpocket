import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Horizontal category chips. The selected chip is a sage pill (as in
/// the mockup); [iconBuilder] adds a small leading icon per item.
class ChipSelector extends StatelessWidget {
  final List<String> items;
  final String selected;
  final ValueChanged<String> onSelected;
  final double height;
  final EdgeInsets? padding;

  /// Display label for a stored value; selection keeps the raw value.
  final String Function(String value)? labelBuilder;

  /// Optional leading icon for a stored value.
  final IconData? Function(String value)? iconBuilder;

  const ChipSelector({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.height = 50,
    this.padding,
    this.labelBuilder,
    this.iconBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      margin: const EdgeInsets.only(top: 16),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: padding ?? const EdgeInsets.symmetric(horizontal: 24),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          final isSelected = item == selected;
          final icon = iconBuilder?.call(item);
          final foreground = isSelected
              ? Colors.white
              : Theme.of(context).colorScheme.onSurface;

          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Semantics(
              button: true,
              selected: isSelected,
              label: labelBuilder?.call(item) ?? item,
              child: GestureDetector(
                onTap: () => onSelected(item),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.sageDark
                        : Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(9999),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.sageDark
                          : Theme.of(context).colorScheme.outline,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 18, color: foreground),
                        const SizedBox(width: 7),
                      ],
                      Text(
                        labelBuilder?.call(item) ?? item,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: foreground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
