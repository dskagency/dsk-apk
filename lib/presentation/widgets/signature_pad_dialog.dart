import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:signature/signature.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/theme/app_theme.dart';

/// Full-featured finger/touch signature pad modal.
///
/// Supports:
/// - Drawing with a finger on mobile or mouse/touchpad on laptop/web
/// - Clear signature
/// - Sign again
/// - Save signature as crisp PNG bytes
class SignaturePadDialog extends StatefulWidget {
  final String title;
  final String ownerName;
  final String designation;
  final String companyName;

  const SignaturePadDialog({
    super.key,
    this.title = 'Owner Digital Signature',
    this.ownerName = AppDefaults.ownerName,
    this.designation = AppDefaults.designation,
    this.companyName = AppDefaults.companyName,
  });

  static Future<Uint8List?> show(
    BuildContext context, {
    String title = 'Owner Digital Signature',
    String ownerName = AppDefaults.ownerName,
    String designation = AppDefaults.designation,
    String companyName = AppDefaults.companyName,
  }) {
    return showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SignaturePadDialog(
        title: title,
        ownerName: ownerName,
        designation: designation,
        companyName: companyName,
      ),
    );
  }

  @override
  State<SignaturePadDialog> createState() => _SignaturePadDialogState();
}

class _SignaturePadDialogState extends State<SignaturePadDialog> {
  late final SignatureController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = SignatureController(
      penStrokeWidth: 3.2,
      penColor: const Color(0xFF1A237E), // Authentic blue-black ink pen look
      exportBackgroundColor: Colors.transparent,
      exportPenColor: const Color(0xFF1A237E),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_controller.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign inside the box before saving.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final pngBytes = await _controller.toPngBytes(height: 220);
      if (!mounted) return;
      Navigator.of(context).pop(pngBytes);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.draw_rounded,
                    color: AppTheme.primaryPink,
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.deepPink,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Sign using your finger or stylus inside the white box below.',
                style: TextStyle(fontSize: 15, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 14),
              Container(
                height: 220,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.primaryPink, width: 2),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Signature(
                      controller: _controller,
                      backgroundColor: Colors.white,
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 28,
                      child: IgnorePointer(
                        child: Container(
                          height: 1,
                          color: AppTheme.borderPink,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      bottom: 8,
                      child: IgnorePointer(
                        child: Text(
                          'Sign above the line',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textMuted.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: Column(
                  children: [
                    Text(
                      'For ${widget.companyName}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.deepPink,
                      ),
                    ),
                    Text(
                      widget.ownerName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textDark,
                      ),
                    ),
                    Text(
                      widget.designation,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.primaryPink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _saving ? null : () => _controller.clear(),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Clear / Re-sign'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_rounded),
                      label: const Text('Save Signature'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
