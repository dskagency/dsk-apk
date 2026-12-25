import 'dart:io';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/core/utils/date_formatter.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';

/// Handles saving, downloading, printing, and sharing (WhatsApp & other apps)
/// of generated DSK Agency PDF cash bills across Android, iOS, and Web.
class PdfActionsService {
  PdfActionsService._();

  static String buildFileName(Bill bill) {
    final safeNo = bill.billNumber
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    final safeCust = bill.customerName
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    final trimmedCust =
        safeCust.length > 20 ? safeCust.substring(0, 20) : safeCust;
    if (trimmedCust.isEmpty) {
      return 'DSK_CashBill_${safeNo.isEmpty ? "bill" : safeNo}.pdf';
    }
    return 'DSK_CashBill_${safeNo}_$trimmedCust.pdf';
  }

  static String buildShareCaption(Bill bill) {
    final phoneLine = bill.businessPhone.trim().isNotEmpty
        ? '\nPhone: ${bill.businessPhone.trim()}'
        : '';
    return '${bill.companyName}\n'
        'CASH BILL - ${bill.billNumber}\n'
        'Date: ${DateFormatter.formatBillDate(bill.billDate)}\n'
        'Customer: ${bill.customerName}\n'
        'Total Amount: ${CurrencyFormatter.formatPdf(bill.grandTotal)}'
        '$phoneLine\n'
        'Website: ${bill.website}';
  }

  /// Opens the native print dialog (or browser print preview on Web).
  static Future<void> printPdf(Uint8List pdfBytes, Bill bill) async {
    await Printing.layoutPdf(
      name: buildFileName(bill),
      format: PdfPageFormat.a4,
      onLayout: (_) async => pdfBytes,
    );
  }

  /// Saves/downloads the PDF file on Android, iOS, or Web.
  static Future<String> saveOrDownloadPdf(
    Uint8List pdfBytes,
    Bill bill,
  ) async {
    final fileName = buildFileName(bill);
    if (kIsWeb) {
      await FileSaver.instance.saveFile(
        name: fileName.replaceAll('.pdf', ''),
        bytes: pdfBytes,
        ext: 'pdf',
        mimeType: MimeType.pdf,
      );
      return fileName;
    }

    // Mobile: write to app documents directory and prompt system save dialog
    final docsDir = await getApplicationDocumentsDirectory();
    final savedFile = File('${docsDir.path}/$fileName');
    await savedFile.writeAsBytes(pdfBytes, flush: true);

    try {
      await FileSaver.instance.saveAs(
        name: fileName.replaceAll('.pdf', ''),
        bytes: pdfBytes,
        ext: 'pdf',
        mimeType: MimeType.pdf,
      );
    } catch (_) {
      // Fallback already persisted inside app documents directory.
    }
    return savedFile.path;
  }

  /// Shares the PDF via WhatsApp or any installed app using the native share sheet.
  static Future<void> sharePdf(Uint8List pdfBytes, Bill bill) async {
    final fileName = buildFileName(bill);
    final caption = buildShareCaption(bill);

    if (kIsWeb) {
      await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/$fileName');
    await tempFile.writeAsBytes(pdfBytes, flush: true);

    await Share.shareXFiles(
      <XFile>[
        XFile(tempFile.path, mimeType: 'application/pdf', name: fileName),
      ],
      subject: '${bill.companyName} - Cash Bill ${bill.billNumber}',
      text: caption,
    );
  }
}
