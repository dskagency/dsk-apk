import 'package:intl/intl.dart';

/// Indian number formatting helpers for cash bill amounts.
///
/// Uses `Rs.` in PDFs so built-in Helvetica renders crisply without missing glyphs.
class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _indianDecimal = NumberFormat('#,##,##0.00', 'en_IN');
  static final NumberFormat _indianWhole = NumberFormat('#,##,##0', 'en_IN');

  /// Format for UI screens (e.g., `₹ 1,250.00`).
  static String formatUi(double amount) {
    final safe = amount.isFinite ? amount : 0.0;
    return '₹ ${_indianDecimal.format(safe)}';
  }

  /// Format for PDF output (e.g., `Rs. 1,250.00`).
  static String formatPdf(double amount) {
    final safe = amount.isFinite ? amount : 0.0;
    return 'Rs. ${_indianDecimal.format(safe)}';
  }

  /// Format plain number without currency symbol (e.g., `1,250.00`).
  static String formatAmountOnly(double amount) {
    final safe = amount.isFinite ? amount : 0.0;
    return _indianDecimal.format(safe);
  }

  /// Format quantity cleanly (integers without `.00`, decimals trimmed).
  static String formatQuantity(double quantity) {
    if (!quantity.isFinite) return '';
    if ((quantity - quantity.roundToDouble()).abs() < 0.0001) {
      return _indianWhole.format(quantity.round());
    }
    return quantity.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
