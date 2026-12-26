/// A saved inventory product supporting barcode & QR auto-fill and GST config.
class Product {
  final String id;
  final String barcode;
  final String qrCode;
  final String description;
  final String warranty;
  final String hsnCode;
  final double rate;
  final double gstPercent;
  final String gstClassification;
  final DateTime updatedAt;

  const Product({
    required this.id,
    required this.barcode,
    this.qrCode = '',
    required this.description,
    this.warranty = '',
    this.hsnCode = '',
    required this.rate,
    this.gstPercent = 0.0,
    this.gstClassification = 'Taxable',
    required this.updatedAt,
  });

  String get normalizedBarcode => barcode.trim().toUpperCase();
  String get normalizedQrCode => qrCode.trim().toUpperCase();

  Product copyWith({
    String? id,
    String? barcode,
    String? qrCode,
    String? description,
    String? warranty,
    String? hsnCode,
    double? rate,
    double? gstPercent,
    String? gstClassification,
    DateTime? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      barcode: barcode ?? this.barcode,
      qrCode: qrCode ?? this.qrCode,
      description: description ?? this.description,
      warranty: warranty ?? this.warranty,
      hsnCode: hsnCode ?? this.hsnCode,
      rate: rate ?? this.rate,
      gstPercent: gstPercent ?? this.gstPercent,
      gstClassification: gstClassification ?? this.gstClassification,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'barcode': barcode.trim(),
        'normalizedBarcode': normalizedBarcode,
        'qrCode': qrCode.trim(),
        'normalizedQrCode': normalizedQrCode,
        'description': description.trim(),
        'warranty': warranty.trim(),
        'hsnCode': hsnCode.trim(),
        'rate': rate,
        'gstPercent': gstPercent,
        'gstClassification': gstClassification,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory Product.fromMap(Map<String, dynamic> map) {
    final parsedRate = _toDouble(map['rate'], fallback: 0.0);
    final parsedGst = _toDouble(map['gstPercent'], fallback: 0.0);
    final rawUpdated = map['updatedAt'];
    final parsedUpdated = rawUpdated is String
        ? (DateTime.tryParse(rawUpdated)?.toLocal() ?? DateTime.now())
        : DateTime.now();

    return Product(
      id: (map['id'] as String?) ?? '',
      barcode: (map['barcode'] as String?) ?? '',
      qrCode: (map['qrCode'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      warranty: (map['warranty'] as String?) ?? '',
      hsnCode: (map['hsnCode'] as String?) ?? '',
      rate: parsedRate >= 0 ? parsedRate : 0.0,
      gstPercent: parsedGst >= 0 ? parsedGst : 0.0,
      gstClassification: (map['gstClassification'] as String?)?.isNotEmpty == true
          ? (map['gstClassification'] as String)
          : 'Taxable',
      updatedAt: parsedUpdated,
    );
  }

  static double _toDouble(dynamic value, {double fallback = 0.0}) {
    if (value == null) return fallback;
    if (value is num) {
      final d = value.toDouble();
      return d.isFinite ? d : fallback;
    }
    return double.tryParse(value.toString().trim()) ?? fallback;
  }
}
