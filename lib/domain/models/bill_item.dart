/// A single line item on a DSK Agency cash bill.
///
/// Supports:
/// - Automatic calculation: `quantity * rate` (`isManualAmount == false`)
/// - Direct manual entry: `manualAmount` (`isManualAmount == true`)
/// - Optional [barcode] and [warranty] fields (backward compatible with v1 bills)
class BillItem {
  final String id;
  final String description;
  final String warranty;
  final String? barcode;
  final double? quantity;
  final double? rate;
  final bool isManualAmount;
  final double? manualAmount;

  const BillItem({
    required this.id,
    required this.description,
    this.warranty = '',
    this.barcode,
    this.quantity,
    this.rate,
    this.isManualAmount = false,
    this.manualAmount,
  });

  /// Effective line amount (always non-negative and finite).
  double get amount {
    if (isManualAmount) {
      final val = manualAmount ?? 0.0;
      return val.isFinite && val > 0 ? val : 0.0;
    }
    final q = quantity ?? 0.0;
    final r = rate ?? 0.0;
    final prod = q * r;
    return prod.isFinite && prod > 0 ? prod : 0.0;
  }

  /// True when the row has any meaningful content.
  bool get hasContent =>
      description.trim().isNotEmpty ||
      warranty.trim().isNotEmpty ||
      amount > 0;

  BillItem copyWith({
    String? id,
    String? description,
    String? warranty,
    String? barcode,
    bool clearBarcode = false,
    double? quantity,
    double? rate,
    bool clearQuantity = false,
    bool clearRate = false,
    bool? isManualAmount,
    double? manualAmount,
    bool clearManualAmount = false,
  }) {
    return BillItem(
      id: id ?? this.id,
      description: description ?? this.description,
      warranty: warranty ?? this.warranty,
      barcode: clearBarcode ? null : (barcode ?? this.barcode),
      quantity: clearQuantity ? null : (quantity ?? this.quantity),
      rate: clearRate ? null : (rate ?? this.rate),
      isManualAmount: isManualAmount ?? this.isManualAmount,
      manualAmount:
          clearManualAmount ? null : (manualAmount ?? this.manualAmount),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'description': description,
        'warranty': warranty,
        'barcode': barcode,
        'quantity': quantity,
        'rate': rate,
        'isManualAmount': isManualAmount,
        'manualAmount': manualAmount,
        'amount': amount,
      };

  factory BillItem.fromMap(Map<String, dynamic> map) {
    return BillItem(
      id: (map['id'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      warranty: (map['warranty'] as String?) ?? '',
      barcode: map['barcode'] as String?,
      quantity: _toDoubleOrNull(map['quantity']),
      rate: _toDoubleOrNull(map['rate']),
      isManualAmount: (map['isManualAmount'] as bool?) ?? false,
      manualAmount: _toDoubleOrNull(map['manualAmount']),
    );
  }

  static double? _toDoubleOrNull(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString().trim());
  }
}
