import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/i18n/i18n.dart';
import '../../data/services/score_share_server_types.dart';

/// Shows the QR code + link for the local live-score page. Pops
/// `true` when the user asks to stop sharing, `false`/null otherwise.
class ScoreLiveShareDialog extends StatefulWidget {
  final String url;

  /// App guests currently connected; host sets role or revokes.
  final ValueListenable<List<ScoreGuest>>? guests;
  final void Function(ScoreGuest guest, ScoreGuestRole role)? onGuestRole;
  final void Function(ScoreGuest guest)? onGuestRevoke;

  const ScoreLiveShareDialog({
    super.key,
    required this.url,
    this.guests,
    this.onGuestRole,
    this.onGuestRevoke,
  });

  @override
  State<ScoreLiveShareDialog> createState() => _ScoreLiveShareDialogState();
}

class _ScoreLiveShareDialogState extends State<ScoreLiveShareDialog> {
  static final _emptyGuests = ValueNotifier<List<ScoreGuest>>(const []);
  bool _copied = false;

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.url));
      if (!mounted) return;
      setState(() => _copied = true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).scoreShareCopyFailed),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AlertDialog(
      key: const ValueKey('score-share-live-dialog'),
      icon: Icon(Icons.wifi_tethering, color: theme.colorScheme.primary),
      title: Text(l10n.scoreShareTitle, textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.scoreShareDescApp,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SizedBox(
                width: 168,
                height: 168,
                child: QrImageView(
                  key: const ValueKey('score-share-qr'),
                  data: widget.url,
                  version: QrVersions.auto,
                  size: 168,
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Colors.black,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      widget.url,
                      key: const ValueKey('score-share-url'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('score-share-copy'),
                    tooltip: _copied
                        ? l10n.scoreShareCopied
                        : l10n.scoreShareCopy,
                    icon: Icon(
                      _copied ? Icons.check : Icons.copy_outlined,
                      size: 20,
                    ),
                    onPressed: _copy,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.scoreGuestsTitle,
                style: theme.textTheme.titleSmall,
              ),
            ),
            ValueListenableBuilder<List<ScoreGuest>>(
              valueListenable: widget.guests ?? _emptyGuests,
              builder: (context, guests, _) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (guests.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        l10n.scoreGuestsEmpty,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    for (final guest in guests)
                      Row(
                        key: ValueKey('score-guest-${guest.id}'),
                        children: [
                          Expanded(
                            child: Text(
                              guest.playerName == null
                                  ? guest.label
                                  : '${guest.label} · ${guest.playerName}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownButton<ScoreGuestRole>(
                            value: guest.role,
                            items: [
                              DropdownMenuItem(
                                value: ScoreGuestRole.viewer,
                                child: Text(l10n.scoreGuestRoleViewer),
                              ),
                              DropdownMenuItem(
                                value: ScoreGuestRole.suggester,
                                child: Text(l10n.scoreGuestRoleSuggester),
                              ),
                              DropdownMenuItem(
                                value: ScoreGuestRole.editor,
                                child: Text(l10n.scoreGuestRoleEditor),
                              ),
                            ],
                            onChanged: widget.onGuestRole == null
                                ? null
                                : (role) {
                                    if (role != null) {
                                      widget.onGuestRole!(guest, role);
                                    }
                                  },
                          ),
                          IconButton(
                            tooltip: l10n.scoreGuestRevoke,
                            icon: const Icon(Icons.block, size: 18),
                            onPressed: widget.onGuestRevoke == null
                                ? null
                                : () => widget.onGuestRevoke!(guest),
                          ),
                        ],
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        OutlinedButton.icon(
          key: const ValueKey('score-share-stop'),
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.stop_circle_outlined, size: 18),
          label: Text(l10n.scoreShareStop),
        ),
      ],
    );
  }
}
