import 'package:dsk_bill_app/domain/models/bill_item.dart';

/// Pricing mode for GST calculation.
enum GstPricingMode {
  inclusive,
  exclusive,
}

/// Supply type determining CGST+SGST vs IGST.
enum GstSupplyType {
  /// Intra-state: tax split evenly into CGST + SGST.
  intraState,

  /// Inter-state: full tax charged as IGST (CGST and SGST are zero).
  interState,
}

/// Exact integer-paise GST breakdown for a single line item.
class LineGstBreakdown {
  final int taxablePaise;
  final int cgstPaise;
  final int sgstPaise;
  final int igstPaise;
  final int totalPaise;

  const LineGstBreakdown({
    required this.taxablePaise,
    required this.cgstPaise,
    required this.sgstPaise,
    required this.igstPaise,
    required this.totalPaise,
  });

  double get taxableValue => taxablePaise / 100.0;
  double get cgst => cgstPaise / 100.0;
  double get sgst => sgstPaise / 100.0;
  double get igst => igstPaise / 100.0;
  double get totalTax => (cgstPaise + sgstPaise + igstPaise) / 100.0;
  double get totalAmount => totalPaise / 100.0;
}

/// Aggregated GST summary row grouped by GST percentage.
class GstSummaryRow {
  final double gstPercent;
  final int taxablePaise;
  final int cgstPaise;
  final int sgstPaise;
  final int igstPaise;
  final int totalPaise;

  const GstSummaryRow({
    required this.gstPercent,
    required this.taxablePaise,
    required this.cgstPaise,
    required this.sgstPaise,
    required this.igstPaise,
    required this.totalPaise,
  });

  double get taxableValue => taxablePaise / 100.0;
  double get cgst => cgstPaise / 100.0;
  double get sgst => sgstPaise / 100.0;
  double get igst => igstPaise / 100.0;
  double get totalTax => (cgstPaise + sgstPaise + igstPaise) / 100.0;
  double get totalAmount => totalPaise / 100.0;

  String get rateLabel {
    if ((gstPercent - gstPercent.roundToDouble()).abs() < 0.001) {
      return '${gstPercent.round()}%';
    }
    return '${gstPercent.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}%';
  }
}

/// Reconciled invoice-level GST summary.
class GstSummary {
  final List<GstSummaryRow> rows;
  final GstSummaryRow total;

  const GstSummary({
    required this.rows,
    required this.total,
  });

  bool get hasAnyTax =>
      total.cgstPaise > 0 || total.sgstPaise > 0 || total.igstPaise > 0;
}

/// Decimal-safe (integer-paise) GST calculator avoiding floating-point drift.
///
/// Verified examples:
/// - Inclusive Rs. 204.90 @ 5% intra-state:
///   Taxable = Rs. 195.14, CGST = Rs. 4.88, SGST = Rs. 4.88, Total = Rs. 204.90
/// - Exclusive Rs. 1,000.00 @ 18% intra-state:
///   Taxable = Rs. 1,000.00, CGST = Rs. 90.00, SGST = Rs. 90.00, Total = Rs. 1,180.00
class GstCalculator {
  GstCalculator._();

  static int toPaise(double rupees) {
    if (!rupees.isFinite || rupees <= 0) return 0;
    return (rupees * 100.0).round();
  }

