import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool isSecondary;

  /// Null means full width (the standard CTA). Pass a value only for
  /// inline/compact placements.
  final double? width;

  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
    this.isSecondary = false,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final button = ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: isSecondary
            ? Theme.of(context).colorScheme.surface
            : AppColors.primary,
        foregroundColor: isSecondary
            ? (Theme.of(context).colorScheme.onSurface)
            : Colors.white,
        minimumSize: const Size(0, 56),
      ),
      child: isLoading
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(
                  isSecondary
                      ? (Theme.of(context).colorScheme.onSurface)
                      : Colors.white,
                ),
              ),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon), const SizedBox(width: 8)],
                Flexible(
                  // Scale down instead of truncating: a localized
                  // label must never render as "Jogar Nov...".
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1, softWrap: false),
                  ),
                ),
              ],
            ),
    );

    return SizedBox(width: width ?? double.infinity, height: 56, child: button);
  }
}
