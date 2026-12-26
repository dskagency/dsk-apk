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
/// Key guarantees:
/// - Exact original business header & unmodified circular DSK logo preserved.
/// - Tabular layout matching reference: Sl. No. | Product Description | Warranty | QTY | Rate | Amount
/// - Uses `pw.MultiPage` and `pw.Table` (never `CrossAxisAlignment.stretch`
///   inside unbounded height) so products ALWAYS render cleanly across pages.
/// - Strictly GST-free and contains ZERO bank details.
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
  /// Uses [logoBytesOverride] if provided, then the bill's saved custom logo
  /// override (if owner manually customized it), and otherwise ALWAYS loads the
  /// exact unmodified original logo from `assets/images/dsk_logo.*`.
  static Future<Uint8List> generateBillPdf(
    Bill bill, {
    Uint8List? logoBytesOverride,
  }) async {
    final logoBytes = logoBytesOverride ??
        bill.customLogoBytes ??
        await LogoLoader.loadBytes();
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
    final dayName = DateFormatter.formatDayName(bill.billDate);
    final dateText = DateFormatter.formatBillDate(bill.billDate);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(20, 20, 20, 26),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _buildHeader(bill, logoImage),
            _buildBillHeadingBar(),
            if (context.pageNumber == 1)
              _buildMetaAndCustomerTable(bill, dateText, dayName)
            else
              _buildContinuationMetaBar(bill, dateText, dayName),
          ],
        ),
        footer: (context) => _buildWebsiteFooterBar(
          bill,
          context.pageNumber,
          context.pagesCount,
        ),
        build: (context) => [
          _buildProductTable(filledItems),
          _buildTableTotalRow(bill),
          _buildGrandTotalBand(bill),
          _buildAmountInWordsBand(bill),
          pw.SizedBox(height: 10),
          _buildFooterAndSignature(bill, signatureImage),
        ],
      ),
    );

    return doc.save();
  }

  /// Exact business header matching the live DSK Agency bill screenshot.
  static pw.Widget _buildHeader(Bill bill, pw.MemoryImage? logoImage) {
    final hasPhone = bill.businessPhone.trim().isNotEmpty;

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: const pw.BoxDecoration(
        color: _zebraTint,
        border: pw.Border(
          top: pw.BorderSide(color: _deepPink, width: 2.0),
          left: pw.BorderSide(color: _deepPink, width: 2.0),
          right: pw.BorderSide(color: _deepPink, width: 2.0),
          bottom: pw.BorderSide(color: _deepPink, width: 1.5),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (logoImage != null) ...[
            pw.Container(
              width: 78,
              height: 78,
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
                    fontSize: 17.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _deepPink,
                    letterSpacing: 0.5,
                  ),
                ),
                pw.SizedBox(height: 2.5),
                pw.Text(
                  bill.ownerName,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: _textDark,
                  ),
                ),
                pw.SizedBox(height: 1),
                pw.Text(
                  bill.designation,
                  style: pw.TextStyle(
                    fontSize: 9.8,
                    fontWeight: pw.FontWeight.bold,
                    color: _primaryPink,
                  ),
                ),
                pw.SizedBox(height: 3.5),
                pw.Text(
                  bill.businessAddress,
                  textAlign: logoImage != null
                      ? pw.TextAlign.left
                      : pw.TextAlign.center,
                  style: const pw.TextStyle(
                    fontSize: 9.0,
                    color: _textMuted,
                    lineSpacing: 1.4,
                  ),
                ),
                if (hasPhone) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Phone: ${bill.businessPhone.trim()}',
                    style: pw.TextStyle(
                      fontSize: 9.3,
                      fontWeight: pw.FontWeight.bold,
                      color: _textDark,
                    ),
                  ),
                ],
                pw.SizedBox(height: 1.5),
                pw.Text(
                  'Web: ${bill.website}',
                  style: const pw.TextStyle(
                    fontSize: 8.6,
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
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      decoration: const pw.BoxDecoration(
        color: _primaryPink,
        border: pw.Border(
          left: pw.BorderSide(color: _deepPink, width: 2.0),
          right: pw.BorderSide(color: _deepPink, width: 2.0),
        ),
      ),
      child: pw.Center(
        child: pw.Text(
          AppDefaults.billHeading,
          style: pw.TextStyle(
            fontSize: 13.0,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
            letterSpacing: 3.0,
          ),
        ),
      ),
    );
  }

  /// Uses `pw.Table` instead of `pw.Row(stretch)` to guarantee rock-solid
  /// height calculation in `dart_pdf` on every Android/iOS/Web viewer.
  static pw.Widget _buildMetaAndCustomerTable(
    Bill bill,
    String dateText,
    String dayName,
  ) {
    return pw.Table(
      columnWidths: const {
        0: pw.FlexColumnWidth(62),
        1: pw.FlexColumnWidth(38),
      },
      border: const pw.TableBorder(
        left: pw.BorderSide(color: _deepPink, width: 2.0),
        right: pw.BorderSide(color: _deepPink, width: 2.0),
        bottom: pw.BorderSide(color: _deepPink, width: 1.2),
        verticalInside: pw.BorderSide(color: _borderPink, width: 1.0),
      ),
      children: [
        pw.TableRow(
          children: [
            // Customer details cell
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              color: PdfColors.white,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'BILL TO / CUSTOMER DETAILS',
                    style: pw.TextStyle(
                      fontSize: 8.0,
                      fontWeight: pw.FontWeight.bold,
                      color: _primaryPink,
                      letterSpacing: 0.6,
                    ),
                  ),
                  pw.SizedBox(height: 3.5),
                  pw.Text(
                    bill.customerName.trim().isEmpty
                        ? '-'
                        : bill.customerName.trim(),
                    style: pw.TextStyle(
                      fontSize: 11.2,
                      fontWeight: pw.FontWeight.bold,
                      color: _textDark,
                    ),
                  ),
                  if (bill.customerAddress.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 2.5),
                    pw.Text(
                      bill.customerAddress.trim(),
                      style: const pw.TextStyle(
                        fontSize: 9.2,
                        color: _textMuted,
                        lineSpacing: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Bill No., Date & Day cell
            pw.Container(
              color: _zebraTint,
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _metaLine('Bill No.', bill.billNumber, emphasize: true),
                  pw.SizedBox(height: 4),
                  _metaLine('Date', dateText),
                  pw.SizedBox(height: 4),
                  _metaLine('Day', dayName),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildContinuationMetaBar(
    Bill bill,
    String dateText,
    String dayName,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: const pw.BoxDecoration(
        color: _zebraTint,
        border: pw.Border(
          left: pw.BorderSide(color: _deepPink, width: 2.0),
          right: pw.BorderSide(color: _deepPink, width: 2.0),
          bottom: pw.BorderSide(color: _deepPink, width: 1.0),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Bill No.: ${bill.billNumber}  (Continued)',
            style: pw.TextStyle(
              fontSize: 9.2,
              fontWeight: pw.FontWeight.bold,
              color: _deepPink,
            ),
          ),
          pw.Text(
            'Date: $dateText  |  Day: $dayName',
            style: const pw.TextStyle(fontSize: 8.8, color: _textMuted),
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
          width: 44,
          child: pw.Text(
            '$label:',
            style: pw.TextStyle(
              fontSize: 9.2,
              fontWeight: pw.FontWeight.bold,
              color: _primaryPink,
            ),
          ),
        ),
        pw.Expanded(
          child: pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: emphasize ? 11.2 : 9.6,
              fontWeight: pw.FontWeight.bold,
              color: emphasize ? _deepPink : _textDark,
            ),
          ),
        ),
      ],
    );
  }

  /// Exact 6-column product table matching the user's attached reference:
  /// `Sl. No. | Product Description | Warranty | QTY | Rate | Amount`
  static pw.Widget _buildProductTable(List<BillItem> items) {
    final rows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: _headerTint),
        children: [
          _headerCell('Sl.\nNo.', align: pw.TextAlign.center),
          _headerCell('Product Description'),
          _headerCell('Warranty', align: pw.TextAlign.center),
          _headerCell('QTY', align: pw.TextAlign.center),
          _headerCell('Rate (Rs.)', align: pw.TextAlign.right),
          _headerCell('Amount (Rs.)', align: pw.TextAlign.right),
        ],
      ),
    ];

    if (items.isEmpty) {
      rows.add(
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.white),
          children: [
            _dataCell('-', align: pw.TextAlign.center),
            _dataCell('No products entered'),
            _dataCell('-', align: pw.TextAlign.center),
            _dataCell('-', align: pw.TextAlign.center),
            _dataCell('-', align: pw.TextAlign.right),
            _dataCell('0.00', align: pw.TextAlign.right),
          ],
        ),
      );
    } else {
      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        final descriptionText = item.description.trim().isEmpty
            ? '-'
            : item.description.trim();
        final warrantyText =
            item.warranty.trim().isEmpty ? '-' : item.warranty.trim();
        final qtyText = item.isManualAmount || item.quantity == null
            ? '-'
            : CurrencyFormatter.formatQuantity(item.quantity!);
        final rateText = item.isManualAmount || item.rate == null
            ? '-'
            : CurrencyFormatter.formatAmountOnly(item.rate!);

        rows.add(
          pw.TableRow(
            decoration: pw.BoxDecoration(
              color: i.isEven ? PdfColors.white : _zebraTint,
            ),
            children: [
              _dataCell('${i + 1}', align: pw.TextAlign.center),
              _dataCell(descriptionText),
              _dataCell(warrantyText, align: pw.TextAlign.center),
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

      // Add a small number of subtle ruled rows only for very short bills so
      // printed single-page bills look balanced without ever hiding real items.
      if (items.length < 6) {
        final extras = 6 - items.length;
        for (var j = 0; j < extras; j++) {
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
                _dataCell(' ', minHeight: 22),
              ],
            ),
          );
        }
      }
    }

    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(32),
        1: pw.FlexColumnWidth(4.2),
        2: pw.FixedColumnWidth(68),
        3: pw.FixedColumnWidth(42),
        4: pw.FixedColumnWidth(68),
        5: pw.FixedColumnWidth(78),
      },
      border: const pw.TableBorder(
        left: pw.BorderSide(color: _deepPink, width: 2.0),
        right: pw.BorderSide(color: _deepPink, width: 2.0),
        top: pw.BorderSide(color: _deepPink, width: 0.8),
        bottom: pw.BorderSide(color: _deepPink, width: 1.0),
        horizontalInside: pw.BorderSide(color: _lightRule, width: 0.7),
        verticalInside: pw.BorderSide(color: _borderPink, width: 0.8),
      ),
      children: rows,
    );
  }

  /// Table-aligned TOTAL row matching the user's attached reference image.
  static pw.Widget _buildTableTotalRow(Bill bill) {
    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(32),
        1: pw.FlexColumnWidth(4.2),
        2: pw.FixedColumnWidth(68),
        3: pw.FixedColumnWidth(42),
        4: pw.FixedColumnWidth(68),
        5: pw.FixedColumnWidth(78),
      },
      border: const pw.TableBorder(
        left: pw.BorderSide(color: _deepPink, width: 2.0),
        right: pw.BorderSide(color: _deepPink, width: 2.0),
        bottom: pw.BorderSide(color: _deepPink, width: 1.2),
        verticalInside: pw.BorderSide(color: _borderPink, width: 0.8),
      ),
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _headerTint),
          children: [
            _dataCell(' '),
            _dataCell(' '),
            _dataCell(' '),
            _dataCell(' '),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 7,
              ),
              child: pw.Text(
                'TOTAL',
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  fontSize: 10.2,
                  fontWeight: pw.FontWeight.bold,
                  color: _deepPink,
                ),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 7,
              ),
              child: pw.Text(
                CurrencyFormatter.formatAmountOnly(bill.grandTotal),
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  fontSize: 10.6,
                  fontWeight: pw.FontWeight.bold,
                  color: _deepPink,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _headerCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 7),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8.8,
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
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6.5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 9.2,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: _textDark,
          lineSpacing: 1.45,
        ),
      ),
    );
  }

  static pw.Widget _buildGrandTotalBand(Bill bill) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: const pw.BoxDecoration(
        color: _zebraTint,
        border: pw.Border(
          left: pw.BorderSide(color: _deepPink, width: 2.0),
          right: pw.BorderSide(color: _deepPink, width: 2.0),
          bottom: pw.BorderSide(color: _borderPink, width: 0.9),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.end,
        children: [
          pw.Text(
            'GRAND TOTAL',
            style: pw.TextStyle(
              fontSize: 11.5,
              fontWeight: pw.FontWeight.bold,
              color: _deepPink,
              letterSpacing: 0.9,
            ),
          ),
          pw.SizedBox(width: 14),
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
                fontSize: 13.0,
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
          left: pw.BorderSide(color: _deepPink, width: 2.0),
          right: pw.BorderSide(color: _deepPink, width: 2.0),
          bottom: pw.BorderSide(color: _deepPink, width: 1.5),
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

  /// Owner signature block (NO bank details anywhere).
  static pw.Widget _buildFooterAndSignature(
    Bill bill,
    pw.MemoryImage? signatureImage,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _borderPink, width: 1.0),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Expanded(
            flex: 52,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Thank you for your business!',
                  style: pw.TextStyle(
                    fontSize: 10.2,
                    fontWeight: pw.FontWeight.bold,
                    color: _deepPink,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'E. & O.E. Cash bill issued by ${bill.companyName}.',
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
          pw.Expanded(
            flex: 48,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  'For ${bill.companyName}',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 9.2,
                    fontWeight: pw.FontWeight.bold,
                    color: _deepPink,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Container(
                  height: 48,
                  width: double.infinity,
                  alignment: pw.Alignment.center,
                  child: signatureImage != null
                      ? pw.Image(
                          signatureImage,
                          height: 46,
                          fit: pw.BoxFit.contain,
                        )
                      : pw.Text(
                          bill.ownerName.split(' ').take(2).join(' '),
                          style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                            fontStyle: pw.FontStyle.italic,
                            color: const PdfColor.fromInt(0xFF1A237E),
                          ),
                        ),
                ),
                pw.Container(
                  width: 168,
                  height: 0.9,
                  color: _borderPink,
                ),
                pw.SizedBox(height: 3.5),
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

  static pw.Widget _buildWebsiteFooterBar(
    Bill bill,
    int pageNumber,
    int pagesCount,
  ) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 6),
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
          pw.Text(
            'Page $pageNumber of $pagesCount',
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
                fontSize: 7.8,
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
