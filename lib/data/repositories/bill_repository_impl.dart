import 'package:flutter/foundation.dart';

import 'package:dsk_bill_app/data/local/local_database.dart';
import 'package:dsk_bill_app/data/remote/firebase_service.dart';
import 'package:dsk_bill_app/data/remote/firestore_bill_source.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/repositories/bill_repository.dart';

/// Offline-first BillRepository combining local DB (SQLite/Web prefs) and
/// Cloud Firestore synchronization.
class BillRepositoryImpl implements BillRepository {
  final LocalDatabase _local;
  final FirestoreBillSource _remote;

  BillRepositoryImpl({
    LocalDatabase? localDatabase,
    FirestoreBillSource? remoteSource,
  })  : _local = localDatabase ?? LocalDatabase.instance,
        _remote = remoteSource ?? FirestoreBillSource();

  @override
  Future<List<Bill>> getAllBills() => _local.getAllBills();

  @override
  Future<Bill?> getBillById(String id) => _local.getBillById(id);

  @override
  Future<bool> isBillNumberUsed(
    String billNumber, {
    String? excludeBillId,
  }) async {
    final localUsed = await _local.isBillNumberUsed(
      billNumber,
      excludeBillId: excludeBillId,
    );
    if (localUsed) return true;

    final userId = FirebaseService.auth?.currentUser?.uid;
    if (userId == null) return false;
    try {
      return await _remote.isBillNumberReservedRemotely(
        userId: userId,
        billNumber: billNumber,
        excludeBillId: excludeBillId,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Bill> saveBill(Bill bill) async {
    // Prevent duplicate bill numbers locally for finalized bills
    if (!bill.isDraft &&
        await _local.isBillNumberUsed(
          bill.billNumber,
          excludeBillId: bill.id,
        )) {
      throw DuplicateBillNumberException(bill.billNumber);
    }

    final localBill = bill.copyWith(
      syncStatus: bill.isDraft ? SyncStatus.draftLocal : SyncStatus.pendingUpload,
      updatedAt: DateTime.now(),
    );
    await _local.upsertBill(localBill);

    // Attempt immediate cloud sync if authenticated and online
    final userId = FirebaseService.auth?.currentUser?.uid;
    if (userId != null) {
      try {
        await _remote.upsertBillWithReservation(
          userId: userId,
          bill: localBill,
        );
        final syncedBill = localBill.copyWith(syncStatus: SyncStatus.synced);
        await _local.upsertBill(syncedBill);
        return syncedBill;
      } on DuplicateBillNumberException {
        // Keep local copy safe as draft so user never loses entered data
        final fallback = localBill.copyWith(
          isDraft: true,
          syncStatus: SyncStatus.draftLocal,
        );
        await _local.upsertBill(fallback);
        rethrow;
      } catch (e) {
        debugPrint('Cloud upload deferred (offline): $e');
      }
    }

    return localBill;
  }

  @override
  Future<void> deleteBill(String billId) async {
    final existing = await _local.getBillById(billId);
    if (existing == null) return;

    final userId = FirebaseService.auth?.currentUser?.uid;
    if (userId != null) {
      try {
        await _remote.deleteBill(
          userId: userId,
          billId: billId,
          normalizedBillNumber: existing.normalizedBillNumber,
        );
        await _local.deleteBillPermanently(billId);
        return;
      } catch (e) {
        debugPrint('Remote delete deferred until online: $e');
        await _local.upsertBill(
          existing.copyWith(
            syncStatus: SyncStatus.pendingDelete,
            updatedAt: DateTime.now(),
          ),
        );
        return;
      }
    }

    await _local.deleteBillPermanently(billId);
  }

  @override
  Future<int> syncPendingBills({String? userId}) async {
    final uid = userId ?? FirebaseService.auth?.currentUser?.uid;
    if (uid == null) return 0;

    var syncedCount = 0;
    final allLocal = await _local.getAllBills(includePendingDelete: true);

    for (final bill in allLocal) {
      if (bill.syncStatus == SyncStatus.pendingUpload) {
        try {
          await _remote.upsertBillWithReservation(userId: uid, bill: bill);
          await _local.upsertBill(bill.copyWith(syncStatus: SyncStatus.synced));
          syncedCount++;
        } catch (e) {
          debugPrint('Sync upload skipped for ${bill.billNumber}: $e');
        }
      } else if (bill.syncStatus == SyncStatus.pendingDelete) {
        try {
          await _remote.deleteBill(
            userId: uid,
            billId: bill.id,
            normalizedBillNumber: bill.normalizedBillNumber,
          );
          await _local.deleteBillPermanently(bill.id);
          syncedCount++;
        } catch (e) {
          debugPrint('Sync delete skipped for ${bill.billNumber}: $e');
        }
      }
    }

    // Pull latest remote bills and merge using updatedAt (last-write-wins)
    try {
      final remoteBills = await _remote.fetchAllBills(uid);
      final localById = <String, Bill>{
        for (final b in await _local.getAllBills(includePendingDelete: true))
          b.id: b,
      };
      for (final remote in remoteBills) {
        final local = localById[remote.id];
        if (local == null) {
          await _local.upsertBill(remote.copyWith(syncStatus: SyncStatus.synced));
          syncedCount++;
        } else if (local.syncStatus == SyncStatus.pendingDelete) {
          // Wait for pending delete flush
          continue;
        } else if (remote.updatedAt.isAfter(local.updatedAt) &&
            local.syncStatus == SyncStatus.synced) {
          await _local.upsertBill(remote.copyWith(syncStatus: SyncStatus.synced));
        }
      }
    } catch (e) {
      debugPrint('Remote pull skipped: $e');
    }

    return syncedCount;
  }

  @override
  Stream<List<Bill>> watchRemoteBills(String userId) =>
      _remote.watchBills(userId);
}
