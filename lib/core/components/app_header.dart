import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../router/router.dart';
import '../theme/app_theme.dart';
import 'icon_action_button.dart';

class AppHeader extends StatelessWidget {
  final String? subtitle;
  final String title;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTrailingTap;
  final List<Widget>? actions;
  final double? titleFontSize;
  final FontWeight? titleFontWeight;
  final CrossAxisAlignment? crossAxisAlignment;

  const AppHeader({
    super.key,
    this.subtitle,
    required this.title,
    this.leading,
    this.trailing,
    this.onTrailingTap,
    this.actions,
    this.titleFontSize,
    this.titleFontWeight,
    this.crossAxisAlignment,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment:
                  crossAxisAlignment ?? CrossAxisAlignment.start,
              children: [
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.sageDark,
                      letterSpacing: 2,
                    ),
                  ),
                if (subtitle != null) const SizedBox(height: 4),
                Text(
                  title,
                  style: GoogleFonts.fraunces(
                    fontSize: titleFontSize ?? 38,
                    fontWeight: titleFontWeight ?? FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null)
            GestureDetector(onTap: onTrailingTap, child: trailing),
          if (actions != null) ...actions!,
        ],
      ),
    );
  }
}

class AppHeaderWithBack extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final VoidCallback? onAction;
  final IconData? actionIcon;
  final double? titleFontSize;

  const AppHeaderWithBack({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.onAction,
    this.actionIcon,
    this.titleFontSize,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconActionButton(
            icon: Icons.arrow_back_ios_new,
            isDark: isDark,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onTap: onBack ?? () => context.popOrGo(),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.fraunces(
                    fontSize: titleFontSize ?? 20,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          if (actionIcon != null)
            IconActionButton(icon: actionIcon!, isDark: isDark, onTap: onAction)
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}
