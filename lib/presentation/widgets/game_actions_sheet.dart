import 'package:material_ui/material_ui.dart';

import 'selection_tile.dart';

/// One row of the shared game-options sheet (detail overflow menu
/// and collection long-press, prints 2 Jan 2027).
class GameActionOption {
  final String value;
  final Key key;
  final IconData icon;
  final String label;
  final bool destructive;

  const GameActionOption({
    required this.value,
    required this.key,
    required this.icon,
    required this.label,
    this.destructive = false,
  });
}

/// Shows the options sheet and returns the chosen value, or null
/// when dismissed. Callers build contextual options and dispatch.
Future<String?> showGameActionsSheet(
  BuildContext context, {
  required String title,
  required List<GameActionOption> options,
}) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                title,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
            ),
            for (final (index, option) in options.indexed)
              SelectionTile(
                key: option.key,
                index: index,
                leading: Icon(
                  option.icon,
                  color: option.destructive
                      ? Theme.of(sheetContext).colorScheme.error
                      : null,
                ),
                title: Text(
                  option.label,
                  style: option.destructive
                      ? TextStyle(
                          color: Theme.of(sheetContext).colorScheme.error,
                        )
                      : null,
                ),
                onTap: () => Navigator.of(sheetContext).pop(option.value),
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    ),
  );
}
