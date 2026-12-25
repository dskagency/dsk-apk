import 'package:dsk_bill_app/domain/models/business_settings.dart';

abstract class SettingsRepository {
  Future<BusinessSettings> loadSettings();
  Future<void> saveSettings(BusinessSettings settings, {String? userId});
  Future<BusinessSettings> syncSettings(String userId);
}
