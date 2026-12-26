import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'package:dsk_bill_app/core/utils/gst_calculator.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/domain/models/product.dart';

/// Holds live form state while creating, editing, or duplicating a GST bill.
class BillEditorController extends ChangeNotifier {
  final Uuid _uuid = const Uuid();

  late String billId;
  late bool isNewBill;
  late String billNumber;
  late DateTime billDate;
  String customerName = '';
  String customerPhone = '';
  String customerAddress = '';
  bool isTaxInclusive = true;
  bool isInterState = false;
  String paymentMethod = 'Cash';
  double? amountReceived;
  double roundOff = 0.0;
  String? signatureBase64;
  String? customLogoBase64;
  String? ownerPhotoBase64;
  bool hideOwnerPhoto = false;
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
    customerPhone = '';
    customerAddress = '';
    isTaxInclusive = true;
    isInterState = false;
    paymentMethod = 'Cash';
    amountReceived = null;
    roundOff = 0.0;
    signatureBase64 = settings.defaultSignatureBase64;
    customLogoBase64 = settings.customLogoBase64;
    ownerPhotoBase64 = settings.ownerPhotoBase64;
    hideOwnerPhoto = settings.hideOwnerPhoto;
    items = <BillItem>[_emptyItem()];
    notifyListeners();
  }

  void initFromBill(Bill bill, {required bool asNew}) {
    billId = asNew ? _uuid.v4() : bill.id;
    isNewBill = asNew;
    billNumber = bill.billNumber;
    billDate = bill.billDate;
    customerName = bill.customerName;
    customerPhone = bill.customerPhone;
    customerAddress = bill.customerAddress;
    isTaxInclusive = bill.isTaxInclusive;
    isInterState = bill.isInterState;
    paymentMethod = bill.paymentMethod;
    amountReceived = bill.amountReceived;
    roundOff = bill.roundOff;
    signatureBase64 = bill.signatureBase64;
    customLogoBase64 = bill.customLogoBase64;
    ownerPhotoBase64 = bill.ownerPhotoBase64;
    hideOwnerPhoto = bill.hideOwnerPhoto;
    items = bill.items.isEmpty
        ? <BillItem>[_emptyItem()]
        : bill.items
            .map(
              (e) => BillItem(
                id: asNew ? _uuid.v4() : e.id,
                description: e.description,
                warranty: e.warranty,
                barcode: e.barcode,
                qrCode: e.qrCode,
                hsnCode: e.hsnCode,
                quantity: e.quantity,
                rate: e.rate,
                gstPercent: e.gstPercent,
                gstClassification: e.gstClassification,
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
        warranty: '',
        hsnCode: '',
        quantity: 1,
        gstPercent: 0.0,
        gstClassification: 'Taxable',
      );

  GstSummary get gstSummary => GstCalculator.summarize(
        items,
        isTaxInclusive: isTaxInclusive,
        isInterState: isInterState,
      );

  double get grandTotal => gstSummary.total.totalAmount;

  double get payableTotal {
    final val = grandTotal + roundOff;
    return val.isFinite && val > 0 ? (val * 100).round() / 100.0 : 0.0;
  }

  double get balanceDue {
    final rec = amountReceived;
    if (rec == null) return 0.0;
    final diff = payableTotal - rec;
    return diff > 0.005 ? (diff * 100).round() / 100.0 : 0.0;
  }

  double get changeToReturn {
    final rec = amountReceived;
    if (rec == null) return 0.0;
    final diff = rec - payableTotal;
    return diff > 0.005 ? (diff * 100).round() / 100.0 : 0.0;
  }

  Uint8List? get signatureBytes {
    final encoded = signatureBase64;
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  void setBillNumber(String value) => billNumber = value;

  void setBillDate(DateTime date) {
    billDate = date;
    notifyListeners();
  }

  void setCustomerName(String value) => customerName = value;
  void setCustomerPhone(String value) => customerPhone = value;
  void setCustomerAddress(String value) => customerAddress = value;

  void setTaxInclusive(bool inclusive) {
    isTaxInclusive = inclusive;
    notifyListeners();
  }

  void setInterState(bool interState) {
    isInterState = interState;
    notifyListeners();
  }

  void setPaymentMethod(String method) {
    paymentMethod = method;
    notifyListeners();
  }

  void setAmountReceived(String raw) {
    final trimmed = raw.trim();
    amountReceived = trimmed.isEmpty ? null : double.tryParse(trimmed);
    notifyListeners();
  }

  void setRoundOff(String raw) {
    final trimmed = raw.trim();
    roundOff = trimmed.isEmpty ? 0.0 : (double.tryParse(trimmed) ?? 0.0);
    notifyListeners();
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

  /// Adds a scanned/registered product to the bill, automatically populating
  /// Barcode, QR ID, Description, Warranty, HSN/SAC, Rate, GST %, QTY = 1.
  ///
  /// Returns `true` if an existing matching row's quantity was incremented.
  bool addProduct(
    Product product, {
    bool incrementIfDuplicate = true,
  }) {
    if (incrementIfDuplicate) {
      final normBc = product.normalizedBarcode;
      final normQr = product.normalizedQrCode;
      final existingIdx = items.indexWhere((e) {
        final itemBc = (e.barcode ?? '').trim().toUpperCase();
        final itemQr = (e.qrCode ?? '').trim().toUpperCase();
        return (normBc.isNotEmpty && itemBc == normBc) ||
            (normQr.isNotEmpty && itemQr == normQr);
      });
      if (existingIdx >= 0) {
        final existing = items[existingIdx];
        final nextQty = (existing.quantity ?? 1) + 1;
        items[existingIdx] = existing.copyWith(
          isManualAmount: false,
          quantity: nextQty,
        );
        notifyListeners();
        return true;
      }
    }

    final newItem = BillItem(
      id: _uuid.v4(),
      description: product.description,
      warranty: product.warranty,
      barcode: product.barcode.isEmpty ? null : product.barcode,
      qrCode: product.qrCode.isEmpty ? null : product.qrCode,
      hsnCode: product.hsnCode,
      quantity: 1,
      rate: product.rate,
      gstPercent: product.gstPercent,
      gstClassification: product.gstClassification,
      isManualAmount: false,
    );

    if (items.length == 1 && !items.first.hasContent) {
      items = <BillItem>[newItem];
    } else {
      items.add(newItem);
    }
    notifyListeners();
    return false;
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
    notifyListeners();
  }

  void updateItemWarranty(String itemId, String warranty) {
    final idx = items.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    items[idx] = items[idx].copyWith(warranty: warranty);
  }

  void updateItemHsn(String itemId, String hsn) {
    final idx = items.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    items[idx] = items[idx].copyWith(hsnCode: hsn);
  }

  void updateItemGstPercent(String itemId, double gstPercent) {
    final idx = items.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    items[idx] = items[idx].copyWith(gstPercent: gstPercent);
    notifyListeners();
  }

  void updateItemGstClassification(String itemId, String cls) {
    final idx = items.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    items[idx] = items[idx].copyWith(
      gstClassification: cls,
      gstPercent: cls == 'Taxable' ? items[idx].gstPercent : 0.0,
    );
    notifyListeners();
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
      manualAmount:
          isManual && current.manualAmount == null && current.baseAmount > 0
              ? current.baseAmount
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
      customerPhone: customerPhone.trim(),
      customerAddress: customerAddress.trim(),
      items: filteredItems.isEmpty ? items : filteredItems,
      isTaxInclusive: isTaxInclusive,
      isInterState: isInterState,
      paymentMethod: paymentMethod,
      amountReceived: amountReceived,
      roundOff: roundOff,
      companyName: originalBill?.companyName ?? settings.companyName,
      ownerName: originalBill?.ownerName ?? settings.ownerName,
      designation: originalBill?.designation ?? settings.designation,
      businessAddress:
          originalBill?.businessAddress ?? settings.businessAddress,
      businessPhone: originalBill?.businessPhone ?? settings.phone,
      website: originalBill?.website ?? settings.website,
      businessGstin: originalBill?.businessGstin ?? settings.gstin,
      signatureBase64: signatureBase64,
      customLogoBase64: originalBill?.customLogoBase64 ?? customLogoBase64,
      ownerPhotoBase64: originalBill?.ownerPhotoBase64 ?? ownerPhotoBase64,
      hideOwnerPhoto: originalBill?.hideOwnerPhoto ?? hideOwnerPhoto,
      isDraft: isDraft,
      syncStatus: isDraft ? SyncStatus.draftLocal : SyncStatus.pendingUpload,
      createdAt: originalBill?.createdAt ?? now,
      updatedAt: now,
    );
  }
}
