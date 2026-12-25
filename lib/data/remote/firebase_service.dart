import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'package:dsk_bill_app/data/remote/firebase_options.dart';

/// Initializes Firebase safely and enables Cloud Firestore offline persistence.
///
/// If Firebase credentials have not been added yet, the app continues running
/// seamlessly in Local Offline Mode instead of crashing.
class FirebaseService {
  FirebaseService._();

  static bool _initialized = false;
  static bool _available = false;
  static String? _statusMessage;

  static bool get isAvailable => _available;
  static String? get statusMessage => _statusMessage;

  static FirebaseAuth? get auth =>
      _available ? FirebaseAuth.instance : null;

  static FirebaseFirestore? get firestore =>
      _available ? FirebaseFirestore.instance : null;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    if (!DefaultFirebaseOptions.isConfigured) {
      _available = false;
      _statusMessage =
          'Cloud sync is not configured yet. Running in Local Offline Mode. See FIREBASE_SETUP.md to connect two-phone sync.';
      return;
    }

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      // Enable offline Firestore caching on mobile & supported platforms
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );

      _available = true;
      _statusMessage = null;
    } catch (e) {
      _available = false;
      _statusMessage = 'Unable to start Firebase: $e';
      debugPrint(_statusMessage);
    }
  }
}
