import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';

/// The single delete-confirmation pattern for the whole app: localized
/// title/message, discreet Cancel, destructive Delete in the error token.
/// Returns true only when the user confirms.
Future<bool> showConfirmDeleteDialog(
  BuildContext context, {
  required String name,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.confirmDelete),
      content: Text(l10n.deleteNamedConfirm(name)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(ctx).colorScheme.onSurfaceVariant,
          ),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(ctx).colorScheme.error,
          ),
          child: Text(l10n.delete),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
