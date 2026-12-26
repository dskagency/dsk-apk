import 'dart:convert';
import 'dart:typed_data';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';

/// Editable business settings stored locally and synced with Cloud Firestore.
class BusinessSettings {
  final String companyName;
  final String ownerName;
  final String designation;
  final String businessAddress;
  final String phone;
  final String website;
  final String billPrefix;
  final int nextBillNumber;
  final int billNumberPadding;
  final String? defaultSignatureBase64;
  /// Optional owner-uploaded logo override. When null, the original unmodified
  /// `assets/images/dsk_logo.png` asset is always used.
  final String? customLogoBase64;
  final DateTime updatedAt;

  const BusinessSettings({
    required this.companyName,
    required this.ownerName,
    required this.designation,
    required this.businessAddress,
    required this.phone,
    required this.website,
    required this.billPrefix,
    required this.nextBillNumber,
    required this.billNumberPadding,
    this.defaultSignatureBase64,
    this.customLogoBase64,
    required this.updatedAt,
  });

  factory BusinessSettings.defaults() => BusinessSettings(
        companyName: AppDefaults.companyName,
        ownerName: AppDefaults.ownerName,
        designation: AppDefaults.designation,
        businessAddress: AppDefaults.address,
        phone: AppDefaults.phone,
        website: AppDefaults.website,
        billPrefix: AppDefaults.defaultBillPrefix,
        nextBillNumber: AppDefaults.defaultNextBillNumber,
        billNumberPadding: AppDefaults.defaultBillNumberPadding,
        defaultSignatureBase64: null,
        customLogoBase64: null,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );

  /// Formats a sequence integer using the configured prefix and padding.
  String formatBillNumber(int sequence) {
    final cleanPrefix = billPrefix.trim().toUpperCase();
    final safeSeq = sequence < 1 ? 1 : sequence;
    final safePad = billNumberPadding.clamp(1, 8);
    final padded = safeSeq.toString().padLeft(safePad, '0');
    if (cleanPrefix.isEmpty) {
      return padded;
    }
    return '$cleanPrefix-$padded';
  }

  String get previewNextBillNumber => formatBillNumber(nextBillNumber);

  Uint8List? get defaultSignatureBytes {
    final encoded = defaultSignatureBase64;
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  Uint8List? get customLogoBytes {
    final encoded = customLogoBase64;
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  BusinessSettings copyWith({
    String? companyName,
    String? ownerName,
    String? designation,
    String? businessAddress,
    String? phone,
    String? website,
    String? billPrefix,
    int? nextBillNumber,
    int? billNumberPadding,
    String? defaultSignatureBase64,
    bool clearDefaultSignature = false,
    String? customLogoBase64,
    bool clearCustomLogo = false,
    DateTime? updatedAt,
  }) {
    return BusinessSettings(
      companyName: companyName ?? this.companyName,
      ownerName: ownerName ?? this.ownerName,
      designation: designation ?? this.designation,
      businessAddress: businessAddress ?? this.businessAddress,
      phone: phone ?? this.phone,
      website: website ?? this.website,
      billPrefix: billPrefix ?? this.billPrefix,
      nextBillNumber: nextBillNumber ?? this.nextBillNumber,
      billNumberPadding: billNumberPadding ?? this.billNumberPadding,
      defaultSignatureBase64: clearDefaultSignature
          ? null
          : (defaultSignatureBase64 ?? this.defaultSignatureBase64),
      customLogoBase64: clearCustomLogo
          ? null
          : (customLogoBase64 ?? this.customLogoBase64),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'companyName': companyName.trim(),
        'ownerName': ownerName.trim(),
        'designation': designation.trim(),
        'businessAddress': businessAddress.trim(),
        'phone': phone.trim(),
        'website': website.trim(),
        'billPrefix': billPrefix.trim().toUpperCase(),
        'nextBillNumber': nextBillNumber < 1 ? 1 : nextBillNumber,
        'billNumberPadding': billNumberPadding.clamp(1, 8),
        'defaultSignatureBase64': defaultSignatureBase64,
        'customLogoBase64': customLogoBase64,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory BusinessSettings.fromMap(Map<String, dynamic> map) {
    final rawNext = map['nextBillNumber'];
    final parsedNext = rawNext is int
        ? rawNext
        : int.tryParse(rawNext?.toString() ?? '') ??
            AppDefaults.defaultNextBillNumber;
    final rawPad = map['billNumberPadding'];
    final parsedPad = rawPad is int
        ? rawPad
        : int.tryParse(rawPad?.toString() ?? '') ??
            AppDefaults.defaultBillNumberPadding;

    DateTime parsedUpdated = DateTime.now();
    final rawUpdated = map['updatedAt'];
    if (rawUpdated is String) {
      parsedUpdated = DateTime.tryParse(rawUpdated)?.toLocal() ?? DateTime.now();
    } else if (rawUpdated != null) {
      try {
        final dynamic dt = rawUpdated.toDate();
        if (dt is DateTime) parsedUpdated = dt.toLocal();
      } catch (_) {}
    }

    return BusinessSettings(
      companyName: (map['companyName'] as String?)?.trim().isNotEmpty == true
          ? (map['companyName'] as String).trim()
          : AppDefaults.companyName,
      ownerName: (map['ownerName'] as String?)?.trim().isNotEmpty == true
          ? (map['ownerName'] as String).trim()
          : AppDefaults.ownerName,
      designation: (map['designation'] as String?)?.trim().isNotEmpty == true
          ? (map['designation'] as String).trim()
          : AppDefaults.designation,
      businessAddress:
          (map['businessAddress'] as String?)?.trim().isNotEmpty == true
              ? (map['businessAddress'] as String).trim()
              : AppDefaults.address,
      phone: (map['phone'] as String?)?.trim() ?? AppDefaults.phone,
      website: (map['website'] as String?)?.trim().isNotEmpty == true
          ? (map['website'] as String).trim()
          : AppDefaults.website,
      billPrefix: (map['billPrefix'] as String?)?.trim() ??
          AppDefaults.defaultBillPrefix,
      nextBillNumber: parsedNext < 1 ? 1 : parsedNext,
      billNumberPadding: parsedPad.clamp(1, 8),
      defaultSignatureBase64: map['defaultSignatureBase64'] as String?,
      customLogoBase64: map['customLogoBase64'] as String?,
      updatedAt: parsedUpdated,
    );
  }
}
