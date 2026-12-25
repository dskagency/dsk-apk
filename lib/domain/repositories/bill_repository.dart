import 'package:dsk_bill_app/domain/models/bill.dart';

/// Exception thrown when attempting to save a bill with a duplicate bill number.
class DuplicateBillNumberException implements Exception {
  final String billNumber;
  DuplicateBillNumberException(this.billNumber);

  @override
  String toString() =>
      'Bill number "$billNumber" is already used. Please choose another bill number.';
}

abstract class BillRepository {
  Future<List<Bill>> getAllBills();
  Future<Bill?> getBillById(String id);
  Future<bool> isBillNumberUsed(String billNumber, {String? excludeBillId});
  Future<Bill> saveBill(Bill bill);
  Future<void> deleteBill(String billId);
  Future<int> syncPendingBills({String? userId});
  Stream<List<Bill>> watchRemoteBills(String userId);
}
