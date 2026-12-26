import 'package:flutter/services.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';

/// Loads the unmodified owner photograph (`assets/images/owner_photo.*`).
///
/// Always kept completely separate from the official DSK Agency shop logo.
class OwnerPhotoLoader {
  OwnerPhotoLoader._();

  static Uint8List? _cachedBytes;
  static bool _attempted = false;

  static Future<Uint8List?> loadBytes({bool forceRefresh = false}) async {
    if (_attempted && !forceRefresh) return _cachedBytes;
    _attempted = true;

    for (final path in AppDefaults.ownerPhotoAssetCandidates) {
      try {
        final data = await rootBundle.load(path);
        final bytes = data.buffer.asUint8List();
        if (bytes.isNotEmpty) {
          _cachedBytes = bytes;
          return _cachedBytes;
        }
      } catch (_) {}
    }

    _cachedBytes = null;
    return null;
  }
}
