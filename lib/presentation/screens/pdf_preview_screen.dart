import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';
import 'package:dsk_bill_app/services/pdf_actions_service.dart';
import 'package:dsk_bill_app/services/pdf_generator.dart';

/// Full A4 PDF Preview screen implementing the check-before-printing workflow:
/// Verify complete bill -> Edit Bill -> Save Final Bill -> Print / Download / Share.
class PdfPreviewScreen extends StatefulWidget {
  final Bill bill;
  final VoidCallback? onEditBill;

  const PdfPreviewScreen({
    super.key,
    required this.bill,
    this.onEditBill,
  });

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  late Bill _currentBill;
  Uint8List? _pdfBytes;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _currentBill = widget.bill;
    _buildPdf();
  }

  Future<void> _buildPdf() async {
    try {
      final bytes = await PdfGenerator.generateBillPdf(_currentBill);
      if (!mounted) return;
      setState(() {
        _pdfBytes = bytes;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Failed to generate PDF: $e');
    }
  }

  Future<void> _runAction(Future<void> Function(Uint8List bytes) action) async {
    final messenger = ScaffoldMessenger.of(context);
    final bytes =
        _pdfBytes ?? await PdfGenerator.generateBillPdf(_currentBill);
    _pdfBytes = bytes;
    setState(() => _busy = true);
    try {
      await action(bytes);
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Action failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveFinalBill() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_currentBill.customerName.trim().isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content:
              Text('Tap Edit to enter the Customer Name before finalizing.'),
        ),
      );
      return;
    }
    if (_currentBill.customerPhone.trim().replaceAll(RegExp(r'\D'), '').length <
        10) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Tap Edit to enter a valid Customer Phone Number before finalizing.',
          ),
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final finalized = _currentBill.copyWith(
        isDraft: false,
        syncStatus: SyncStatus.pendingUpload,
        updatedAt: DateTime.now(),
      );
      final saved = await context.read<AppState>().saveBill(
            finalized,
            isNewBill: false,
          );
      if (!mounted) return;
      setState(() => _currentBill = saved);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Final cash bill ${saved.billNumber} saved!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not finalize bill: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _currentBill.isDraft
              ? 'Preview Draft ${_currentBill.billNumber}'
              : 'Cash Bill ${_currentBill.billNumber}',
        ),
        actions: [
          if (widget.onEditBill != null)
            TextButton.icon(
              onPressed: widget.onEditBill,
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Edit'),
            ),
        ],
      ),
      body: Column(
        children: [
          if (_currentBill.isDraft)
            Container(
              width: double.infinity,
              color: AppTheme.warningAmber.withValues(alpha: 0.14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: const Text(
                'DRAFT PREVIEW — Check all products, totals & date, then tap "Save Final Bill" or "Edit".',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.warningAmber,
                ),
              ),
            ),
          Expanded(
            child: _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: AppTheme.dangerRed),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : _pdfBytes == null
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 12),
                            Text(
                              'Generating pink A4 Cash Bill...',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.deepPink,
                              ),
                            ),
                          ],
                        ),
                      )
                    : PdfPreview(
                        build: (_) async => _pdfBytes!,
                        initialPageFormat: PdfPageFormat.a4,
                        canChangePageFormat: false,
                        canChangeOrientation: false,
                        canDebug: false,
                        useActions: false,
                        pdfFileName:
                            PdfActionsService.buildFileName(_currentBill),
                      ),
          ),
          // Action Buttons Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: const BoxDecoration(
              color: AppTheme.surfaceWhite,
              border: Border(
                top: BorderSide(color: AppTheme.borderPink, width: 1.5),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_currentBill.isDraft) ...[
                    ElevatedButton.icon(
                      onPressed: _busy ? null : _saveFinalBill,
                      icon: const Icon(Icons.check_circle_rounded),
                      label: const Text('Save Final Bill'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _runAction(
                                    (b) => PdfActionsService.sharePdf(
                                      b,
                                      _currentBill,
                                    ),
                                  ),
                          icon: const Icon(Icons.share_rounded),
                          label: const Text('Share / WhatsApp'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1B873F),
                            minimumSize: const Size.fromHeight(48),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _runAction(
                                    (b) => PdfActionsService.printPdf(
                                      b,
                                      _currentBill,
                                    ),
                                  ),
                          icon: const Icon(Icons.print_rounded),
                          label: const Text('Print Bill'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () {
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  _runAction((b) async {
                                    final saved = await PdfActionsService
                                        .saveOrDownloadPdf(b, _currentBill);
                                    if (!mounted) return;
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text('PDF saved: $saved'),
                                      ),
                                    );
                                  });
                                },
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('Download PDF'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
