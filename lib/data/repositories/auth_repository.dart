import 'package:firebase_auth/firebase_auth.dart';

import 'package:dsk_bill_app/data/remote/firebase_service.dart';

/// Handles Firebase Authentication so the same authorized account works on
/// both the iPhone and Android phone.
class AuthRepository {
  User? get currentUser => FirebaseService.auth?.currentUser;

  bool get isCloudConfigured => FirebaseService.isAvailable;

  Stream<User?> authStateChanges() {
    final auth = FirebaseService.auth;
    if (auth == null) return const Stream.empty();
    return auth.authStateChanges();
  }

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final auth = FirebaseService.auth;
    if (auth == null) {
      throw StateError(
        FirebaseService.statusMessage ??
            'Firebase is not configured yet. Follow FIREBASE_SETUP.md.',
      );
    }
    return auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> createAccount({
    required String email,
    required String password,
  }) async {
    final auth = FirebaseService.auth;
    if (auth == null) {
      throw StateError(
        FirebaseService.statusMessage ??
            'Firebase is not configured yet. Follow FIREBASE_SETUP.md.',
      );
    }
    return auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> sendPasswordReset(String email) async {
    final auth = FirebaseService.auth;
    if (auth == null) {
      throw StateError('Firebase is not configured yet.');
    }
    await auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() async {
    await FirebaseService.auth?.signOut();
  }
}
