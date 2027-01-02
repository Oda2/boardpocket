import 'package:material_ui/material_ui.dart';

/// One row of a selection list (category picker, person search,
/// options sheet, theme/language dialogs, catalog suggestions).
///
/// Rows alternate a subtle tint so long lists stay easy to scan
/// row by row (print 2 Jan 2027, category picker): even rows are
/// transparent, odd rows carry a faint wash of the theme ink —
/// slightly stronger in dark mode, where the same alpha would
/// vanish on the green-brown surface. A [selected] row wins over
/// the zebra with a soft secondary-container fill, on top of the
/// check mark callers already show.
///
/// Use [rounded] when the row sits inside padded content (dialog,
/// form) so the tint reads as a soft band; full-bleed sheets keep
/// square rows edge to edge.
class SelectionTile extends StatelessWidget {
  final int index;
  final bool selected;
  final bool rounded;
  final bool dense;
  final EdgeInsetsGeometry? contentPadding;
  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const SelectionTile({
    super.key,
    required this.index,
    required this.title,
    this.selected = false,
    this.rounded = false,
    this.dense = false,
    this.contentPadding,
    this.leading,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  /// The zebra/selected fill for [index] under [theme]. Exposed so
  /// tests can pin the pattern without rendering a whole sheet.
  static Color rowColor(ThemeData theme, int index, {bool selected = false}) {
    final scheme = theme.colorScheme;
    if (selected) {
      return scheme.secondaryContainer.withValues(alpha: 0.65);
    }
    if (index.isEven) return Colors.transparent;
    final alpha = theme.brightness == Brightness.dark ? 0.07 : 0.05;
    return scheme.onSurface.withValues(alpha: alpha);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      dense: dense,
      contentPadding: contentPadding,
      tileColor: rowColor(theme, index, selected: selected),
      shape: rounded
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
          : null,
      leading: leading,
      title: title,
      subtitle: subtitle,
      trailing: trailing,
      onTap: onTap,
    );
  }
}
