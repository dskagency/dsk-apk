import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/utils/amount_in_words.dart';
import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/core/utils/date_formatter.dart';
import 'package:dsk_bill_app/core/utils/gst_calculator.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/services/logo_loader.dart';
import 'package:dsk_bill_app/services/owner_photo_loader.dart';

/// Generates a professional pink-and-white A4 portrait GST Cash Bill PDF
/// for DSK AGENCY IT & SECURITY SOLUTION.
///
/// Contains:
/// - Exact preserved business header + GSTIN: 33IPZPS9238Q1A0
/// - Customer Name, Phone, and optional Address + Bill No., Date & Day
/// - 7-column product table: Sl. No. | Product Description | Warranty | QTY | Rate | GST % | Amount
/// - Reconciled GST SUMMARY - DETAILS table (TAX %, Taxable Value, CGST, SGST, IGST, Total Amount)
/// - Grand Total, Amount in Words (pixel-perfect full-width borders!)
/// - Payment Details (Mode, Round-off, Amount Received, Balance Due / Change)
/// - Owner Photograph (separate from shop logo!) + Owner Signature block
/// - ZERO bank details anywhere.
class PdfGenerator {
  PdfGenerator._();

  static const PdfColor _deepPink = PdfColor.fromInt(0xFF9C1148);
  static const PdfColor _primaryPink = PdfColor.fromInt(0xFFC2185B);
  static const PdfColor _headerTint = PdfColor.fromInt(0xFFFBE4EC);
  static const PdfColor _zebraTint = PdfColor.fromInt(0xFFFFF5F8);
  static const PdfColor _borderPink = PdfColor.fromInt(0xFFD45A88);
  static const PdfColor _lightRule = PdfColor.fromInt(0xFFF1B3C9);
  static const PdfColor _goldAccent = PdfColor.fromInt(0xFFC8A22B);
  static const PdfColor _textDark = PdfColor.fromInt(0xFF1F1A1C);
  static const PdfColor _textMuted = PdfColor.fromInt(0xFF5A4950);

