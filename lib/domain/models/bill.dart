import 'dart:convert';
import 'dart:typed_data';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/utils/gst_calculator.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';

/// Synchronization state of a locally stored bill.
enum SyncStatus {
  synced,
  pendingUpload,
  pendingDelete,
  draftLocal,
}

extension SyncStatusX on SyncStatus {
  String get wireValue {
    switch (this) {
      case SyncStatus.synced:
        return 'synced';
      case SyncStatus.pendingUpload:
        return 'pendingUpload';
      case SyncStatus.pendingDelete:
        return 'pendingDelete';
      case SyncStatus.draftLocal:
        return 'draftLocal';
    }
  }

  static SyncStatus fromWire(String? value) {
    switch (value) {
      case 'synced':
        return SyncStatus.synced;
      case 'pendingUpload':
        return SyncStatus.pendingUpload;
      case 'pendingDelete':
        return SyncStatus.pendingDelete;
      case 'draftLocal':
      default:
        return SyncStatus.draftLocal;
    }
  }
}

/// Complete GST billing model for DSK AGENCY IT & SECURITY SOLUTION.
///
/// Contains ZERO bank account fields. Supports both tax-inclusive and
/// tax-exclusive pricing, intra-state (CGST+SGST) and inter-state (IGST),
/// customer phone number, payment tracking, and historical business snapshots.
class Bill {
  final String id;
  final String billNumber;
  final DateTime billDate;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final List<BillItem> items;

  // GST mode flags
  final bool isTaxInclusive;
  final bool isInterState;

  // Payment details
  final String paymentMethod;
  final double? amountReceived;
  final double roundOff;

  // Snapshot of business details captured when bill was created
  final String companyName;
  final String ownerName;
  final String designation;
  final String businessAddress;
  final String businessPhone;
  final String website;
  final String businessGstin;

  // Optional per-bill snapshots
  final String? signatureBase64;
  final String? customLogoBase64;
  final String? ownerPhotoBase64;
  final bool hideOwnerPhoto;

  // Metadata
  final bool isDraft;
  final SyncStatus syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Bill({
    required this.id,
    required this.billNumber,
    required this.billDate,
    required this.customerName,
    this.customerPhone = '',
    required this.customerAddress,
    required this.items,
    this.isTaxInclusive = true,
    this.isInterState = false,
    this.paymentMethod = 'Cash',
    this.amountReceived,
    this.roundOff = 0.0,
    required this.companyName,
    required this.ownerName,
    required this.designation,
    required this.businessAddress,
    required this.businessPhone,
    required this.website,
    this.businessGstin = AppDefaults.gstin,
    this.signatureBase64,
    this.customLogoBase64,
    this.ownerPhotoBase64,
    this.hideOwnerPhoto = false,
    this.isDraft = false,
    this.syncStatus = SyncStatus.pendingUpload,
    required this.createdAt,
    required this.updatedAt,
  });

  String get normalizedBillNumber => billNumber.trim().toUpperCase();

  /// Reconciled GST summary computed using exact integer-paise math.
  GstSummary get gstSummary => GstCalculator.summarize(
        items,
        isTaxInclusive: isTaxInclusive,
        isInterState: isInterState,
      );

  /// Sum of all line item taxable values before tax.
  double get totalTaxableValue => gstSummary.total.taxableValue;

  /// Total GST collected (CGST + SGST + IGST).
  double get totalGstAmount => gstSummary.total.totalTax;

  /// Exact invoice total before optional round-off adjustment.
  double get grandTotal => gstSummary.total.totalAmount;

  /// Net payable after transparent round-off adjustment.
  double get payableTotal {
    final val = grandTotal + roundOff;
    return val.isFinite && val > 0 ? (val * 100).round() / 100.0 : 0.0;
  }

  /// Positive amount still owed when `amountReceived < payableTotal`.
  double get balanceDue {
    final rec = amountReceived;
    if (rec == null) return 0.0;
    final diff = payableTotal - rec;
    return diff > 0.005 ? (diff * 100).round() / 100.0 : 0.0;
  }

  /// Change to return to customer when `amountReceived > payableTotal`.
  double get changeToReturn {
    final rec = amountReceived;
    if (rec == null) return 0.0;
    final diff = rec - payableTotal;
    return diff > 0.005 ? (diff * 100).round() / 100.0 : 0.0;
  }

