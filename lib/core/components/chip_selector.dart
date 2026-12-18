import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ChipSelector extends StatelessWidget {
  final List<String> items;
  final String selected;
  final ValueChanged<String> onSelected;
  final double height;
  final EdgeInsets? padding;

  /// Display label for a stored value; selection keeps the raw value.
  final String Function(String value)? labelBuilder;

  const ChipSelector({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.height = 50,
    this.padding,
    this.labelBuilder,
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

          return Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Semantics(
              button: true,
              selected: isSelected,
              label: labelBuilder?.call(item) ?? item,
              child: GestureDetector(
                onTap: () => onSelected(item),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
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
                  child: Text(
                    labelBuilder?.call(item) ?? item,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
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
