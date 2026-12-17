import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Circular icon button with a guaranteed 48dp touch target and
/// button semantics. [tooltip] should always be provided so screen
/// readers and long-press both name the action.
class IconActionButton extends StatelessWidget {
  final IconData icon;
  final bool isDark;
  final VoidCallback? onTap;
  final double size;
  final Color? backgroundColor;
  final Color? iconColor;
  final String? tooltip;

  const IconActionButton({
    super.key,
    required this.icon,
    required this.isDark,
    this.onTap,
    this.size = 40,
    this.backgroundColor,
    this.iconColor,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final visual = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(size / 2),
      ),
      child: Icon(
        icon,
        color: iconColor ?? AppColors.primary,
        size: size * 0.5,
      ),
    );
    final button = Semantics(
      button: true,
      enabled: onTap != null,
      label: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(width: 48, height: 48, child: Center(child: visual)),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
