import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';

/// Cross-platform barcode scanner dialog.
///
/// - On Android / iOS: uses the device camera via `mobile_scanner` with torch toggle.
/// - On Desktop / Web / devices without camera: lets the user scan using a
///   USB / Bluetooth barcode scanner (keyboard wedge input) or type manually.
class BarcodeScannerDialog extends StatefulWidget {
  final String title;

  const BarcodeScannerDialog({
    super.key,
    this.title = 'Scan Product Barcode',
  });

  static Future<String?> show(
    BuildContext context, {
    String title = 'Scan Product Barcode',
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => BarcodeScannerDialog(title: title),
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

  @override
  void initState() {
    super.initState();
    if (_supportsCamera) {
      _scannerCtrl = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        facing: CameraFacing.back,
      );
    } else {
      // Auto-focus keyboard input so USB/Bluetooth barcode scanners work immediately.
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
                  const Icon(
                    Icons.qr_code_scanner_rounded,
                    color: AppTheme.primaryPink,
                    size: 28,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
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
                                  'Camera unavailable (${error.errorCode.name}).\nUse USB / Bluetooth scanner or type the barcode below.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            );
                          },
                        ),
                        Center(
                          child: Container(
                            width: 210,
                            height: 110,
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
                  child: const Row(
                    children: [
                      Icon(Icons.usb_rounded, color: AppTheme.deepPink),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Ready for USB / Bluetooth barcode scanner input, or type the barcode manually below.',
                          style: TextStyle(fontSize: 14),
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
                decoration: const InputDecoration(
                  labelText: 'USB / Bluetooth Scanner or Manual Barcode',
                  hintText: 'Scan or type barcode and press Enter',
                  prefixIcon: Icon(Icons.barcode_reader),
                ),
                onSubmitted: _returnCode,
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () => _returnCode(_manualCtrl.text),
                icon: const Icon(Icons.search_rounded),
                label: const Text('Use Barcode'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
