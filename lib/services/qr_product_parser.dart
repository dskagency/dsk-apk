import 'dart:convert';

/// Parsed result returned after decoding a QR code.
class QrParseResult {
  /// Raw decoded string from the QR code.
  final String rawValue;

  /// Extracted product identifier / barcode / SKU (if found).
  final String? identifier;

  /// Structured fields decoded directly from the QR payload (only populated
  /// when the QR code genuinely encodes them — never fabricated!).
  final String? description;
  final String? warranty;
  final double? rate;
  final double? gstPercent;
  final String? hsnCode;

  /// Human-readable detected format (`JSON`, `Key-Value`, `URL`, `Identifier`, `Text`).
  final String formatLabel;

  const QrParseResult({
    required this.rawValue,
    required this.formatLabel,
    this.identifier,
    this.description,
    this.warranty,
    this.rate,
    this.gstPercent,
    this.hsnCode,
  });

  /// True when the QR code itself contained product details (description/rate).
  bool get hasStructuredProductData =>
      (description != null && description!.trim().isNotEmpty) || rate != null;
}

/// Parses QR code payloads cleanly without inventing missing product details.
class QrProductParser {
  QrProductParser._();

  static QrParseResult parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const QrParseResult(rawValue: '', formatLabel: 'Empty');
    }

    // 1. JSON product payload
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final map = <String, dynamic>{};
          decoded.forEach((k, v) {
            map[k.toString().trim().toLowerCase()] = v;
          });
          final id = _pickStr(map, ['barcode', 'qr', 'qrcode', 'sku', 'code', 'id', 'ean', 'upc']);
          final desc = _pickStr(map, ['description', 'product', 'productdescription', 'name', 'title', 'item']);
          final warranty = _pickStr(map, ['warranty', 'guarantee']);
          final rate = _pickDouble(map, ['rate', 'price', 'mrp', 'amount', 'unitprice']);
          final gst = _pickDouble(map, ['gst', 'gstpercent', 'gst_percent', 'tax', 'taxpercent']);
          final hsn = _pickStr(map, ['hsn', 'hsncode', 'hsn_code', 'sac', 'hsnsac']);

          if (id != null || desc != null || rate != null) {
            return QrParseResult(
              rawValue: trimmed,
              formatLabel: 'JSON',
              identifier: id,
              description: desc,
              warranty: warranty,
              rate: rate,
              gstPercent: gst,
              hsnCode: hsn,
            );
          }
        }
      } catch (_) {}
    }

    // 2. URL containing known product identifier query parameters
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null) {
        final params = <String, dynamic>{};
        uri.queryParameters.forEach((k, v) {
          params[k.toLowerCase()] = v;
        });
        final id = _pickStr(params, ['barcode', 'qr', 'sku', 'code', 'productid', 'id', 'gtin', 'ean']);
        final desc = _pickStr(params, ['name', 'product', 'description']);
        final rate = _pickDouble(params, ['rate', 'price', 'mrp']);
        final gst = _pickDouble(params, ['gst', 'tax']);
        final warranty = _pickStr(params, ['warranty']);
        final hsn = _pickStr(params, ['hsn', 'sac']);
        return QrParseResult(
          rawValue: trimmed,
          formatLabel: 'URL',
          identifier: id,
          description: desc,
          warranty: warranty,
          rate: rate,
          gstPercent: gst,
          hsnCode: hsn,
        );
      }
    }

    // 3. Key-value structured lines or semicolon/pipe separated pairs (e.g. "NAME:CCTV;RATE:1500;GST:18")
    if (trimmed.contains(':') || trimmed.contains('=')) {
      final parts = trimmed.split(RegExp(r'[\n;|]+'));
      final map = <String, dynamic>{};
      var pairCount = 0;
      for (final part in parts) {
        final match = RegExp(r'^\s*([A-Za-z0-9_ -]+?)\s*[:=]\s*(.+?)\s*$').firstMatch(part);
        if (match != null) {
          final k = match.group(1)!.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
          final v = match.group(2)!.trim();
          if (k.isNotEmpty && v.isNotEmpty) {
            map[k] = v;
            pairCount++;
          }
        }
      }
      if (pairCount >= 2) {
        final id = _pickStr(map, ['barcode', 'qr', 'qrcode', 'sku', 'code', 'id', 'ean']);
        final desc = _pickStr(map, ['description', 'product', 'productdescription', 'name', 'title', 'item']);
        final warranty = _pickStr(map, ['warranty', 'guarantee']);
        final rate = _pickDouble(map, ['rate', 'price', 'mrp', 'amount', 'unitprice']);
        final gst = _pickDouble(map, ['gst', 'gstpercent', 'tax', 'taxpercent']);
        final hsn = _pickStr(map, ['hsn', 'hsncode', 'sac', 'hsnsac']);
        if (id != null || desc != null || rate != null) {
          return QrParseResult(
            rawValue: trimmed,
            formatLabel: 'Key-Value',
            identifier: id,
            description: desc,
            warranty: warranty,
            rate: rate,
            gstPercent: gst,
            hsnCode: hsn,
          );
        }
      }
    }

    // 4. Plain single-token identifier / barcode / SKU (no spaces, reasonable length)
    final looksLikeCode =
        !RegExp(r'\s').hasMatch(trimmed) && trimmed.length <= 64;
    if (looksLikeCode) {
      return QrParseResult(
        rawValue: trimmed,
        formatLabel: 'Identifier',
        identifier: trimmed,
      );
    }

    // 5. Unrelated plain text (do NOT stuff into barcode field!)
    return QrParseResult(
      rawValue: trimmed,
      formatLabel: 'Text',
    );
  }

  static String? _pickStr(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      final v = map[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return null;
  }

  static double? _pickDouble(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      final v = map[k];
      if (v == null) continue;
      if (v is num) return v.toDouble();
      final cleaned = v.toString().replaceAll(RegExp(r'[^0-9.]'), '');
      final parsed = double.tryParse(cleaned);
      if (parsed != null) return parsed;
    }
    return null;
  }
}
