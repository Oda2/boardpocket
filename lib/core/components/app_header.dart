import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../router/router.dart';
import '../theme/app_theme.dart';
import 'icon_action_button.dart';
import 'illustrations.dart';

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
  final bool showBrand;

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
    this.showBrand = false,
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
                if (showBrand) const BrandLogo(),
                if (showBrand) const SizedBox(height: 6),
                if (subtitle != null && !showBrand)
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.secondary,
                      letterSpacing: 2,
                    ),
                  ),
                if (subtitle != null && !showBrand) const SizedBox(height: 4),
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
          if (showBrand && trailing == null)
            const OwlCorner(size: 104)
          else if (trailing != null)
            GestureDetector(onTap: onTrailingTap, child: trailing),
          ...?actions,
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

  /// Required whenever [actionIcon] is set (P3-05).
  final String? actionTooltip;
  final double? titleFontSize;

  const AppHeaderWithBack({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.onAction,
    this.actionIcon,
    this.actionTooltip,
    this.titleFontSize,
  }) : assert(
         actionIcon == null || actionTooltip != null,
         'actionTooltip is required when actionIcon is set',
       );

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
            IconActionButton(
              icon: actionIcon!,
              isDark: isDark,
              tooltip: actionTooltip ?? '',
              onTap: onAction,
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}

/// BoardPocket wordmark: meeple mark + "Board" in petrol, "Pocket" in
/// terracotta, Fraunces — as in the approved mockup. Drawn in code,
/// no new binary asset.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const CustomPaint(painter: _MeeplePainter()),
          ),
          const SizedBox(width: 9),
          RichText(
            text: TextSpan(
              style: GoogleFonts.fraunces(
                fontSize: 27,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.textDark : AppColors.petrol,
              ),
              children: const [
                TextSpan(text: 'Board'),
                TextSpan(
                  text: 'Pocket',
                  style: TextStyle(color: AppColors.primary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MeeplePainter extends CustomPainter {
  const _MeeplePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppColors.surfaceLight;
    final w = size.width, h = size.height;
    // Head
    canvas.drawCircle(Offset(w * 0.5, h * 0.30), w * 0.16, paint);
    // Body: trapezoid with arm bumps, classic meeple silhouette.
    final path = Path()
      ..moveTo(w * 0.38, h * 0.44)
      ..lineTo(w * 0.20, h * 0.52)
      ..quadraticBezierTo(w * 0.14, h * 0.62, w * 0.24, h * 0.66)
      ..lineTo(w * 0.32, h * 0.64)
      ..lineTo(w * 0.34, h * 0.84)
      ..quadraticBezierTo(w * 0.34, h * 0.90, w * 0.42, h * 0.90)
      ..lineTo(w * 0.46, h * 0.90)
      ..lineTo(w * 0.50, h * 0.74)
      ..lineTo(w * 0.54, h * 0.90)
      ..lineTo(w * 0.58, h * 0.90)
      ..quadraticBezierTo(w * 0.66, h * 0.90, w * 0.66, h * 0.84)
      ..lineTo(w * 0.68, h * 0.64)
      ..lineTo(w * 0.76, h * 0.66)
      ..quadraticBezierTo(w * 0.86, h * 0.62, w * 0.80, h * 0.52)
      ..lineTo(w * 0.62, h * 0.44)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
