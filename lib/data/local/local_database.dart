import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';

/// Offline-first local persistence layer.
///
/// - Uses SQLite (`sqflite`) on Android and iOS for reliable offline bills & drafts.
/// - Uses `SharedPreferences` JSON storage on Web so the exact same code runs
///   in browsers/laptops without extra web worker setup.
class LocalDatabase {
  LocalDatabase._();

  static final LocalDatabase instance = LocalDatabase._();

  static const String _dbName = 'dsk_agency_billing.db';
  static const int _dbVersion = 1;
  static const String _billsTable = 'bills';
  static const String _settingsPrefsKey = 'dsk_business_settings_v1';
  static const String _webBillsPrefsKey = 'dsk_bills_web_v1';

  Database? _db;

  Future<Database> _openDb() async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    _db = await openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_billsTable (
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
          'CREATE INDEX idx_bills_date ON $_billsTable (bill_date DESC)',
        );
        await db.execute(
          'CREATE INDEX idx_bills_norm_no ON $_billsTable (normalized_bill_number)',
        );
      },
    );
    return _db!;
  }

  Future<List<Bill>> getAllBills({bool includePendingDelete = false}) async {
    final List<Bill> bills;
    if (kIsWeb) {
      bills = await _readWebBills();
    } else {
      final db = await _openDb();
      final rows = await db.query(_billsTable, orderBy: 'bill_date DESC, updated_at DESC');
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
}
