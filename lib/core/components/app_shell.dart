import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Centers the whole app in a phone-width column on wide screens.
///
/// BoardPocket is designed as a phone app (see the approved mockup);
/// on web/desktop the content used to stretch edge to edge, which
/// broke the card grid proportions and made forms look lost. The
/// shell caps the width and paints the letterbox area in a slightly
/// deeper paper tone so the column reads as a game box on a table.
class AppShell extends StatelessWidget {
  final Widget child;

  const AppShell({super.key, required this.child});

  /// Phone-column width cap. Wide enough for two comfortable cards,
  /// narrow enough to keep the mockup proportions.
  static const double maxContentWidth = 600;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return ColoredBox(
      color: isDark
          ? const Color(0xFF16201A)
          : AppColors.borderLight.withValues(alpha: 0.55),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