  static Future<Uint8List> generateBillPdf(
    Bill bill, {
    Uint8List? logoBytesOverride,
    Uint8List? ownerPhotoOverride,
  }) async {
    final logoBytes = logoBytesOverride ??
        bill.customLogoBytes ??
        await LogoLoader.loadBytes();
    final ownerPhotoBytes = bill.hideOwnerPhoto
        ? null
        : (ownerPhotoOverride ??
            bill.ownerPhotoBytes ??
            await OwnerPhotoLoader.loadBytes());
    final signatureBytes = bill.signatureBytes;

    final pw.MemoryImage? logoImage =
        logoBytes != null && logoBytes.isNotEmpty
            ? pw.MemoryImage(logoBytes)
            : null;
    final pw.MemoryImage? ownerPhotoImage =
        ownerPhotoBytes != null && ownerPhotoBytes.isNotEmpty
            ? pw.MemoryImage(ownerPhotoBytes)
            : null;
    final pw.MemoryImage? signatureImage =
        signatureBytes != null && signatureBytes.isNotEmpty
            ? pw.MemoryImage(signatureBytes)
            : null;

    final doc = pw.Document(
      title: 'GST CASH BILL ${bill.billNumber} - ${bill.companyName}',
      author: bill.ownerName,
      creator: AppDefaults.companyName,
    );

    final filledItems = bill.items.where((e) => e.hasContent).toList();
    final summary = bill.gstSummary;
    final dateText = DateFormatter.formatBillDate(bill.billDate);
    final dayName = DateFormatter.formatDayName(bill.billDate);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(20, 20, 20, 26),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _buildHeader(bill, logoImage),
            _buildBillHeadingBar(bill),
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
          _buildProductTable(bill, filledItems),
          _buildTableTotalRow(bill),
          _buildGrandTotalBand(bill),
          _buildAmountInWordsBand(bill),
          pw.SizedBox(height: 8),
          _buildGstSummarySection(summary),
          if (bill.amountReceived != null || bill.roundOff.abs() > 0.001) ...[
            pw.SizedBox(height: 8),
            _buildPaymentDetailsBox(bill),
          ],
          pw.SizedBox(height: 8),
          _buildFooterAndSignature(bill, signatureImage, ownerPhotoImage),
        ],
      ),
    );

    return doc.save();
  }

  /// Exact existing live business header + GSTIN field.
  static pw.Widget _buildHeader(Bill bill, pw.MemoryImage? logoImage) {
    final hasPhone = bill.businessPhone.trim().isNotEmpty;
    final hasGstin = bill.businessGstin.trim().isNotEmpty;

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                pw.SizedBox(height: 2),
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
                    fontSize: 9.6,
                    fontWeight: pw.FontWeight.bold,
                    color: _primaryPink,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  bill.businessAddress,
                  textAlign: logoImage != null
                      ? pw.TextAlign.left
                      : pw.TextAlign.center,
                  style: const pw.TextStyle(
                    fontSize: 8.8,
                    color: _textMuted,
                    lineSpacing: 1.35,
                  ),
                ),
                if (hasPhone) ...[
                  pw.SizedBox(height: 1.5),
                  pw.Text(
                    'Phone: ${bill.businessPhone.trim()}',
                    style: pw.TextStyle(
                      fontSize: 9.2,
                      fontWeight: pw.FontWeight.bold,
                      color: _textDark,
                    ),
                  ),
                ],
                pw.SizedBox(height: 1.5),
                pw.Wrap(
                  spacing: 12,
                  runSpacing: 2,
                  children: [
                    pw.Text(
                      'Web: ${bill.website}',
                      style: const pw.TextStyle(
                        fontSize: 8.5,
                        color: _deepPink,
                      ),
                    ),
                    if (hasGstin)
                      pw.Text(
                        'GSTIN: ${bill.businessGstin.trim().toUpperCase()}',
                        style: pw.TextStyle(
                          fontSize: 8.8,
                          fontWeight: pw.FontWeight.bold,
                          color: _deepPink,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildBillHeadingBar(Bill bill) {
    final supplyLabel =
        bill.isInterState ? 'INTER-STATE (IGST)' : 'INTRA-STATE (CGST/SGST)';
    final modeLabel = bill.isTaxInclusive ? 'TAX INCLUSIVE' : 'TAX EXCLUSIVE';
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
      decoration: const pw.BoxDecoration(
        color: _primaryPink,
        border: pw.Border(
          left: pw.BorderSide(color: _deepPink, width: 2.0),
          right: pw.BorderSide(color: _deepPink, width: 2.0),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            modeLabel,
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.white),
          ),
          pw.Text(
            AppDefaults.billHeading,
            style: pw.TextStyle(
              fontSize: 12.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              letterSpacing: 3.0,
            ),
          ),
          pw.Text(
            supplyLabel,
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.white),
          ),
        ],
      ),
    );
  }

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
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 11, vertical: 7.5),
              color: PdfColors.white,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'BILL TO / CUSTOMER DETAILS',
                    style: pw.TextStyle(
                      fontSize: 7.8,
                      fontWeight: pw.FontWeight.bold,
                      color: _primaryPink,
                      letterSpacing: 0.6,
                    ),
                  ),
                  pw.SizedBox(height: 3),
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
                  if (bill.customerPhone.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Phone: ${bill.customerPhone.trim()}',
                      style: pw.TextStyle(
                        fontSize: 9.4,
                        fontWeight: pw.FontWeight.bold,
                        color: _textDark,
                      ),
                    ),
                  ],
                  if (bill.customerAddress.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Text(
                      bill.customerAddress.trim(),
                      style: const pw.TextStyle(
                        fontSize: 9.0,
                        color: _textMuted,
                        lineSpacing: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            pw.Container(
              color: _zebraTint,
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 11, vertical: 7.5),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _metaLine('Bill No.', bill.billNumber, emphasize: true),
                  pw.SizedBox(height: 3.5),
                  _metaLine('Date', dateText),
                  pw.SizedBox(height: 3.5),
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
      width: double.infinity,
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
              fontSize: 9.0,
              fontWeight: pw.FontWeight.bold,
              color: _deepPink,
            ),
          ),
          pw.Text(
            'Date: $dateText  |  Day: $dayName',
            style: const pw.TextStyle(fontSize: 8.6, color: _textMuted),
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
              fontSize: 9.0,
              fontWeight: pw.FontWeight.bold,
              color: _primaryPink,
            ),
          ),
        ),
        pw.Expanded(
          child: pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: emphasize ? 11.0 : 9.4,
              fontWeight: pw.FontWeight.bold,
              color: emphasize ? _deepPink : _textDark,
            ),
          ),
        ),
      ],
    );
  }

  /// 7-column product table:
  /// `Sl. No. | Product Description | Warranty | QTY | Rate | GST % | Amount`
  static pw.Widget _buildProductTable(Bill bill, List<BillItem> items) {
    final rows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: _headerTint),
        children: [
          _headerCell('Sl.\nNo.', align: pw.TextAlign.center),
          _headerCell('Product Description'),
          _headerCell('Warranty', align: pw.TextAlign.center),
          _headerCell('QTY', align: pw.TextAlign.center),
          _headerCell('Rate\n(Rs.)', align: pw.TextAlign.right),
          _headerCell('GST\n%', align: pw.TextAlign.center),
          _headerCell('Amount\n(Rs.)', align: pw.TextAlign.right),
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
            _dataCell('-', align: pw.TextAlign.center),
            _dataCell('0.00', align: pw.TextAlign.right),
          ],
        ),
      );
    } else {
      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        final gst = GstCalculator.calculateItem(
          item,
          isTaxInclusive: bill.isTaxInclusive,
          isInterState: bill.isInterState,
        );
        final descBase = item.description.trim().isEmpty
            ? '-'
            : item.description.trim();
        final descText = item.hsnCode.trim().isEmpty
            ? descBase
            : '$descBase\nHSN/SAC: ${item.hsnCode.trim()}';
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
              _dataCell(descText),
              _dataCell(warrantyText, align: pw.TextAlign.center),
              _dataCell(qtyText, align: pw.TextAlign.center),
              _dataCell(rateText, align: pw.TextAlign.right),
              _dataCell(item.gstLabel, align: pw.TextAlign.center),
              _dataCell(
                CurrencyFormatter.formatAmountOnly(gst.totalAmount),
                align: pw.TextAlign.right,
                bold: true,
              ),
            ],
          ),
        );
      }

      if (items.length < 5) {
        final extras = 5 - items.length;
        for (var j = 0; j < extras; j++) {
          rows.add(
            pw.TableRow(
              decoration: pw.BoxDecoration(
                color: (items.length + j).isEven ? PdfColors.white : _zebraTint,
              ),
              children: [
                _dataCell(' ', minHeight: 20),
                _dataCell(' ', minHeight: 20),
                _dataCell(' ', minHeight: 20),
                _dataCell(' ', minHeight: 20),
                _dataCell(' ', minHeight: 20),
                _dataCell(' ', minHeight: 20),
                _dataCell(' ', minHeight: 20),
              ],
            ),
          );
        }
      }
    }

    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(28),
        1: pw.FlexColumnWidth(4.1),
        2: pw.FixedColumnWidth(54),
        3: pw.FixedColumnWidth(36),
        4: pw.FixedColumnWidth(62),
        5: pw.FixedColumnWidth(44),
        6: pw.FixedColumnWidth(70),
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

  static pw.Widget _buildTableTotalRow(Bill bill) {
    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(28),
        1: pw.FlexColumnWidth(4.1),
        2: pw.FixedColumnWidth(54),
        3: pw.FixedColumnWidth(36),
        4: pw.FixedColumnWidth(62),
        5: pw.FixedColumnWidth(44),
        6: pw.FixedColumnWidth(70),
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
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 6.5),
              child: pw.Text(
                'TOTAL',
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  fontSize: 9.8,
                  fontWeight: pw.FontWeight.bold,
                  color: _deepPink,
                ),
              ),
            ),
            _dataCell(' '),
            pw.Padding(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 6.5),
              child: pw.Text(
                CurrencyFormatter.formatAmountOnly(bill.grandTotal),
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  fontSize: 10.2,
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

  static pw.Widget _buildGrandTotalBand(Bill bill) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
              fontSize: 11.2,
              fontWeight: pw.FontWeight.bold,
              color: _deepPink,
              letterSpacing: 0.8,
            ),
          ),
          pw.SizedBox(width: 14),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              border: pw.Border.all(color: _deepPink, width: 1.4),
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Text(
              CurrencyFormatter.formatPdf(bill.payableTotal),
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

  /// Full-width (`width: double.infinity`) so the outer pink border aligns
  /// pixel-perfectly with the product table and grand total box.
  static pw.Widget _buildAmountInWordsBand(Bill bill) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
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
                fontSize: 9.0,
                fontWeight: pw.FontWeight.bold,
                color: _primaryPink,
              ),
            ),
            pw.TextSpan(
              text: AmountInWords.convert(bill.payableTotal),
              style: pw.TextStyle(
                fontSize: 9.2,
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

  /// GST SUMMARY - DETAILS table matching the user's attached physical receipt.
  static pw.Widget _buildGstSummarySection(GstSummary summary) {
    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _headerTint),
        children: [
          _headerCell('TAX %', align: pw.TextAlign.center),
          _headerCell('Taxable Value', align: pw.TextAlign.right),
          _headerCell('CGST', align: pw.TextAlign.right),
          _headerCell('SGST', align: pw.TextAlign.right),
          _headerCell('IGST', align: pw.TextAlign.right),
          _headerCell('Total Amount', align: pw.TextAlign.right),
        ],
      ),
    ];

    for (var i = 0; i < summary.rows.length; i++) {
      final r = summary.rows[i];
      rows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: i.isEven ? PdfColors.white : _zebraTint,
          ),
          children: [
            _dataCell(r.rateLabel, align: pw.TextAlign.center, bold: true),
            _dataCell(
              CurrencyFormatter.formatAmountOnly(r.taxableValue),
              align: pw.TextAlign.right,
            ),
            _dataCell(
              CurrencyFormatter.formatAmountOnly(r.cgst),
              align: pw.TextAlign.right,
            ),
            _dataCell(
              CurrencyFormatter.formatAmountOnly(r.sgst),
              align: pw.TextAlign.right,
            ),
            _dataCell(
              CurrencyFormatter.formatAmountOnly(r.igst),
              align: pw.TextAlign.right,
            ),
            _dataCell(
              CurrencyFormatter.formatAmountOnly(r.totalAmount),
              align: pw.TextAlign.right,
              bold: true,
            ),
          ],
        ),
      );
    }

    final t = summary.total;
    rows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _headerTint),
        children: [
          _dataCell('TOTAL', align: pw.TextAlign.center, bold: true),
          _dataCell(
            CurrencyFormatter.formatAmountOnly(t.taxableValue),
            align: pw.TextAlign.right,
            bold: true,
          ),
          _dataCell(
            CurrencyFormatter.formatAmountOnly(t.cgst),
            align: pw.TextAlign.right,
            bold: true,
          ),
          _dataCell(
            CurrencyFormatter.formatAmountOnly(t.sgst),
            align: pw.TextAlign.right,
            bold: true,
          ),
          _dataCell(
            CurrencyFormatter.formatAmountOnly(t.igst),
            align: pw.TextAlign.right,
            bold: true,
          ),
          _dataCell(
            CurrencyFormatter.formatAmountOnly(t.totalAmount),
            align: pw.TextAlign.right,
            bold: true,
          ),
        ],
      ),
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: const pw.BoxDecoration(
            color: _primaryPink,
            border: pw.Border(
              top: pw.BorderSide(color: _deepPink, width: 1.2),
              left: pw.BorderSide(color: _deepPink, width: 1.2),
              right: pw.BorderSide(color: _deepPink, width: 1.2),
            ),
          ),
          child: pw.Text(
            'GST SUMMARY - DETAILS',
            style: pw.TextStyle(
              fontSize: 8.6,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              letterSpacing: 0.8,
            ),
          ),
        ),
        pw.Table(
          columnWidths: const {
            0: pw.FlexColumnWidth(1.2),
            1: pw.FlexColumnWidth(2.0),
            2: pw.FlexColumnWidth(1.5),
            3: pw.FlexColumnWidth(1.5),
            4: pw.FlexColumnWidth(1.5),
            5: pw.FlexColumnWidth(2.1),
          },
          border: pw.TableBorder.all(color: _borderPink, width: 0.8),
          children: rows,
        ),
      ],
    );
  }

  static pw.Widget _buildPaymentDetailsBox(Bill bill) {
    final items = <pw.Widget>[
      _payChip('Payment Mode', bill.paymentMethod),
      if (bill.roundOff.abs() > 0.001)
        _payChip(
          'Round-off',
          '${bill.roundOff >= 0 ? "+" : ""}Rs. ${bill.roundOff.toStringAsFixed(2)}',
        ),
      _payChip('Bill Payable', CurrencyFormatter.formatPdf(bill.payableTotal)),
      if (bill.amountReceived != null)
        _payChip(
          'Amount Received',
          CurrencyFormatter.formatPdf(bill.amountReceived!),
        ),
      if (bill.balanceDue > 0)
        _payChip('Balance Due', CurrencyFormatter.formatPdf(bill.balanceDue)),
      if (bill.changeToReturn > 0)
        _payChip(
          'Change to Return',
          CurrencyFormatter.formatPdf(bill.changeToReturn),
        ),
    ];

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
      decoration: pw.BoxDecoration(
        color: _zebraTint,
        border: pw.Border.all(color: _borderPink, width: 0.9),
      ),
      child: pw.Wrap(
        spacing: 16,
        runSpacing: 4,
        children: items,
      ),
    );
  }

  static pw.Widget _payChip(String label, String value) {
    return pw.RichText(
      text: pw.TextSpan(
        children: [
          pw.TextSpan(
            text: '$label: ',
            style: pw.TextStyle(
              fontSize: 8.6,
              fontWeight: pw.FontWeight.bold,
              color: _primaryPink,
            ),
          ),
          pw.TextSpan(
            text: value,
            style: pw.TextStyle(
              fontSize: 9.0,
              fontWeight: pw.FontWeight.bold,
              color: _textDark,
            ),
          ),
        ],
      ),
    );
  }

  /// Owner photograph (separate from shop logo!) + Owner Signature block.
  /// Contains ZERO bank details.
  static pw.Widget _buildFooterAndSignature(
    Bill bill,
    pw.MemoryImage? signatureImage,
    pw.MemoryImage? ownerPhotoImage,
  ) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _borderPink, width: 1.0),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Expanded(
            flex: 52,
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (ownerPhotoImage != null) ...[
                  pw.Container(
                    width: 48,
                    height: 56,
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: _goldAccent, width: 1.2),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Image(ownerPhotoImage, fit: pw.BoxFit.cover),
                  ),
                  pw.SizedBox(width: 10),
                ],
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Thank you for your business!',
                        style: pw.TextStyle(
                          fontSize: 9.8,
                          fontWeight: pw.FontWeight.bold,
                          color: _deepPink,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'E. & O.E. GST cash bill issued by ${bill.companyName}.',
                        style: const pw.TextStyle(
                          fontSize: 8.0,
                          color: _textMuted,
                          lineSpacing: 1.35,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        '*Goods once sold cannot be exchanged without bill.*',
                        style: const pw.TextStyle(
                          fontSize: 7.4,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 14),
          pw.Expanded(
            flex: 48,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  'For ${bill.companyName}',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 8.8,
                    fontWeight: pw.FontWeight.bold,
                    color: _deepPink,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Container(
                  height: 44,
                  width: double.infinity,
                  alignment: pw.Alignment.center,
                  child: signatureImage != null
                      ? pw.Image(
                          signatureImage,
                          height: 42,
                          fit: pw.BoxFit.contain,
                        )
                      : pw.Text(
                          bill.ownerName.split(' ').take(2).join(' '),
                          style: pw.TextStyle(
                            fontSize: 13.5,
                            fontWeight: pw.FontWeight.bold,
                            fontStyle: pw.FontStyle.italic,
                            color: const PdfColor.fromInt(0xFF1A237E),
                          ),
                        ),
                ),
                pw.Container(
                  width: 165,
                  height: 0.9,
                  color: _borderPink,
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  bill.ownerName,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 9.6,
                    fontWeight: pw.FontWeight.bold,
                    color: _textDark,
                  ),
                ),
                pw.Text(
                  bill.designation,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _primaryPink,
                  ),
                ),
                pw.Text(
                  AppDefaults.signatureLabel,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(
                    fontSize: 8.0,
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

  static pw.Widget _headerCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 6.5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8.2,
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
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5.5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8.6,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: _textDark,
          lineSpacing: 1.35,
        ),
      ),
    );
  }

  static pw.Widget _buildWebsiteFooterBar(
    Bill bill,
    int pageNumber,
    int pagesCount,
  ) {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 6),
      color: _primaryPink,
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            bill.companyName,
            style: pw.TextStyle(
              fontSize: 7.6,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.Text(
            'Page $pageNumber of $pagesCount',
            style: pw.TextStyle(
              fontSize: 7.6,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.UrlLink(
            destination: bill.website,
            child: pw.Text(
              bill.website,
              style: const pw.TextStyle(
                fontSize: 7.6,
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
