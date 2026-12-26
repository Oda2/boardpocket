import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/i18n.dart';
import '../../data/catalog/catalog_service.dart';

/// "5.4 MB" / "5,4 MB" for the declared download size.
String formatCatalogSize(BuildContext context, int bytes) {
  final locale = Localizations.localeOf(context).toString();
  final mb = NumberFormat('#,##0.0', locale).format(bytes / 1000000);
  return '$mb MB';
}

String _formatGames(BuildContext context, int games) =>
    NumberFormat.decimalPattern(Localizations.localeOf(context).toString())
        .format(games);

/// Download card for the full catalog base, shared by onboarding,
/// the upgrade notice, Settings and contextual invites. The size is
/// declared up front, "Download now" and "Later" carry the same
/// visual weight, progress offers cancel, and failure is honest
/// (nothing changed, retry in place). Nothing downloads without the
/// tap on the download button.
class CatalogBaseDownloadCard extends StatefulWidget {
  const CatalogBaseDownloadCard({
    super.key,
    this.onLater,
    this.onDone,
    this.service,
    this.appVersion = '0.0.0',
    this.onRenames,
  });

  /// "Later" action; hidden when null (e.g. inside Settings, where
  /// leaving the screen is the way out).
  final VoidCallback? onLater;

  /// Called after a successful download (base landed).
  final void Function(CatalogBaseDownloadResult result)? onDone;

  /// Injectable for tests.
  final CatalogBaseDownloadService? service;
  final String appVersion;
  final Future<void> Function(Map<String, String>)? onRenames;

  @override
  State<CatalogBaseDownloadCard> createState() =>
      _CatalogBaseDownloadCardState();
}

enum _Phase { idle, downloading, done, error }

class _CatalogBaseDownloadCardState extends State<CatalogBaseDownloadCard> {
  _Phase _phase = _Phase.idle;
  double? _progress;
  String? _error;
  CatalogDownloadCancel? _cancel;

  CatalogBaseDownloadService get _service =>
      widget.service ??
      CatalogBaseDownloadService(
        appVersion: widget.appVersion,
        onRenames: widget.onRenames,
      );

  Future<void> _download() async {
    final l10n = AppLocalizations.of(context);
    final cancel = CatalogDownloadCancel();
    setState(() {
      _phase = _Phase.downloading;
      _progress = null;
      _error = null;
      _cancel = cancel;
    });
    try {
      final result = await _service.download(
        cancel: cancel,
        onProgress: (received, total) {
          if (mounted && total > 0) {
            setState(() => _progress = (received / total).clamp(0.0, 1.0));
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _phase = _Phase.done;
        _error = result.migrationsFailed
            ? l10n.catalogBaseMigrationsFailed
            : null;
      });
      widget.onDone?.call(result);
    } on CatalogDownloadCancelled {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.error;
        _error = l10n.catalogBaseCancelled;
      });
    } on CatalogUpdateException catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.error;
        _error = e.message.contains('no snapshot')
            ? l10n.catalogBaseUnavailable
            : l10n.catalogBaseFailed;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.error;
        _error = _errorMessage(l10n, e);
      });
    }
  }

  /// Only a real connection failure says "no internet": timeouts,
  /// server errors and integrity failures get their own honest copy
  /// instead of blaming the user's network.
  static String _errorMessage(AppLocalizations l10n, Object error) {
    if (error is TimeoutException) return l10n.catalogBaseTimeout;
    final text = error.toString().toLowerCase();
    if (error is http.ClientException ||
        text.contains('socketexception') ||
        text.contains('failed host lookup') ||
        text.contains('handshakeexception') ||
        text.contains('xmlhttprequest error')) {
      return l10n.catalogBaseNoConnection;
    }
    return l10n.catalogBaseFailed;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(
              Icons.library_books_outlined,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.catalogBaseTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          l10n.catalogBaseBody(
            size: formatCatalogSize(context, catalogApproxBaseBytes),
            games: _formatGames(context, 3653),
          ),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        if (_phase == _Phase.downloading) ...[
          LinearProgressIndicator(value: _progress),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Text(l10n.catalogBaseDownloading)),
              TextButton(
                onPressed: () => _cancel?.cancel(),
                child: Text(l10n.cancel),
              ),
            ],
          ),
        ] else if (_phase == _Phase.done) ...[
          Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(_error ?? l10n.catalogBaseDone)),
            ],
          ),
        ] else ...[
          if (_error != null) ...[
            Text(
              _error!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _download,
                  child: Text(l10n.catalogBaseDownload),
                ),
              ),
              if (widget.onLater != null) ...[
                const SizedBox(width: 12),
                Expanded(
                  // Same size/weight as Download: skipping is a real
                  // choice, never a punished one.
                  child: FilledButton.tonal(
                    onPressed: widget.onLater,
                    child: Text(l10n.catalogBaseLater),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// Contextual invite shown where description/rules are missing
/// because the base is not downloaded. Hides itself when the base
/// is present. Tapping opens the download card as a dialog.
class CatalogInviteBanner extends StatefulWidget {
  const CatalogInviteBanner({
    super.key,
    this.snapshotStore,
    this.service,
    this.onDownloaded,
  });

  /// Injectable for tests.
  final CatalogSnapshotStore? snapshotStore;
  final CatalogBaseDownloadService? service;
  final VoidCallback? onDownloaded;

  @override
  State<CatalogInviteBanner> createState() => _CatalogInviteBannerState();
}

class _CatalogInviteBannerState extends State<CatalogInviteBanner> {
  bool? _hasBase;

  @override
  void initState() {
    super.initState();
    (widget.snapshotStore ?? FileCatalogSnapshotStore()).meta().then((meta) {
      if (mounted) setState(() => _hasBase = meta != null);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hasBase != false) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.catalogInviteBody, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: () async {
                final done = await showCatalogBaseDownloadDialog(
                  context,
                  service: widget.service,
                );
                if (done && mounted) {
                  setState(() => _hasBase = true);
                  widget.onDownloaded?.call();
                }
              },
              child: Text(
                '${l10n.catalogBaseDownload} '
                '(${formatCatalogSize(context, catalogApproxBaseBytes)})',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the download card in a dialog; resolves true when the base
/// landed. Dismissing is always allowed (never blocks the app).
Future<bool> showCatalogBaseDownloadDialog(
  BuildContext context, {
  CatalogBaseDownloadService? service,
  String appVersion = '0.0.0',
  Future<void> Function(Map<String, String>)? onRenames,
}) async {
  var downloaded = false;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: CatalogBaseDownloadCard(
        service: service,
        appVersion: appVersion,
        onRenames: onRenames,
        onLater: () => Navigator.of(dialogContext).pop(),
        onDone: (_) => downloaded = true,
      ),
    ),
  );
  return downloaded;
}
