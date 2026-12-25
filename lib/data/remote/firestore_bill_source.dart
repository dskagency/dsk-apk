import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:dsk_bill_app/data/remote/firebase_service.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/domain/repositories/bill_repository.dart';

/// Cloud Firestore remote data source with transactional duplicate bill number
/// prevention across two synced phones (iPhone + Android).
class FirestoreBillSource {
  FirestoreBillSource();

  FirebaseFirestore? get _db => FirebaseService.firestore;

  CollectionReference<Map<String, dynamic>> _billsCol(String userId) =>
      _db!.collection('users').doc(userId).collection('bills');

  CollectionReference<Map<String, dynamic>> _billNumbersCol(String userId) =>
      _db!.collection('users').doc(userId).collection('bill_numbers');

  DocumentReference<Map<String, dynamic>> _counterDoc(String userId) =>
      _db!.collection('users').doc(userId).collection('counters').doc('billing');

  DocumentReference<Map<String, dynamic>> _settingsDoc(String userId) =>
      _db!.collection('users').doc(userId).collection('settings').doc('business');

  /// Checks whether a normalized bill number is reserved on Firestore.
  Future<bool> isBillNumberReservedRemotely({
    required String userId,
    required String billNumber,
    String? excludeBillId,
  }) async {
    final db = _db;
    if (db == null) return false;
    final norm = billNumber.trim().toUpperCase();
    if (norm.isEmpty) return false;
    final doc = await _billNumbersCol(userId).doc(norm).get();
    if (!doc.exists) return false;
    final ownerBillId = doc.data()?['billId'] as String?;
    return ownerBillId != null && ownerBillId != excludeBillId;
  }

  /// Atomically reserves the bill number and writes the bill document.
  ///
  /// Throws [DuplicateBillNumberException] if another phone already claimed
  /// the same bill number for a different bill.
  Future<void> upsertBillWithReservation({
    required String userId,
    required Bill bill,
  }) async {
    final db = _db;
    if (db == null) return;

    final billRef = _billsCol(userId).doc(bill.id);
    final newNorm = bill.normalizedBillNumber;
    final newNoRef = _billNumbersCol(userId).doc(newNorm);

    await db.runTransaction((tx) async {
      final existingBillSnap = await tx.get(billRef);
      final oldNorm = existingBillSnap.data()?['normalizedBillNumber'] as String?;

      if (!bill.isDraft && newNorm.isNotEmpty) {
        final numberSnap = await tx.get(newNoRef);
        if (numberSnap.exists) {
          final existingOwnerId = numberSnap.data()?['billId'] as String?;
          if (existingOwnerId != null && existingOwnerId != bill.id) {
            throw DuplicateBillNumberException(bill.billNumber);
          }
        }
        tx.set(newNoRef, <String, dynamic>{
          'billId': bill.id,
          'billNumber': bill.billNumber.trim(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Release previous reservation if bill number was changed during edit
        if (oldNorm != null && oldNorm.isNotEmpty && oldNorm != newNorm) {
          final oldRef = _billNumbersCol(userId).doc(oldNorm);
          tx.delete(oldRef);
        }
      }

      tx.set(billRef, bill.toRemoteMap(), SetOptions(merge: true));
    });
  }

  /// Deletes the bill and releases its bill number reservation.
  Future<void> deleteBill({
    required String userId,
    required String billId,
    required String normalizedBillNumber,
  }) async {
    final db = _db;
    if (db == null) return;

    final billRef = _billsCol(userId).doc(billId);
    await db.runTransaction((tx) async {
      final snap = await tx.get(billRef);
      final norm = (snap.data()?['normalizedBillNumber'] as String?) ??
          normalizedBillNumber;
      tx.delete(billRef);
      if (norm.isNotEmpty) {
        tx.delete(_billNumbersCol(userId).doc(norm));
      }
    });
  }

  /// Reserves and increments the cloud bill sequence counter atomically.
  Future<int> reserveNextSequence({
    required String userId,
    required int minimumNextSequence,
  }) async {
    final db = _db;
    if (db == null) return minimumNextSequence;

    final ref = _counterDoc(userId);
    return db.runTransaction<int>((tx) async {
      final snap = await tx.get(ref);
      final remoteNext = (snap.data()?['nextSequence'] as num?)?.toInt() ?? 1;
      final allocated =
          remoteNext >= minimumNextSequence ? remoteNext : minimumNextSequence;
      tx.set(
        ref,
        <String, dynamic>{
          'nextSequence': allocated + 1,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      return allocated;
    });
  }

  Future<List<Bill>> fetchAllBills(String userId) async {
    final db = _db;
    if (db == null) return <Bill>[];
    final snap = await _billsCol(userId)
        .orderBy('billDate', descending: true)
        .get();
    return snap.docs
        .map((d) => Bill.fromMap(d.data(), fallbackSyncStatus: SyncStatus.synced))
        .toList();
  }

  Stream<List<Bill>> watchBills(String userId) {
    final db = _db;
    if (db == null) return const Stream.empty();
    return _billsCol(userId)
        .orderBy('billDate', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(
                (d) => Bill.fromMap(
                  d.data(),
                  fallbackSyncStatus: SyncStatus.synced,
                ),
              )
              .toList(),
        );
  }

  Future<BusinessSettings?> fetchSettings(String userId) async {
    final db = _db;
    if (db == null) return null;
    final snap = await _settingsDoc(userId).get();
    final data = snap.data();
    if (data == null) return null;
    return BusinessSettings.fromMap(data);
  }

  Future<void> saveSettings(String userId, BusinessSettings settings) async {
    final db = _db;
    if (db == null) return;
    await _settingsDoc(userId).set(settings.toMap(), SetOptions(merge: true));
  }
}