  /// Calculates GST breakdown for a base gross/taxable amount in paise.
  static LineGstBreakdown calculateForPaise({
    required int enteredAmountPaise,
    required double gstPercent,
    required bool isTaxInclusive,
    required bool isInterState,
  }) {
    if (enteredAmountPaise <= 0) {
      return const LineGstBreakdown(
        taxablePaise: 0,
        cgstPaise: 0,
        sgstPaise: 0,
        igstPaise: 0,
        totalPaise: 0,
      );
    }

    final safeRate = gstPercent.isFinite && gstPercent > 0 ? gstPercent : 0.0;
    if (safeRate == 0.0) {
      return LineGstBreakdown(
        taxablePaise: enteredAmountPaise,
        cgstPaise: 0,
        sgstPaise: 0,
        igstPaise: 0,
        totalPaise: enteredAmountPaise,
      );
    }

    // Represent percentage in basis points (1% = 100 bps, e.g., 5% = 500 bps)
    // to keep arithmetic exact without binary float rounding surprises.
    final rateBps = (safeRate * 100.0).round();

    final int taxablePaise;
    final int taxPaise;
    final int totalPaise;

    if (isTaxInclusive) {
      totalPaise = enteredAmountPaise;
      taxablePaise = (totalPaise * 10000 / (10000 + rateBps)).round();
      taxPaise = totalPaise - taxablePaise;
    } else {
      taxablePaise = enteredAmountPaise;
      taxPaise = (taxablePaise * rateBps / 10000).round();
      totalPaise = taxablePaise + taxPaise;
    }

    if (isInterState) {
      return LineGstBreakdown(
        taxablePaise: taxablePaise,
        cgstPaise: 0,
        sgstPaise: 0,
        igstPaise: taxPaise,
        totalPaise: totalPaise,
      );
    }

    final cgstPaise = taxPaise ~/ 2;
    final sgstPaise = taxPaise - cgstPaise;
    return LineGstBreakdown(
      taxablePaise: taxablePaise,
      cgstPaise: cgstPaise,
      sgstPaise: sgstPaise,
      igstPaise: 0,
      totalPaise: totalPaise,
    );
  }

  /// Calculates GST breakdown for a [BillItem].
  static LineGstBreakdown calculateItem(
    BillItem item, {
    required bool isTaxInclusive,
    required bool isInterState,
  }) {
    final effectiveRate =
        item.gstClassification.toLowerCase() == 'taxable'
            ? item.gstPercent
            : 0.0;
    return calculateForPaise(
      enteredAmountPaise: toPaise(item.baseAmount),
      gstPercent: effectiveRate,
      isTaxInclusive: isTaxInclusive,
      isInterState: isInterState,
    );
  }

  /// Groups bill items by GST % and reconciles exact totals.
  static GstSummary summarize(
    List<BillItem> items, {
    required bool isTaxInclusive,
    required bool isInterState,
  }) {
    final grouped = <double, _Bucket>{};

    for (final item in items) {
      if (!item.hasContent) continue;
      final effectiveRate =
          item.gstClassification.toLowerCase() == 'taxable'
              ? (item.gstPercent.isFinite && item.gstPercent > 0
                  ? item.gstPercent
                  : 0.0)
              : 0.0;
      final rateKey = (effectiveRate * 100).round() / 100.0;
      final breakdown = calculateItem(
        item,
        isTaxInclusive: isTaxInclusive,
        isInterState: isInterState,
      );

      final bucket = grouped.putIfAbsent(rateKey, () => _Bucket());
      bucket.taxablePaise += breakdown.taxablePaise;
      bucket.cgstPaise += breakdown.cgstPaise;
      bucket.sgstPaise += breakdown.sgstPaise;
      bucket.igstPaise += breakdown.igstPaise;
      bucket.totalPaise += breakdown.totalPaise;
    }

    final sortedKeys = grouped.keys.toList()..sort();
    final rows = <GstSummaryRow>[];
    var sumTaxable = 0;
    var sumCgst = 0;
    var sumSgst = 0;
    var sumIgst = 0;
    var sumTotal = 0;

    for (final key in sortedKeys) {
      final b = grouped[key]!;
      // Reconcile intra-state split evenly on grouped row total for tax-inclusive display
      rows.add(
        GstSummaryRow(
          gstPercent: key,
          taxablePaise: b.taxablePaise,
          cgstPaise: b.cgstPaise,
          sgstPaise: b.sgstPaise,
          igstPaise: b.igstPaise,
          totalPaise: b.totalPaise,
        ),
      );
      sumTaxable += b.taxablePaise;
      sumCgst += b.cgstPaise;
      sumSgst += b.sgstPaise;
      sumIgst += b.igstPaise;
      sumTotal += b.totalPaise;
    }

    return GstSummary(
      rows: rows,
      total: GstSummaryRow(
        gstPercent: -1,
        taxablePaise: sumTaxable,
        cgstPaise: sumCgst,
        sgstPaise: sumSgst,
        igstPaise: sumIgst,
        totalPaise: sumTotal,
      ),
    );
  }
}

class _Bucket {
  int taxablePaise = 0;
  int cgstPaise = 0;
  int sgstPaise = 0;
  int igstPaise = 0;
  int totalPaise = 0;
}
