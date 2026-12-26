/// A saved inventory product used for barcode auto-fill and manual billing.
class Product {
  final String id;
  final String barcode;
  final String description;
  final String warranty;
  final double rate;
  final DateTime updatedAt;

  const Product({
    required this.id,
    required this.barcode,
    required this.description,
    this.warranty = '',
    required this.rate,
    required this.updatedAt,
  });

  /// Normalized uppercase trimmed barcode for reliable lookup.
  String get normalizedBarcode => barcode.trim().toUpperCase();

  Product copyWith({
    String? id,
    String? barcode,
    String? description,
    String? warranty,
    double? rate,
    DateTime? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      barcode: barcode ?? this.barcode,
      description: description ?? this.description,
      warranty: warranty ?? this.warranty,
      rate: rate ?? this.rate,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'barcode': barcode.trim(),
        'normalizedBarcode': normalizedBarcode,
        'description': description.trim(),
        'warranty': warranty.trim(),
        'rate': rate,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory Product.fromMap(Map<String, dynamic> map) {
    final rawRate = map['rate'];
    final parsedRate = rawRate is num
        ? rawRate.toDouble()
        : double.tryParse(rawRate?.toString() ?? '') ?? 0.0;
    final rawUpdated = map['updatedAt'];
    final parsedUpdated = rawUpdated is String
        ? (DateTime.tryParse(rawUpdated)?.toLocal() ?? DateTime.now())
        : DateTime.now();

    return Product(
      id: (map['id'] as String?) ?? '',
      barcode: (map['barcode'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      warranty: (map['warranty'] as String?) ?? '',
      rate: parsedRate.isFinite && parsedRate >= 0 ? parsedRate : 0.0,
      updatedAt: parsedUpdated,
    );
  }
}
