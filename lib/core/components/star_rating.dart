import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class StarRating extends StatelessWidget {
  final int value;
  final int max;
  final double size;
  final ValueChanged<int>? onChanged;

  const StarRating({
    super.key,
    required this.value,
    this.max = 5,
    this.size = 32,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(max, (index) {
          final isSelected = index < value;
          return Semantics(
            button: onChanged != null,
            selected: isSelected,
            label: '${index + 1}',
            child: GestureDetector(
              onTap: onChanged != null ? () => onChanged!(index + 1) : null,
              // P1-29: opaque so the whole 48dp box taps, not just
              // the star glyph inside it.
              behavior: HitTestBehavior.opaque,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Icon(
                  Icons.star,
                  size: size,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.primary.withValues(alpha: 0.3),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
