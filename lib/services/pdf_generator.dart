import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/utils/amount_in_words.dart';
import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/core/utils/date_formatter.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/services/logo_loader.dart';

/// Generates a professional, traditional pink-and-white A4 portrait CASH BILL
/// for DSK AGENCY IT & SECURITY SOLUTION.
///
/// Strictly GST-free: never displays GST, CGST, SGST, IGST, GSTIN, or tax rows.
class PdfGenerator {
  PdfGenerator._();

  // Traditional printed pink cash bill color palette
  static const PdfColor _deepPink = PdfColor.fromInt(0xFF9C1148);
  static const PdfColor _primaryPink = PdfColor.fromInt(0xFFC2185B);
  static const PdfColor _headerTint = PdfColor.fromInt(0xFFFBE4EC);
  static const PdfColor _zebraTint = PdfColor.fromInt(0xFFFFF5F8);
  static const PdfColor _borderPink = PdfColor.fromInt(0xFFD45A88);
  static const PdfColor _lightRule = PdfColor.fromInt(0xFFF1B3C9);
  static const PdfColor _goldAccent = PdfColor.fromInt(0xFFC8A22B);
  static const PdfColor _textDark = PdfColor.fromInt(0xFF1F1A1C);
  static const PdfColor _textMuted = PdfColor.fromInt(0xFF5A4950);

