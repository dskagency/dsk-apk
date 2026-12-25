import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';

/// Holds live form state while creating, editing, or duplicating a cash bill.
class BillEditorController extends ChangeNotifier {
  final Uuid _uuid = const Uuid();

  late String billId;
  late bool isNewBill;
  late String billNumber;
  late DateTime billDate;
  String customerName = '';
  String customerAddress = '';
  String? signatureBase64;
  List<BillItem> items = <BillItem>[];

  BillEditorController();

  void initNew({
    required String suggestedBillNumber,
    required BusinessSettings settings,
  }) {
    billId = _uuid.v4();
    isNewBill = true;
    billNumber = suggestedBillNumber;
    billDate = DateTime.now();
    customerName = '';
    customerAddress = '';
    signatureBase64 = settings.defaultSignatureBase64;
    items = <BillItem>[_emptyItem()];
    notifyListeners();
  }

  void initFromBill(Bill bill, {required bool asNew}) {
    billId = asNew ? _uuid.v4() : bill.id;
    isNewBill = asNew;
    billNumber = bill.billNumber;
    billDate = bill.billDate;
    customerName = bill.customerName;
    customerAddress = bill.customerAddress;
    signatureBase64 = bill.signatureBase64;
    items = bill.items.isEmpty
        ? <BillItem>[_emptyItem()]
        : bill.items
            .map(
              (e) => BillItem(
                id: asNew ? _uuid.v4() : e.id,
                description: e.description,
                quantity: e.quantity,
                rate: e.rate,
                isManualAmount: e.isManualAmount,
                manualAmount: e.manualAmount,
              ),
            )
            .toList();
    notifyListeners();
  }

  BillItem _emptyItem() => BillItem(
        id: _uuid.v4(),
        description: '',
        quantity: 1,
      );

  double get grandTotal =>
      items.fold<double>(0.0, (sum, item) => sum + item.amount);

  Uint8List? get signatureBytes {
    final encoded = signatureBase64;
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  void setBillNumber(String value) {
    billNumber = value;
  }

  void setBillDate(DateTime date) {
    billDate = date;
    notifyListeners();
  }

  void setCustomerName(String value) {
    customerName = value;
  }

  void setCustomerAddress(String value) {
    customerAddress = value;
  }

  void setSignature(Uint8List? pngBytes) {
    signatureBase64 =
        pngBytes == null || pngBytes.isEmpty ? null : base64Encode(pngBytes);
    notifyListeners();
  }

  void addItemRow() {
    items.add(_emptyItem());
    notifyListeners();
  }

  void removeItemRow(String itemId) {
    if (items.length <= 1) {
      items = <BillItem>[_emptyItem()];
    } else {
      items.removeWhere((e) => e.id == itemId);
    }
    notifyListeners();
  }

  void updateItemDescription(String itemId, String description) {
    final idx = items.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    items[idx] = items[idx].copyWith(description: description);
  }

  void updateItemQuantity(String itemId, String raw) {
    final idx = items.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    final parsed = double.tryParse(raw.trim());
    items[idx] = items[idx].copyWith(
      quantity: parsed,
      clearQuantity: raw.trim().isEmpty,
    );
    notifyListeners();
  }

  void updateItemRate(String itemId, String raw) {
    final idx = items.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    final parsed = double.tryParse(raw.trim());
    items[idx] = items[idx].copyWith(
      rate: parsed,
      clearRate: raw.trim().isEmpty,
    );
    notifyListeners();
  }

  void toggleManualAmount(String itemId, bool isManual) {
    final idx = items.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    final current = items[idx];
    items[idx] = current.copyWith(
      isManualAmount: isManual,
      manualAmount: isManual && current.manualAmount == null && current.amount > 0
          ? current.amount
          : current.manualAmount,
    );
    notifyListeners();
  }

  void updateManualAmount(String itemId, String raw) {
    final idx = items.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    final parsed = double.tryParse(raw.trim());
    items[idx] = items[idx].copyWith(
      manualAmount: parsed,
      clearManualAmount: raw.trim().isEmpty,
    );
    notifyListeners();
  }

  /// Builds a [Bill] object using the latest [settings] snapshot.
  Bill buildBill({
    required BusinessSettings settings,
    required bool isDraft,
    Bill? originalBill,
  }) {
    final now = DateTime.now();
    final filteredItems = items.where((e) => e.hasContent).toList();
    return Bill(
      id: billId,
      billNumber: billNumber.trim(),
      billDate: billDate,
      customerName: customerName.trim(),
      customerAddress: customerAddress.trim(),
      items: filteredItems.isEmpty ? items : filteredItems,
      companyName: originalBill?.companyName ?? settings.companyName,
      ownerName: originalBill?.ownerName ?? settings.ownerName,
      designation: originalBill?.designation ?? settings.designation,
      businessAddress:
          originalBill?.businessAddress ?? settings.businessAddress,
      businessPhone: originalBill?.businessPhone ?? settings.phone,
      website: originalBill?.website ?? settings.website,
      signatureBase64: signatureBase64,
      isDraft: isDraft,
      syncStatus: isDraft ? SyncStatus.draftLocal : SyncStatus.pendingUpload,
      createdAt: originalBill?.createdAt ?? now,
      updatedAt: now,
    );
  }
}
