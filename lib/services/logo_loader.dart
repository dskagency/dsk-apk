import 'package:flutter/services.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';

/// Loads the exact unmodified official DSK Agency logo from app assets.
///
/// Never alters, crops, or recolors the image bytes. Returns `null` if the
/// owner has not yet copied `dsk_logo.png` into `assets/images/`.
class LogoLoader {
  LogoLoader._();

  static Uint8List? _cachedBytes;
  static String? _cachedAssetPath;
  static bool _attempted = false;

  static String? get resolvedAssetPath => _cachedAssetPath;

  static Future<Uint8List?> loadBytes({bool forceRefresh = false}) async {
    if (_attempted && !forceRefresh) {
      return _cachedBytes;
    }
    _attempted = true;

    for (final path in AppDefaults.logoAssetCandidates) {
      try {
        final data = await rootBundle.load(path);
        final bytes = data.buffer.asUint8List();
        if (bytes.isNotEmpty) {
          _cachedBytes = bytes;
          _cachedAssetPath = path;
          return _cachedBytes;
        }
      } catch (_) {
        // Asset not present yet; try next candidate.
      }
    }

    _cachedBytes = null;
    _cachedAssetPath = null;
    return null;
  }
}
