import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/barcode_lookup_service.dart';

/// Builds the camera preview. Injectable so tests can simulate a
/// detection (or a camera failure) without a real camera; production
/// builds the mobile_scanner preview.
typedef BarcodeCameraBuilder = Widget Function(
  BuildContext context,
  ValueChanged<String> onCode,
);

/// Scan-the-box flow: camera preview on top, manual code entry always
/// available below (no camera, denied permission, damaged print).
/// Pops with the normalized, check-digit-validated code, or null
/// when the user backs out.
class BarcodeScannerScreen extends StatefulWidget {
  final BarcodeCameraBuilder? cameraBuilder;

  const BarcodeScannerScreen({super.key, this.cameraBuilder});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  final _manualController = TextEditingController();
  MobileScannerController? _controller;
  bool _returned = false;
  bool _showInvalid = false;

  @override
  void initState() {
    super.initState();
    if (widget.cameraBuilder == null) {
      _controller = MobileScannerController(
        formats: const [BarcodeFormat.ean13, BarcodeFormat.upcA],
      );
    }
  }

  @override
  void dispose() {
    _manualController.dispose();
    _controller?.dispose();
    super.dispose();
  }

  /// Single exit for both camera and manual entry: only codes with a
  /// valid EAN-13/UPC-A check digit leave this screen.
  void _submit(String raw) {
    if (_returned) return;
    final code = normalizeBarcode(raw);
    if (!isValidBarcode(code)) {
      setState(() => _showInvalid = true);
      return;
    }
    _returned = true;
    Navigator.of(context).pop(code);
  }

  Widget _buildCamera(BuildContext context) {
    final builder = widget.cameraBuilder;
    if (builder != null) return builder(context, _submit);
    return MobileScanner(
      controller: _controller,
      onDetect: (capture) {
        for (final barcode in capture.barcodes) {
          final value = barcode.rawValue;
          if (value != null && value.isNotEmpty) {
            _submit(value);
            return;
          }
        }
      },
      errorBuilder: (context, error) =>
          BarcodeCameraErrorView(errorCode: error.errorCode),
      placeholderBuilder: (context) => const Center(child: AppLoading()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: PaperBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppHeaderWithBack(title: l10n.barcodeTitle),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Text(
                    l10n.barcodeHint,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: Container(
                      height: 300,
                      decoration: BoxDecoration(
                        color: AppColors.textLight,
                        border: Border.all(color: AppColors.mustard, width: 2),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: _buildCamera(context),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.barcodeManualLabel,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey('barcode-manual-field'),
                        controller: _manualController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9\s-]'),
                          ),
                        ],
                        decoration: InputDecoration(
                          hintText: l10n.barcodeManualHint,
                          prefixIcon: const Icon(Icons.qr_code_2_outlined),
                          errorText: _showInvalid ? l10n.barcodeInvalid : null,
                        ),
                        onSubmitted: _submit,
                        onChanged: (_) {
                          if (_showInvalid) {
                            setState(() => _showInvalid = false);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      AppButton(
                        key: const ValueKey('barcode-manual-submit'),
                        label: l10n.barcodeManualButton,
                        icon: Icons.search,
                        onPressed: () => _submit(_manualController.text),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Localized camera failure (permission denied vs. no camera at all),
/// shown inside the preview frame; manual entry stays available.
class BarcodeCameraErrorView extends StatelessWidget {
  final MobileScannerErrorCode errorCode;

  const BarcodeCameraErrorView({super.key, required this.errorCode});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final denied = errorCode == MobileScannerErrorCode.permissionDenied;
    return Container(
      color: AppColors.textLight,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              denied
                  ? Icons.no_photography_outlined
                  : Icons.videocam_off_outlined,
              size: 48,
              color: AppColors.mustard,
            ),
            const SizedBox(height: 16),
            Text(
              denied
                  ? l10n.barcodePermissionDenied
                  : l10n.barcodeCameraUnavailable,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textDark),
            ),
          ],
        ),
      ),
    );
  }
}
