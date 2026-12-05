import '../../../core/db/app_database.dart';
import '../domain/app_settings.dart';
import '../domain/settings_repository.dart';

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  final AppDatabase _db;

  static const _kExpirySoonDays = 'expiry_soon_days';
  static const _kNotificationsEnabled = 'notifications_enabled';
  static const _kDoseRemindersEnabled = 'dose_reminders_enabled';
  static const _kExpiryCheckHour = 'expiry_check_hour';
  static const _kOnboarded = 'onboarded';

  @override
  Stream<AppSettings> watch() {
    return _db.select(_db.appSettingsTable).watch().map(_toSettings);
  }

  @override
  Future<AppSettings> load() async {
    final rows = await _db.select(_db.appSettingsTable).get();
    return _toSettings(rows);
  }

  @override
  Future<void> save(AppSettings settings) {
    return _db.transaction(() async {
      await _put(_kExpirySoonDays, settings.expirySoonDays.toString());
      await _put(_kNotificationsEnabled, settings.notificationsEnabled.toString());
      await _put(_kDoseRemindersEnabled, settings.doseRemindersEnabled.toString());
      await _put(_kExpiryCheckHour, settings.expiryCheckHour.toString());
      await _put(_kOnboarded, settings.onboarded.toString());
    });
  }

  @override
  Future<void> setOnboarded(bool value) => _put(_kOnboarded, value.toString());

  Future<void> _put(String key, String value) {
    return _db.into(_db.appSettingsTable).insertOnConflictUpdate(
          AppSettingsTableCompanion.insert(key: key, value: value),
        );
  }

  AppSettings _toSettings(List<SettingRow> rows) {
    final map = {for (final row in rows) row.key: row.value};
    int intValue(String key, int fallback) =>
        int.tryParse(map[key] ?? '')?.clamp(0, 9999) ?? fallback;
    bool boolValue(String key, bool fallback) {
      final raw = map[key];
      if (raw == null) return fallback;
      return raw == 'true';
    }

    return AppSettings(
      expirySoonDays: intValue(_kExpirySoonDays, 30).clamp(0, 365),
      notificationsEnabled: boolValue(_kNotificationsEnabled, true),
      doseRemindersEnabled: boolValue(_kDoseRemindersEnabled, true),
      expiryCheckHour: intValue(_kExpiryCheckHour, 8).clamp(0, 23),
      onboarded: boolValue(_kOnboarded, false),
    );
  }
}
