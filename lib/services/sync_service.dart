import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Watches network connectivity and triggers automatic cloud synchronization
/// when internet returns on either phone.
class SyncService {
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isOnline = true;

  bool get isOnline => _isOnline;

  void startListening({required VoidCallback onBackOnline}) {
    _subscription?.cancel();
    _checkInitial();
    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      final onlineNow = results.any((r) => r != ConnectivityResult.none);
      final cameBackOnline = !_isOnline && onlineNow;
      _isOnline = onlineNow;
      if (cameBackOnline) {
        onBackOnline();
      }
    });
  }

  Future<void> _checkInitial() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _isOnline = results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      _isOnline = true;
    }
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
  }
}
