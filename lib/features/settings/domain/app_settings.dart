class AppSettings {
  const AppSettings({
    this.expirySoonDays = 30,
    this.notificationsEnabled = true,
    this.doseRemindersEnabled = true,
    this.expiryCheckHour = 8,
    this.onboarded = false,
  });

  /// Number of days before expiry that switches a medicine to orange.
  final int expirySoonDays;
  final bool notificationsEnabled;
  final bool doseRemindersEnabled;

  /// Hour of the daily expiry sweep (0-23).
  final int expiryCheckHour;
  final bool onboarded;

  AppSettings copyWith({
    int? expirySoonDays,
    bool? notificationsEnabled,
    bool? doseRemindersEnabled,
    int? expiryCheckHour,
    bool? onboarded,
  }) {
    return AppSettings(
      expirySoonDays: expirySoonDays ?? this.expirySoonDays,
      notificationsEnabled:
          notificationsEnabled ?? this.notificationsEnabled,
      doseRemindersEnabled: doseRemindersEnabled ?? this.doseRemindersEnabled,
      expiryCheckHour: expiryCheckHour ?? this.expiryCheckHour,
      onboarded: onboarded ?? this.onboarded,
    );
  }
}
