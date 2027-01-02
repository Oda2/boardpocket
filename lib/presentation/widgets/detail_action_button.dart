import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// The one action-button pattern of the game detail: full width,
/// solid fill (readable over the illustrated paper background),
/// pill shape, icon + label centered, same height everywhere.
/// Expansion, wishlist, lend, exit, return and back-to-collection
/// all use it, so the section reads as one family instead of a mix
/// of outline/filled/half-width buttons (prints 1 Jan 2027).
class DetailActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  /// Primary actions (return the loan, back to collection) get the
  /// terracotta fill; secondary ones a solid surface with a
  /// terracotta border and ink.
  final bool primary;

  const DetailActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = FilledButton.styleFrom(
      backgroundColor: primary ? AppColors.primary : scheme.surface,
      foregroundColor: primary ? Colors.white : AppColors.primary,
      disabledBackgroundColor: scheme.surfaceContainerHighest,
      disabledForegroundColor: scheme.onSurfaceVariant,
      minimumSize: const Size(double.infinity, 52),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        side: primary
            ? BorderSide.none
            : const BorderSide(color: AppColors.primary, width: 1.2),
      ),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    );
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: onPressed,
        style: style,
        icon: Icon(icon, size: 20),
        // FilledButton.icon already wraps the label in a Flexible.
        label: Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
