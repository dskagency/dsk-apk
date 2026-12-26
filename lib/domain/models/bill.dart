import 'dart:convert';
import 'dart:typed_data';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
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

/// Complete cash bill model for DSK AGENCY IT & SECURITY SOLUTION.
///
/// Contains strictly non-tax cash bill fields (no GST/tax fields exist).
class Bill {
  final String id;
  final String billNumber;
  final DateTime billDate;
  final String customerName;
  final String customerAddress;
  final List<BillItem> items;

  // Snapshot of business details captured on the bill
  final String companyName;
  final String ownerName;
  final String designation;
  final String businessAddress;
  final String businessPhone;
  final String website;

  // Optional per-bill owner signature PNG bytes (base64 encoded for storage)
  final String? signatureBase64;
  // Optional historical snapshot of a custom logo override (null = original asset)
  final String? customLogoBase64;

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
    required this.customerAddress,
    required this.items,
    required this.companyName,
    required this.ownerName,
    required this.designation,
    required this.businessAddress,
    required this.businessPhone,
    required this.website,
    this.signatureBase64,
    this.customLogoBase64,
    this.isDraft = false,
    this.syncStatus = SyncStatus.pendingUpload,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Uppercase trimmed bill number used for duplicate prevention & search.
  String get normalizedBillNumber => billNumber.trim().toUpperCase();

  /// Total bill amount (sum of all line items; zero tax).
  double get grandTotal =>
      items.fold<double>(0.0, (sum, item) => sum + item.amount);

  /// Decoded PNG signature bytes, if present and valid.
  Uint8List? get signatureBytes {
    final encoded = signatureBase64;
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  /// Decoded custom logo bytes, if this bill captured a custom override.
  Uint8List? get customLogoBytes {
    final encoded = customLogoBase64;
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  /// Convenience factory that populates business snapshot fields from settings.
  factory Bill.fromSettings({
    required String id,
    required String billNumber,
    required DateTime billDate,
    required String customerName,
    required String customerAddress,
    required List<BillItem> items,
    required BusinessSettings settings,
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
      customerAddress: customerAddress.trim(),
      items: items,
      companyName: settings.companyName,
      ownerName: settings.ownerName,
      designation: settings.designation,
      businessAddress: settings.businessAddress,
      businessPhone: settings.phone,
      website: settings.website,
      signatureBase64: signatureBase64 ?? settings.defaultSignatureBase64,
      customLogoBase64: settings.customLogoBase64,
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
    String? customerAddress,
    List<BillItem>? items,
    String? companyName,
    String? ownerName,
    String? designation,
    String? businessAddress,
    String? businessPhone,
    String? website,
    String? signatureBase64,
    bool clearSignature = false,
    String? customLogoBase64,
    bool clearCustomLogo = false,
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
      customerAddress: customerAddress ?? this.customerAddress,
      items: items ?? this.items,
      companyName: companyName ?? this.companyName,
      ownerName: ownerName ?? this.ownerName,
      designation: designation ?? this.designation,
      businessAddress: businessAddress ?? this.businessAddress,
      businessPhone: businessPhone ?? this.businessPhone,
      website: website ?? this.website,
      signatureBase64:
          clearSignature ? null : (signatureBase64 ?? this.signatureBase64),
      customLogoBase64: clearCustomLogo
          ? null
          : (customLogoBase64 ?? this.customLogoBase64),
      isDraft: isDraft ?? this.isDraft,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Map for Firestore cloud storage.
  Map<String, dynamic> toRemoteMap() => <String, dynamic>{
        'id': id,
        'billNumber': billNumber.trim(),
        'normalizedBillNumber': normalizedBillNumber,
        'billDate': billDate.toUtc().toIso8601String(),
        'customerName': customerName.trim(),
        'customerAddress': customerAddress.trim(),
        'items': items.map((e) => e.toMap()).toList(),
        'grandTotal': grandTotal,
        'companyName': companyName,
        'ownerName': ownerName,
        'designation': designation,
        'businessAddress': businessAddress,
        'businessPhone': businessPhone,
        'website': website,
        'signatureBase64': signatureBase64,
        'customLogoBase64': customLogoBase64,
        'isDraft': isDraft,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  /// Map for local offline storage (includes sync status).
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

    return Bill(
      id: (map['id'] as String?) ?? '',
      billNumber: (map['billNumber'] as String?) ?? '',
      billDate: _parseDate(map['billDate']) ?? DateTime.now(),
      customerName: (map['customerName'] as String?) ?? '',
      customerAddress: (map['customerAddress'] as String?) ?? '',
      items: parsedItems,
      companyName: (map['companyName'] as String?) ?? AppDefaults.companyName,
      ownerName: (map['ownerName'] as String?) ?? AppDefaults.ownerName,
      designation: (map['designation'] as String?) ?? AppDefaults.designation,
      businessAddress:
          (map['businessAddress'] as String?) ?? AppDefaults.address,
      businessPhone: (map['businessPhone'] as String?) ?? AppDefaults.phone,
      website: (map['website'] as String?) ?? AppDefaults.website,
      signatureBase64: map['signatureBase64'] as String?,
      customLogoBase64: map['customLogoBase64'] as String?,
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
    // Support Firestore Timestamp without importing cloud_firestore in domain layer
    try {
      final dynamic dt = value.toDate();
      if (dt is DateTime) return dt.toLocal();
    } catch (_) {
      // Ignore if not a Timestamp
    }
    return null;
  }
}
