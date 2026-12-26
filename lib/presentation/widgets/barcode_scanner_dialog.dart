import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';

enum ScanMode {
  barcode,
  qr,
}

/// Cross-platform camera & external USB/Bluetooth scanner dialog.
///
/// Supports separate **Barcode** and **QR Code** scanning modes cleanly.
class BarcodeScannerDialog extends StatefulWidget {
  final ScanMode mode;
  final String? titleOverride;

  const BarcodeScannerDialog({
    super.key,
    this.mode = ScanMode.barcode,
    this.titleOverride,
  });

  static Future<String?> show(
    BuildContext context, {
    ScanMode mode = ScanMode.barcode,
    String? title,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => BarcodeScannerDialog(
        mode: mode,
        titleOverride: title,
      ),
    );
  }

  @override
  State<BarcodeScannerDialog> createState() => _BarcodeScannerDialogState();
}

class _BarcodeScannerDialogState extends State<BarcodeScannerDialog> {
  final TextEditingController _manualCtrl = TextEditingController();
  final FocusNode _manualFocus = FocusNode();
  MobileScannerController? _scannerCtrl;
  bool _handled = false;
  bool _torchOn = false;

  bool get _supportsCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool get _isQr => widget.mode == ScanMode.qr;

  @override
  void initState() {
    super.initState();
    if (_supportsCamera) {
      _scannerCtrl = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        facing: CameraFacing.back,
        formats: _isQr
            ? const [BarcodeFormat.qrCode]
            : const [
                BarcodeFormat.ean13,
                BarcodeFormat.ean8,
                BarcodeFormat.upcA,
                BarcodeFormat.upcE,
                BarcodeFormat.code128,
                BarcodeFormat.code39,
                BarcodeFormat.code93,
                BarcodeFormat.codabar,
                BarcodeFormat.itf,
              ],
      );
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _manualFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _scannerCtrl?.dispose();
    _manualCtrl.dispose();
    _manualFocus.dispose();
    super.dispose();
  }

  void _returnCode(String raw) {
    final code = raw.trim();
    if (code.isEmpty || _handled) return;
    _handled = true;
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.titleOverride ??
        (_isQr ? 'Scan Product QR Code' : 'Scan Product Barcode');

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    _isQr
                        ? Icons.qr_code_2_rounded
                        : Icons.qr_code_scanner_rounded,
                    color: AppTheme.primaryPink,
                    size: 28,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.deepPink,
                      ),
                    ),
                  ),
                  if (_scannerCtrl != null)
                    IconButton(
                      tooltip: 'Toggle flash',
                      icon: Icon(
                        _torchOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        color: _torchOn
                            ? AppTheme.brandGold
                            : AppTheme.textMuted,
                      ),
                      onPressed: () async {
                        await _scannerCtrl?.toggleTorch();
                        if (!mounted) return;
                        setState(() => _torchOn = !_torchOn);
                      },
                    ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_scannerCtrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: 240,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        MobileScanner(
                          controller: _scannerCtrl!,
                          onDetect: (capture) {
                            for (final barcode in capture.barcodes) {
                              final value = barcode.rawValue;
                              if (value != null && value.trim().isNotEmpty) {
                                _returnCode(value);
                                break;
                              }
                            }
                          },
                          errorBuilder: (context, error, _) {
                            return Container(
                              color: AppTheme.brandBlack,
                              padding: const EdgeInsets.all(16),
                              child: Center(
                                child: Text(
                                  'Camera unavailable (${error.errorCode.name}).\nUse external scanner or paste the code below.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            );
                          },
                        ),
                        Center(
                          child: Container(
                            width: _isQr ? 170 : 220,
                            height: _isQr ? 170 : 105,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: AppTheme.brandGold,
                                width: 2.5,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.softPink,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.usb_rounded, color: AppTheme.deepPink),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _isQr
                              ? 'Scan QR using an external scanner or paste decoded QR text below.'
                              : 'Ready for USB / Bluetooth barcode scanner input, or type barcode below.',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _manualCtrl,
                focusNode: _manualFocus,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: _isQr
                      ? 'QR Text / Product Identifier'
                      : 'USB / Bluetooth Scanner or Barcode',
                  hintText: _isQr
                      ? 'Paste QR content or identifier'
                      : 'Scan or type barcode and press Enter',
                  prefixIcon: Icon(
                    _isQr ? Icons.qr_code_2_rounded : Icons.barcode_reader,
                  ),
                ),
                onSubmitted: _returnCode,
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () => _returnCode(_manualCtrl.text),
                icon: const Icon(Icons.search_rounded),
                label: Text(_isQr ? 'Decode QR' : 'Use Barcode'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
