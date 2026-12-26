/// A single line item on a DSK Agency GST bill.
///
/// Supports:
/// - Quantity × Rate calculation (`isManualAmount == false`)
/// - Direct manual amount entry (`isManualAmount == true`)
/// - Optional barcode, QR code, warranty, HSN/SAC, and configurable GST %
/// - Backward compatible with existing v1 and v2 saved bills
class BillItem {
  final String id;
  final String description;
  final String warranty;
  final String? barcode;
  final String? qrCode;
  final String hsnCode;
  final double? quantity;
  final double? rate;
  final double gstPercent;
  final String gstClassification;
  final bool isManualAmount;
  final double? manualAmount;

  const BillItem({
    required this.id,
    required this.description,
    this.warranty = '',
    this.barcode,
    this.qrCode,
    this.hsnCode = '',
    this.quantity,
    this.rate,
    this.gstPercent = 0.0,
    this.gstClassification = 'Taxable',
    this.isManualAmount = false,
    this.manualAmount,
  });

  /// Entered base line value before tax split (for inclusive) or tax addition (for exclusive).
  double get baseAmount {
    if (isManualAmount) {
      final val = manualAmount ?? 0.0;
      return val.isFinite && val > 0 ? val : 0.0;
    }
    final q = quantity ?? 0.0;
    final r = rate ?? 0.0;
    final prod = q * r;
    return prod.isFinite && prod > 0 ? prod : 0.0;
  }

  /// Convenience alias for compatibility with existing callers/tests.
  double get amount => baseAmount;

  /// Effective GST rate (zero for Exempt / Nil Rated / Non-GST).
  double get effectiveGstPercent =>
      gstClassification.toLowerCase() == 'taxable'
          ? (gstPercent.isFinite && gstPercent > 0 ? gstPercent : 0.0)
          : 0.0;

  String get gstLabel {
    if (gstClassification.toLowerCase() != 'taxable') {
      return gstClassification;
    }
    final r = effectiveGstPercent;
    if ((r - r.roundToDouble()).abs() < 0.001) {
      return '${r.round()}%';
    }
    return '${r.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}%';
  }

  /// True when the row has any meaningful content.
  bool get hasContent =>
      description.trim().isNotEmpty ||
      warranty.trim().isNotEmpty ||
      baseAmount > 0;

  BillItem copyWith({
    String? id,
    String? description,
    String? warranty,
    String? barcode,
    bool clearBarcode = false,
    String? qrCode,
    bool clearQrCode = false,
    String? hsnCode,
    double? quantity,
    double? rate,
    bool clearQuantity = false,
    bool clearRate = false,
    double? gstPercent,
    String? gstClassification,
    bool? isManualAmount,
    double? manualAmount,
    bool clearManualAmount = false,
  }) {
    return BillItem(
      id: id ?? this.id,
      description: description ?? this.description,
      warranty: warranty ?? this.warranty,
      barcode: clearBarcode ? null : (barcode ?? this.barcode),
      qrCode: clearQrCode ? null : (qrCode ?? this.qrCode),
      hsnCode: hsnCode ?? this.hsnCode,
      quantity: clearQuantity ? null : (quantity ?? this.quantity),
      rate: clearRate ? null : (rate ?? this.rate),
      gstPercent: gstPercent ?? this.gstPercent,
      gstClassification: gstClassification ?? this.gstClassification,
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
        'qrCode': qrCode,
        'hsnCode': hsnCode,
        'quantity': quantity,
        'rate': rate,
        'gstPercent': gstPercent,
        'gstClassification': gstClassification,
        'isManualAmount': isManualAmount,
        'manualAmount': manualAmount,
        'amount': baseAmount,
      };

  factory BillItem.fromMap(Map<String, dynamic> map) {
    final parsedGst = _toDoubleOrNull(map['gstPercent']) ?? 0.0;
    final cls = map['gstClassification'] as String?;
    return BillItem(
      id: (map['id'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      warranty: (map['warranty'] as String?) ?? '',
      barcode: map['barcode'] as String?,
      qrCode: map['qrCode'] as String?,
      hsnCode: (map['hsnCode'] as String?) ?? '',
      quantity: _toDoubleOrNull(map['quantity']),
      rate: _toDoubleOrNull(map['rate']),
      gstPercent: parsedGst >= 0 ? parsedGst : 0.0,
      gstClassification: (cls != null && cls.trim().isNotEmpty)
          ? cls.trim()
          : 'Taxable',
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
