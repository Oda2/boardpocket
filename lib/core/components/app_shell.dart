import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Caps the app width responsively instead of pinning it to a
/// phone-width column on every screen.
///
/// BoardPocket is designed as a phone app (see the approved mockup),
/// so narrow screens keep the mockup proportions. On tablet/desktop
/// widths the cap grows in steps, letting the collection grid add
/// columns (it already uses `SliverGridDelegateWithMaxCrossAxisExtent`)
/// and forms breathe, while the letterbox area is painted in a
/// slightly deeper paper tone so the content reads as a game box on
/// a table.
class AppShell extends StatelessWidget {
  final Widget child;

  const AppShell({super.key, required this.child});

  /// Phone-column width cap. Wide enough for two comfortable cards,
  /// narrow enough to keep the mockup proportions.
  static const double maxContentWidth = 600;

  /// Viewport width where the layout stops being a phone column.
  static const double mediumBreakpoint = 840;

  /// Content cap on medium (tablet / small desktop) viewports.
  static const double mediumContentWidth = 960;

  /// Viewport width where the wide desktop layout kicks in.
  static const double wideBreakpoint = 1280;

  /// Content cap on wide desktop viewports.
  static const double wideContentWidth = 1280;

  /// Content width cap for a given viewport [width].
  static double maxContentWidthFor(double width) {
    if (width >= wideBreakpoint) return wideContentWidth;
    if (width >= mediumBreakpoint) return mediumContentWidth;
    return maxContentWidth;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return ColoredBox(
      color: isDark
          ? const Color(0xFF16201A)
          : AppColors.borderLight.withValues(alpha: 0.55),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxContentWidthFor(constraints.maxWidth),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.4 : 0.12,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}
