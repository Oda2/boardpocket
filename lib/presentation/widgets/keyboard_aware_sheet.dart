import 'package:material_ui/material_ui.dart';

/// Bottom-sheet chrome that moves with the keyboard instead of
/// letting it cover the fields (prints 2 Jan 2027: "Registrar
/// saída" / "Emprestar jogo" stayed put under the keyboard).
///
/// Reads `viewInsets` from the sheet's own context — the page
/// behind a modal sheet does not see the keyboard inset, which
/// was the bug — pads the sheet above the keyboard, caps its
/// height to the space left, scrolls the fields and pins the
/// optional [footer] (save action) above keyboard + safe area.
class KeyboardAwareSheet extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  final Widget? footer;
  final double horizontalPadding;

  const KeyboardAwareSheet({
    super.key,
    this.title,
    required this.children,
    this.footer,
    this.horizontalPadding = 24,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final inset = media.viewInsets.bottom;
    final available = media.size.height - inset - media.viewPadding.top;
    final maxHeight = (available * 0.92).clamp(220.0, media.size.height);
    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: inset),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    8,
                    horizontalPadding,
                    16,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null) ...[
                        Text(
                          title!,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                      ],
                      ...children,
                    ],
                  ),
                ),
              ),
              if (footer != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    8,
                    horizontalPadding,
                    24,
                  ),
                  child: footer,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
