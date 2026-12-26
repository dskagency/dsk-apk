import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/domain/models/product.dart';

/// Offline-first local persistence layer with safe SQLite migrations:
/// - v1 -> v2: added `products` table (preserved all bills)
/// - v2 -> v3: added `qr_code`, `normalized_qr_code`, `hsn_code`,
///   `gst_percent`, `gst_classification` columns (preserved all bills & products)
class LocalDatabase {
  LocalDatabase._();

  static final LocalDatabase instance = LocalDatabase._();

  static const String _dbName = 'dsk_agency_billing.db';
  static const int _dbVersion = 3;
  static const String _billsTable = 'bills';
  static const String _productsTable = 'products';
  static const String _settingsPrefsKey = 'dsk_business_settings_v1';
  static const String _webBillsPrefsKey = 'dsk_bills_web_v1';
  static const String _webProductsPrefsKey = 'dsk_products_web_v1';

  Database? _db;

  Future<Database> _openDb() async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    _db = await openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await _createBillsTable(db);
        await _createProductsTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createProductsTable(db);
        } else if (oldVersion < 3) {
          await _addColumnIfMissing(db, _productsTable, 'qr_code', "TEXT NOT NULL DEFAULT ''");
          await _addColumnIfMissing(db, _productsTable, 'normalized_qr_code', "TEXT NOT NULL DEFAULT ''");
          await _addColumnIfMissing(db, _productsTable, 'hsn_code', "TEXT NOT NULL DEFAULT ''");
          await _addColumnIfMissing(db, _productsTable, 'gst_percent', 'REAL NOT NULL DEFAULT 0');
          await _addColumnIfMissing(db, _productsTable, 'gst_classification', "TEXT NOT NULL DEFAULT 'Taxable'");
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_products_qr ON $_productsTable (normalized_qr_code)',
          );
        }
      },
    );
    return _db!;
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    try {
      final info = await db.rawQuery('PRAGMA table_info($table)');
      final exists = info.any((r) => r['name'] == column);
      if (!exists) {
        await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
      }
    } catch (_) {}
  }

  Future<void> _createBillsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_billsTable (
        id TEXT PRIMARY KEY,
        bill_number TEXT NOT NULL,
        normalized_bill_number TEXT NOT NULL,
        bill_date TEXT NOT NULL,
        customer_name TEXT NOT NULL,
        grand_total REAL NOT NULL,
        is_draft INTEGER NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        payload_json TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bills_date ON $_billsTable (bill_date DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bills_norm_no ON $_billsTable (normalized_bill_number)',
    );
  }

  Future<void> _createProductsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_productsTable (
        id TEXT PRIMARY KEY,
        barcode TEXT NOT NULL,
        normalized_barcode TEXT NOT NULL,
        qr_code TEXT NOT NULL DEFAULT '',
        normalized_qr_code TEXT NOT NULL DEFAULT '',
        description TEXT NOT NULL,
        warranty TEXT NOT NULL DEFAULT '',
        hsn_code TEXT NOT NULL DEFAULT '',
        rate REAL NOT NULL DEFAULT 0,
        gst_percent REAL NOT NULL DEFAULT 0,
        gst_classification TEXT NOT NULL DEFAULT 'Taxable',
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_barcode ON $_productsTable (normalized_barcode)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_qr ON $_productsTable (normalized_qr_code)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_desc ON $_productsTable (description)',
    );
  }

  // ==================== BILLS ====================

  Future<List<Bill>> getAllBills({bool includePendingDelete = false}) async {
    final List<Bill> bills;
    if (kIsWeb) {
      bills = await _readWebBills();
    } else {
      final db = await _openDb();
      final rows = await db.query(
        _billsTable,
        orderBy: 'bill_date DESC, updated_at DESC',
      );
      bills = rows
          .map((row) {
            final payload = row['payload_json'] as String?;
            if (payload == null || payload.isEmpty) return null;
            final map = jsonDecode(payload) as Map<String, dynamic>;
            return Bill.fromMap(map);
          })
          .whereType<Bill>()
          .toList();
    }

    bills.sort((a, b) {
      final dateCmp = b.billDate.compareTo(a.billDate);
      if (dateCmp != 0) return dateCmp;
      return b.updatedAt.compareTo(a.updatedAt);
    });

    if (includePendingDelete) return bills;
    return bills
        .where((b) => b.syncStatus != SyncStatus.pendingDelete)
        .toList();
  }

  Future<Bill?> getBillById(String id) async {
    if (kIsWeb) {
      final list = await _readWebBills();
      for (final bill in list) {
        if (bill.id == id) return bill;
      }
      return null;
    }

    final db = await _openDb();
    final rows = await db.query(
      _billsTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final payload = rows.first['payload_json'] as String?;
    if (payload == null || payload.isEmpty) return null;
    return Bill.fromMap(jsonDecode(payload) as Map<String, dynamic>);
  }

  Future<bool> isBillNumberUsed(
    String billNumber, {
    String? excludeBillId,
  }) async {
    final normalized = billNumber.trim().toUpperCase();
    if (normalized.isEmpty) return false;
    final all = await getAllBills(includePendingDelete: false);
    return all.any(
      (bill) =>
          bill.normalizedBillNumber == normalized &&
          (excludeBillId == null || bill.id != excludeBillId),
    );
  }

  Future<void> upsertBill(Bill bill) async {
    if (kIsWeb) {
      final list = await _readWebBills();
      final idx = list.indexWhere((b) => b.id == bill.id);
      if (idx >= 0) {
        list[idx] = bill;
      } else {
        list.add(bill);
      }
      await _writeWebBills(list);
      return;
    }

    final db = await _openDb();
    await db.insert(
      _billsTable,
      <String, dynamic>{
        'id': bill.id,
        'bill_number': bill.billNumber.trim(),
        'normalized_bill_number': bill.normalizedBillNumber,
        'bill_date': bill.billDate.toUtc().toIso8601String(),
        'customer_name': bill.customerName.trim(),
        'grand_total': bill.grandTotal,
        'is_draft': bill.isDraft ? 1 : 0,
        'sync_status': bill.syncStatus.wireValue,
        'updated_at': bill.updatedAt.toUtc().toIso8601String(),
        'payload_json': jsonEncode(bill.toLocalMap()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteBillPermanently(String id) async {
    if (kIsWeb) {
      final list = await _readWebBills();
      list.removeWhere((b) => b.id == id);
      await _writeWebBills(list);
      return;
    }

    final db = await _openDb();
    await db.delete(_billsTable, where: 'id = ?', whereArgs: [id]);
  }

  // ==================== PRODUCTS (BARCODE & QR CATALOG) ====================

  Product _productFromRow(Map<String, Object?> row) {
    return Product(
      id: (row['id'] as String?) ?? '',
      barcode: (row['barcode'] as String?) ?? '',
      qrCode: (row['qr_code'] as String?) ?? '',
      description: (row['description'] as String?) ?? '',
      warranty: (row['warranty'] as String?) ?? '',
      hsnCode: (row['hsn_code'] as String?) ?? '',
      rate: (row['rate'] as num?)?.toDouble() ?? 0.0,
      gstPercent: (row['gst_percent'] as num?)?.toDouble() ?? 0.0,
      gstClassification: (row['gst_classification'] as String?)?.isNotEmpty == true
          ? (row['gst_classification'] as String)
          : 'Taxable',
      updatedAt:
          DateTime.tryParse((row['updated_at'] as String?) ?? '')?.toLocal() ??
              DateTime.now(),
    );
  }

  Future<List<Product>> getAllProducts() async {
    if (kIsWeb) {
      final list = await _readWebProducts();
      list.sort(
        (a, b) => a.description.toLowerCase().compareTo(
              b.description.toLowerCase(),
            ),
      );
      return list;
    }

    final db = await _openDb();
    final rows = await db.query(
      _productsTable,
      orderBy: 'LOWER(description) ASC',
    );
    return rows.map(_productFromRow).toList();
  }

  /// Looks up a product by exact normalized barcode OR QR code identifier.
  Future<Product?> getProductByCode(String code) async {
    final norm = code.trim().toUpperCase();
    if (norm.isEmpty) return null;

    if (kIsWeb) {
      final list = await _readWebProducts();
      for (final p in list) {
        if (p.normalizedBarcode == norm || p.normalizedQrCode == norm) {
          return p;
        }
      }
      return null;
    }

    final db = await _openDb();
    final rows = await db.query(
      _productsTable,
      where: 'normalized_barcode = ? OR normalized_qr_code = ?',
      whereArgs: [norm, norm],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _productFromRow(rows.first);
  }

  Future<Product?> getProductByBarcode(String barcode) =>
      getProductByCode(barcode);

  Future<void> upsertProduct(Product product) async {
    if (kIsWeb) {
      final list = await _readWebProducts();
      final idx = list.indexWhere((e) => e.id == product.id);
      if (idx >= 0) {
        list[idx] = product;
      } else {
        list.add(product);
      }
      await _writeWebProducts(list);
      return;
    }

    final db = await _openDb();
    await db.insert(
      _productsTable,
      <String, dynamic>{
        'id': product.id,
        'barcode': product.barcode.trim(),
        'normalized_barcode': product.normalizedBarcode,
        'qr_code': product.qrCode.trim(),
        'normalized_qr_code': product.normalizedQrCode,
        'description': product.description.trim(),
        'warranty': product.warranty.trim(),
        'hsn_code': product.hsnCode.trim(),
        'rate': product.rate,
        'gst_percent': product.gstPercent,
        'gst_classification': product.gstClassification,
        'updated_at': product.updatedAt.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteProduct(String id) async {
    if (kIsWeb) {
      final list = await _readWebProducts();
      list.removeWhere((e) => e.id == id);
      await _writeWebProducts(list);
      return;
    }

    final db = await _openDb();
    await db.delete(_productsTable, where: 'id = ?', whereArgs: [id]);
  }

  // ==================== SETTINGS ====================

  Future<BusinessSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsPrefsKey);
    if (raw == null || raw.isEmpty) {
      return BusinessSettings.defaults();
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return BusinessSettings.fromMap(map);
    } catch (_) {
      return BusinessSettings.defaults();
    }
  }

  Future<void> saveSettings(BusinessSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsPrefsKey, jsonEncode(settings.toMap()));
  }

  // ==================== WEB HELPERS ====================

  Future<List<Bill>> _readWebBills() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webBillsPrefsKey);
    if (raw == null || raw.isEmpty) return <Bill>[];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => Bill.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return <Bill>[];
    }
  }

  Future<void> _writeWebBills(List<Bill> bills) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(bills.map((e) => e.toLocalMap()).toList());
    await prefs.setString(_webBillsPrefsKey, encoded);
  }

  Future<List<Product>> _readWebProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webProductsPrefsKey);
    if (raw == null || raw.isEmpty) return <Product>[];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => Product.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return <Product>[];
    }
  }

  Future<void> _writeWebProducts(List<Product> products) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(products.map((e) => e.toMap()).toList());
    await prefs.setString(_webProductsPrefsKey, encoded);
  }
}
