import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/services/pdf_actions_service.dart';
import 'package:dsk_bill_app/services/pdf_generator.dart';

/// Displays the generated A4 portrait pink-and-white cash bill PDF with
/// senior-friendly buttons to Print, Save/Download, and Share (WhatsApp / apps).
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
  Uint8List? _pdfBytes;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _buildPdf();
  }

  Future<void> _buildPdf() async {
    try {
      final bytes = await PdfGenerator.generateBillPdf(widget.bill);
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
    final bytes = _pdfBytes ?? await PdfGenerator.generateBillPdf(widget.bill);
    _pdfBytes = bytes;
    setState(() => _busy = true);
    try {
      await action(bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Action failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Cash Bill ${widget.bill.billNumber}'),
        actions: [
          if (widget.onEditBill != null)
            IconButton(
              tooltip: 'Edit bill',
              onPressed: widget.onEditBill,
              icon: const Icon(Icons.edit_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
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
                        pdfFileName: PdfActionsService.buildFileName(widget.bill),
                      ),
          ),
          // Large action buttons bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: const BoxDecoration(
              color: AppTheme.surfaceWhite,
              border: Border(
                top: BorderSide(color: AppTheme.borderPink, width: 1.5),
              ),
            ),
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 560;
                  final printBtn = OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _runAction(
                              (b) => PdfActionsService.printPdf(b, widget.bill),
                            ),
                    icon: const Icon(Icons.print_rounded),
                    label: const Text('Print'),
                  );

                  final saveBtn = OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _runAction((b) async {
                              final saved =
                                  await PdfActionsService.saveOrDownloadPdf(
                                b,
                                widget.bill,
                              );
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('PDF saved: $saved')),
                              );
                            }),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Save PDF'),
                  );

                  final shareBtn = ElevatedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _runAction(
                              (b) => PdfActionsService.sharePdf(b, widget.bill),
                            ),
                    icon: const Icon(Icons.share_rounded),
                    label: const Text('Share / WhatsApp'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B873F),
                    ),
                  );

                  if (wide) {
                    return Row(
                      children: [
                        Expanded(child: printBtn),
                        const SizedBox(width: 10),
                        Expanded(child: saveBtn),
                        const SizedBox(width: 10),
                        Expanded(flex: 2, child: shareBtn),
                      ],
                    );
                  }

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      shareBtn,
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: printBtn),
                          const SizedBox(width: 10),
                          Expanded(child: saveBtn),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
