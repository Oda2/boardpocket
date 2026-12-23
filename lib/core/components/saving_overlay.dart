import 'package:material_ui/material_ui.dart';

import 'app_loading.dart';

/// Modal "Saving..." overlay: dims the screen, blocks touches and
/// back navigation while a save runs, so a slow write (e.g. adding
/// from the catalog, which decompresses the full base) never looks
/// like a frozen app and cannot be double-tapped.
///
/// Usage:
/// ```dart
/// final close = showSavingOverlay(context, label: l10n.saving);
/// try { await save(); } finally { close(); }
/// ```
VoidCallback showSavingOverlay(BuildContext context, {required String label}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  var closed = false;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(canPop: false, child: SavingOverlay(label: label)),
  );
  return () {
    if (closed) return;
    closed = true;
    if (navigator.canPop()) navigator.pop();
  };
}

class SavingOverlay extends StatelessWidget {
  final String label;

  const SavingOverlay({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        borderRadius: BorderRadius.circular(24),
        color: Theme.of(context).colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLoading(size: 72),
              const SizedBox(height: 12),
              Text(label, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}
