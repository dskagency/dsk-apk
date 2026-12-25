// Placeholder Firebase configuration file.
//
// Replace this file by running:
//   flutterfire configure
//
// See FIREBASE_SETUP.md for complete step-by-step instructions.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static const String _placeholder = 'REPLACE_WITH_FIREBASE_CONFIG';

  /// Returns true only after real Firebase credentials are configured.
  static bool get isConfigured {
    final options = currentPlatformOrNull;
    if (options == null) return false;
    return !options.apiKey.startsWith(_placeholder) &&
        !options.projectId.startsWith(_placeholder);
  }

  static FirebaseOptions? get currentPlatformOrNull {
    try {
      return currentPlatform;
    } catch (_) {
      return null;
    }
  }

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not configured for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: _placeholder,
    appId: _placeholder,
    messagingSenderId: _placeholder,
    projectId: _placeholder,
    authDomain: _placeholder,
    storageBucket: _placeholder,
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: _placeholder,
    appId: _placeholder,
    messagingSenderId: _placeholder,
    projectId: _placeholder,
    storageBucket: _placeholder,
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: _placeholder,
    appId: _placeholder,
    messagingSenderId: _placeholder,
    projectId: _placeholder,
    storageBucket: _placeholder,
    iosBundleId: 'com.dskagency.billapp',
  );
}