  Uint8List? get signatureBytes => _decode(signatureBase64);
  Uint8List? get customLogoBytes => _decode(customLogoBase64);
  Uint8List? get ownerPhotoBytes => _decode(ownerPhotoBase64);

  static Uint8List? _decode(String? encoded) {
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  factory Bill.fromSettings({
    required String id,
    required String billNumber,
    required DateTime billDate,
    required String customerName,
    String customerPhone = '',
    required String customerAddress,
    required List<BillItem> items,
    required BusinessSettings settings,
    bool isTaxInclusive = true,
    bool isInterState = false,
    String paymentMethod = 'Cash',
    double? amountReceived,
    double roundOff = 0.0,
    String? signatureBase64,
    bool isDraft = false,
    SyncStatus syncStatus = SyncStatus.pendingUpload,
  }) {
    final now = DateTime.now();
    return Bill(
      id: id,
      billNumber: billNumber.trim(),
      billDate: billDate,
      customerName: customerName.trim(),
      customerPhone: customerPhone.trim(),
      customerAddress: customerAddress.trim(),
      items: items,
      isTaxInclusive: isTaxInclusive,
      isInterState: isInterState,
      paymentMethod: paymentMethod,
      amountReceived: amountReceived,
      roundOff: roundOff,
      companyName: settings.companyName,
      ownerName: settings.ownerName,
      designation: settings.designation,
      businessAddress: settings.businessAddress,
      businessPhone: settings.phone,
      website: settings.website,
      businessGstin: settings.gstin,
      signatureBase64: signatureBase64 ?? settings.defaultSignatureBase64,
      customLogoBase64: settings.customLogoBase64,
      ownerPhotoBase64: settings.ownerPhotoBase64,
      hideOwnerPhoto: settings.hideOwnerPhoto,
      isDraft: isDraft,
      syncStatus: syncStatus,
      createdAt: now,
      updatedAt: now,
    );
  }

  Bill copyWith({
    String? id,
    String? billNumber,
    DateTime? billDate,
    String? customerName,
    String? customerPhone,
    String? customerAddress,
    List<BillItem>? items,
    bool? isTaxInclusive,
    bool? isInterState,
    String? paymentMethod,
    double? amountReceived,
    bool clearAmountReceived = false,
    double? roundOff,
    String? companyName,
    String? ownerName,
    String? designation,
    String? businessAddress,
    String? businessPhone,
    String? website,
    String? businessGstin,
    String? signatureBase64,
    bool clearSignature = false,
    String? customLogoBase64,
    bool clearCustomLogo = false,
    String? ownerPhotoBase64,
    bool clearOwnerPhoto = false,
    bool? hideOwnerPhoto,
    bool? isDraft,
    SyncStatus? syncStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Bill(
      id: id ?? this.id,
      billNumber: billNumber ?? this.billNumber,
      billDate: billDate ?? this.billDate,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      customerAddress: customerAddress ?? this.customerAddress,
      items: items ?? this.items,
      isTaxInclusive: isTaxInclusive ?? this.isTaxInclusive,
      isInterState: isInterState ?? this.isInterState,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      amountReceived:
          clearAmountReceived ? null : (amountReceived ?? this.amountReceived),
      roundOff: roundOff ?? this.roundOff,
      companyName: companyName ?? this.companyName,
      ownerName: ownerName ?? this.ownerName,
      designation: designation ?? this.designation,
      businessAddress: businessAddress ?? this.businessAddress,
      businessPhone: businessPhone ?? this.businessPhone,
      website: website ?? this.website,
      businessGstin: businessGstin ?? this.businessGstin,
      signatureBase64:
          clearSignature ? null : (signatureBase64 ?? this.signatureBase64),
      customLogoBase64: clearCustomLogo
          ? null
          : (customLogoBase64 ?? this.customLogoBase64),
      ownerPhotoBase64: clearOwnerPhoto
          ? null
          : (ownerPhotoBase64 ?? this.ownerPhotoBase64),
      hideOwnerPhoto: hideOwnerPhoto ?? this.hideOwnerPhoto,
      isDraft: isDraft ?? this.isDraft,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toRemoteMap() => <String, dynamic>{
        'id': id,
        'billNumber': billNumber.trim(),
        'normalizedBillNumber': normalizedBillNumber,
        'billDate': billDate.toUtc().toIso8601String(),
        'customerName': customerName.trim(),
        'customerPhone': customerPhone.trim(),
        'customerAddress': customerAddress.trim(),
        'items': items.map((e) => e.toMap()).toList(),
        'isTaxInclusive': isTaxInclusive,
        'isInterState': isInterState,
        'taxableTotal': totalTaxableValue,
        'gstTotal': totalGstAmount,
        'grandTotal': grandTotal,
        'roundOff': roundOff,
        'payableTotal': payableTotal,
        'paymentMethod': paymentMethod,
        'amountReceived': amountReceived,
        'companyName': companyName,
        'ownerName': ownerName,
        'designation': designation,
        'businessAddress': businessAddress,
        'businessPhone': businessPhone,
        'website': website,
        'businessGstin': businessGstin,
        'signatureBase64': signatureBase64,
        'customLogoBase64': customLogoBase64,
        'ownerPhotoBase64': ownerPhotoBase64,
        'hideOwnerPhoto': hideOwnerPhoto,
        'isDraft': isDraft,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toLocalMap() {
    final map = toRemoteMap();
    map['syncStatus'] = syncStatus.wireValue;
    return map;
  }

  factory Bill.fromMap(
    Map<String, dynamic> map, {
    SyncStatus fallbackSyncStatus = SyncStatus.synced,
  }) {
    final rawItems = map['items'];
    final parsedItems = <BillItem>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map) {
          parsedItems.add(BillItem.fromMap(Map<String, dynamic>.from(entry)));
        }
      }
    }

    final rawRec = map['amountReceived'];
    final parsedRec = rawRec is num
        ? rawRec.toDouble()
        : (rawRec == null ? null : double.tryParse(rawRec.toString()));
    final rawRound = map['roundOff'];
    final parsedRound = rawRound is num
        ? rawRound.toDouble()
        : double.tryParse(rawRound?.toString() ?? '') ?? 0.0;

    return Bill(
      id: (map['id'] as String?) ?? '',
      billNumber: (map['billNumber'] as String?) ?? '',
      billDate: _parseDate(map['billDate']) ?? DateTime.now(),
      customerName: (map['customerName'] as String?) ?? '',
      customerPhone: (map['customerPhone'] as String?) ?? '',
      customerAddress: (map['customerAddress'] as String?) ?? '',
      items: parsedItems,
      isTaxInclusive: (map['isTaxInclusive'] as bool?) ?? true,
      isInterState: (map['isInterState'] as bool?) ?? false,
      paymentMethod: (map['paymentMethod'] as String?)?.isNotEmpty == true
          ? (map['paymentMethod'] as String)
          : 'Cash',
      amountReceived: parsedRec,
      roundOff: parsedRound.isFinite ? parsedRound : 0.0,
      companyName: (map['companyName'] as String?) ?? AppDefaults.companyName,
      ownerName: (map['ownerName'] as String?) ?? AppDefaults.ownerName,
      designation: (map['designation'] as String?) ?? AppDefaults.designation,
      businessAddress:
          (map['businessAddress'] as String?) ?? AppDefaults.address,
      businessPhone: (map['businessPhone'] as String?) ?? AppDefaults.phone,
      website: (map['website'] as String?) ?? AppDefaults.website,
      businessGstin: (map['businessGstin'] as String?)?.isNotEmpty == true
          ? (map['businessGstin'] as String)
          : AppDefaults.gstin,
      signatureBase64: map['signatureBase64'] as String?,
      customLogoBase64: map['customLogoBase64'] as String?,
      ownerPhotoBase64: map['ownerPhotoBase64'] as String?,
      hideOwnerPhoto: (map['hideOwnerPhoto'] as bool?) ?? false,
      isDraft: (map['isDraft'] as bool?) ?? false,
      syncStatus: map['syncStatus'] is String
          ? SyncStatusX.fromWire(map['syncStatus'] as String)
          : fallbackSyncStatus,
      createdAt: _parseDate(map['createdAt']) ?? DateTime.now(),
      updatedAt: _parseDate(map['updatedAt']) ?? DateTime.now(),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value.toLocal();
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    try {
      final dynamic dt = value.toDate();
      if (dt is DateTime) return dt.toLocal();
    } catch (_) {}
    return null;
  }
}
