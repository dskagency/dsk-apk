import 'package:flutter/foundation.dart';

import 'package:dsk_bill_app/data/local/local_database.dart';
import 'package:dsk_bill_app/data/remote/firebase_service.dart';
import 'package:dsk_bill_app/data/remote/firestore_bill_source.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final LocalDatabase _local;
  final FirestoreBillSource _remote;

  SettingsRepositoryImpl({
    LocalDatabase? localDatabase,
    FirestoreBillSource? remoteSource,
  })  : _local = localDatabase ?? LocalDatabase.instance,
        _remote = remoteSource ?? FirestoreBillSource();

  @override
  Future<BusinessSettings> loadSettings() => _local.loadSettings();

  @override
  Future<void> saveSettings(
    BusinessSettings settings, {
    String? userId,
  }) async {
    final stamped = settings.copyWith(updatedAt: DateTime.now());
    await _local.saveSettings(stamped);

    final uid = userId ?? FirebaseService.auth?.currentUser?.uid;
    if (uid != null) {
      try {
        await _remote.saveSettings(uid, stamped);
      } catch (e) {
        debugPrint('Settings cloud sync deferred: $e');
      }
    }
  }

  @override
  Future<BusinessSettings> syncSettings(String userId) async {
    final local = await _local.loadSettings();
    try {
      final remote = await _remote.fetchSettings(userId);
      if (remote == null) {
        await _remote.saveSettings(userId, local);
        return local;
      }
      if (remote.updatedAt.isAfter(local.updatedAt)) {
        await _local.saveSettings(remote);
        return remote;
      } else if (local.updatedAt.isAfter(remote.updatedAt)) {
        await _remote.saveSettings(userId, local);
      }
    } catch (e) {
      debugPrint('Settings sync error: $e');
    }
    return local;
  }
}