  /// Generates the PDF bytes for [bill].
  ///
  /// Pass [logoBytesOverride] in tests or custom previews; otherwise loads the
  /// unmodified original logo from `assets/images/dsk_logo.*`.
  static Future<Uint8List> generateBillPdf(
    Bill bill, {
    Uint8List? logoBytesOverride,
  }) async {
    final logoBytes = logoBytesOverride ?? await LogoLoader.loadBytes();
    final signatureBytes = bill.signatureBytes;

    final pw.MemoryImage? logoImage =
        logoBytes != null && logoBytes.isNotEmpty
            ? pw.MemoryImage(logoBytes)
            : null;
    final pw.MemoryImage? signatureImage =
        signatureBytes != null && signatureBytes.isNotEmpty
            ? pw.MemoryImage(signatureBytes)
            : null;

    final doc = pw.Document(
      title: 'CASH BILL ${bill.billNumber} - ${bill.companyName}',
      author: bill.ownerName,
      creator: AppDefaults.companyName,
    );

    final filledItems = bill.items.where((e) => e.hasContent).toList();
    // Ensure a balanced, traditional full-page bill appearance.
    const int minVisibleRows = 12;
    final int emptyRows = filledItems.length < minVisibleRows
        ? minVisibleRows - filledItems.length
        : 0;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (context) {
          return pw.Container(
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              border: pw.Border.all(color: _deepPink, width: 2.0),
            ),
            padding: const pw.EdgeInsets.all(4),
            child: pw.Container(
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
                border: pw.Border.all(color: _borderPink, width: 0.9),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(bill, logoImage),
                  _buildBillHeadingBar(),
                  _buildMetaAndCustomerSection(bill),
                  pw.Expanded(
                    child: _buildItemsTable(filledItems, emptyRows),
                  ),
                  _buildGrandTotalBand(bill),
                  _buildAmountInWordsBand(bill),
                  _buildFooterAndSignature(bill, signatureImage),
                  _buildWebsiteFooterBar(bill),
                ],
              ),
            ),
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildHeader(Bill bill, pw.MemoryImage? logoImage) {
    final hasPhone = bill.businessPhone.trim().isNotEmpty;

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: const pw.BoxDecoration(
        color: _zebraTint,
        border: pw.Border(
          bottom: pw.BorderSide(color: _deepPink, width: 1.5),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (logoImage != null) ...[
            pw.Container(
              width: 80,
              height: 80,
              padding: const pw.EdgeInsets.all(2),
              decoration: pw.BoxDecoration(
                color: PdfColors.black,
                border: pw.Border.all(color: _goldAccent, width: 1.6),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Center(
                child: pw.Image(logoImage, fit: pw.BoxFit.contain),
              ),
            ),
            pw.SizedBox(width: 14),
          ],
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: logoImage != null
                  ? pw.CrossAxisAlignment.start
                  : pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  bill.companyName.toUpperCase(),
                  textAlign: logoImage != null
                      ? pw.TextAlign.left
                      : pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: _deepPink,
                    letterSpacing: 0.6,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  bill.ownerName,
                  style: pw.TextStyle(
                    fontSize: 11.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _textDark,
                  ),
                ),
                pw.SizedBox(height: 1),
                pw.Text(
                  bill.designation,
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _primaryPink,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  bill.businessAddress,
                  textAlign: logoImage != null
                      ? pw.TextAlign.left
                      : pw.TextAlign.center,
                  style: const pw.TextStyle(
                    fontSize: 9.2,
                    color: _textMuted,
                    lineSpacing: 1.5,
                  ),
                ),
                if (hasPhone) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Phone: ${bill.businessPhone.trim()}',
                    style: pw.TextStyle(
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _textDark,
                    ),
                  ),
                ],
                pw.SizedBox(height: 2),
                pw.Text(
                  'Web: ${bill.website}',
                  style: const pw.TextStyle(
                    fontSize: 8.8,
                    color: _deepPink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildBillHeadingBar() {
    return pw.Container(
      color: _primaryPink,
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Center(
        child: pw.Text(
          AppDefaults.billHeading,
          style: pw.TextStyle(
            fontSize: 13.5,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
            letterSpacing: 3.0,
          ),
        ),
      ),
    );
  }

  static pw.Widget _buildMetaAndCustomerSection(Bill bill) {
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _deepPink, width: 1.2),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          // Customer details (left ~64%)
          pw.Expanded(
            flex: 64,
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  right: pw.BorderSide(color: _borderPink, width: 1.0),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'BILL TO / CUSTOMER DETAILS',
                    style: pw.TextStyle(
                      fontSize: 8.2,
                      fontWeight: pw.FontWeight.bold,
                      color: _primaryPink,
                      letterSpacing: 0.7,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    bill.customerName.trim().isEmpty
                        ? '-'
                        : bill.customerName.trim(),
                    style: pw.TextStyle(
                      fontSize: 11.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _textDark,
                    ),
                  ),
                  if (bill.customerAddress.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 2.5),
                    pw.Text(
                      bill.customerAddress.trim(),
                      style: const pw.TextStyle(
                        fontSize: 9.5,
                        color: _textMuted,
                        lineSpacing: 1.6,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Bill Number & Date (right ~36%)
          pw.Expanded(
            flex: 36,
            child: pw.Container(
              color: _zebraTint,
              padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  _metaLine('Bill No.', bill.billNumber, emphasize: true),
                  pw.SizedBox(height: 6),
                  _metaLine('Date', DateFormatter.formatBillDate(bill.billDate)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _metaLine(
    String label,
    String value, {
    bool emphasize = false,
  }) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 48,
          child: pw.Text(
            '$label:',
            style: pw.TextStyle(
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              color: _primaryPink,
            ),
          ),
        ),
        pw.Expanded(
          child: pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: emphasize ? 11.5 : 10,
              fontWeight: pw.FontWeight.bold,
              color: emphasize ? _deepPink : _textDark,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildItemsTable(
    List<BillItem> items,
    int emptyRows,
  ) {
    final rows = <pw.TableRow>[];

    // Pink column header row
    rows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _headerTint),
        children: [
          _headerCell('S.No', align: pw.TextAlign.center),
          _headerCell('Particulars / Description of Work'),
          _headerCell('Qty', align: pw.TextAlign.center),
          _headerCell('Rate (Rs.)', align: pw.TextAlign.right),
          _headerCell('Amount (Rs.)', align: pw.TextAlign.right),
        ],
      ),
    );

    // Populated item rows
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final isEven = i.isEven;
      final qtyText = item.isManualAmount || item.quantity == null
          ? '-'
          : CurrencyFormatter.formatQuantity(item.quantity!);
      final rateText = item.isManualAmount || item.rate == null
          ? '-'
          : CurrencyFormatter.formatAmountOnly(item.rate!);

      rows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: isEven ? PdfColors.white : _zebraTint,
          ),
          children: [
            _dataCell('${i + 1}', align: pw.TextAlign.center),
            _dataCell(item.description.trim()),
            _dataCell(qtyText, align: pw.TextAlign.center),
            _dataCell(rateText, align: pw.TextAlign.right),
            _dataCell(
              CurrencyFormatter.formatAmountOnly(item.amount),
              align: pw.TextAlign.right,
              bold: true,
            ),
          ],
        ),
      );
    }

    // Traditional filler rows for clean printed balance
    for (var j = 0; j < emptyRows; j++) {
      rows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: (items.length + j).isEven ? PdfColors.white : _zebraTint,
          ),
          children: [
            _dataCell(' ', minHeight: 22),
            _dataCell(' ', minHeight: 22),
            _dataCell(' ', minHeight: 22),
            _dataCell(' ', minHeight: 22),
            _dataCell(' ', minHeight: 22),
          ],
        ),
      );
    }

    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(36),
        1: pw.FlexColumnWidth(4.5),
        2: pw.FixedColumnWidth(52),
        3: pw.FixedColumnWidth(76),
        4: pw.FixedColumnWidth(88),
      },
      border: const pw.TableBorder(
        horizontalInside: pw.BorderSide(color: _lightRule, width: 0.6),
        verticalInside: pw.BorderSide(color: _borderPink, width: 0.8),
        bottom: pw.BorderSide(color: _deepPink, width: 1.2),
      ),
      children: rows,
    );
  }

  static pw.Widget _headerCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 9.2,
          fontWeight: pw.FontWeight.bold,
          color: _deepPink,
        ),
      ),
    );
  }

  static pw.Widget _dataCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
    bool bold = false,
    double minHeight = 0,
  }) {
    return pw.Container(
      constraints: pw.BoxConstraints(minHeight: minHeight),
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6.5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 9.6,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: _textDark,
          lineSpacing: 1.5,
        ),
      ),
    );
  }

  static pw.Widget _buildGrandTotalBand(Bill bill) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: const pw.BoxDecoration(
        color: _headerTint,
        border: pw.Border(
          bottom: pw.BorderSide(color: _borderPink, width: 1.0),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.end,
        children: [
          pw.Text(
            'GRAND TOTAL',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _deepPink,
              letterSpacing: 1.0,
            ),
          ),
          pw.SizedBox(width: 18),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              border: pw.Border.all(color: _deepPink, width: 1.4),
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Text(
              CurrencyFormatter.formatPdf(bill.grandTotal),
              style: pw.TextStyle(
                fontSize: 13.5,
                fontWeight: pw.FontWeight.bold,
                color: _deepPink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildAmountInWordsBand(Bill bill) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: const pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border(
          bottom: pw.BorderSide(color: _borderPink, width: 0.9),
        ),
      ),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: 'Amount in Words: ',
              style: pw.TextStyle(
                fontSize: 9.2,
                fontWeight: pw.FontWeight.bold,
                color: _primaryPink,
              ),
            ),
            pw.TextSpan(
              text: AmountInWords.convert(bill.grandTotal),
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _textDark,
                fontStyle: pw.FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildFooterAndSignature(
    Bill bill,
    pw.MemoryImage? signatureImage,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.fromLTRB(12, 12, 14, 10),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          // Left notes block
          pw.Expanded(
            flex: 52,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Thank you for your business!',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _deepPink,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'E. & O.E. This is a cash bill issued by ${bill.companyName}.',
                  style: const pw.TextStyle(
                    fontSize: 8.2,
                    color: _textMuted,
                    lineSpacing: 1.4,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 16),
          // Right owner signature block
          pw.Expanded(
            flex: 48,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  'For ${bill.companyName}',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _deepPink,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Container(
                  height: 54,
                  width: double.infinity,
                  alignment: pw.Alignment.center,
                  child: signatureImage != null
                      ? pw.Image(
                          signatureImage,
                          height: 50,
                          fit: pw.BoxFit.contain,
                        )
                      : pw.SizedBox(height: 50),
                ),
                pw.Container(
                  width: 170,
                  height: 0.9,
                  color: _borderPink,
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  bill.ownerName,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 9.8,
                    fontWeight: pw.FontWeight.bold,
                    color: _textDark,
                  ),
                ),
                pw.Text(
                  bill.designation,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 8.8,
                    fontWeight: pw.FontWeight.bold,
                    color: _primaryPink,
                  ),
                ),
                pw.Text(
                  AppDefaults.signatureLabel,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(
                    fontSize: 8.2,
                    color: _textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildWebsiteFooterBar(Bill bill) {
    return pw.Container(
      color: _primaryPink,
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            bill.companyName,
            style: pw.TextStyle(
              fontSize: 7.8,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.UrlLink(
            destination: bill.website,
            child: pw.Text(
              bill.website,
              style: const pw.TextStyle(
                fontSize: 8.0,
                color: PdfColors.white,
                decoration: pw.TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
