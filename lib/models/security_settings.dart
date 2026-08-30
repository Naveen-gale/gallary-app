enum AuthMode {
  everyPhoto,
  lockedOnly,
  sensitiveActions,
  afterTimeout,
  maxSecurity,
}

enum AutoLockDuration {
  immediately,
  thirtySeconds,
  oneMinute,
  fiveMinutes,
  fifteenMinutes,
  never;

  Duration? get duration {
    switch (this) {
      case AutoLockDuration.immediately:
        return Duration.zero;
      case AutoLockDuration.thirtySeconds:
        return const Duration(seconds: 30);
      case AutoLockDuration.oneMinute:
        return const Duration(minutes: 1);
      case AutoLockDuration.fiveMinutes:
        return const Duration(minutes: 5);
      case AutoLockDuration.fifteenMinutes:
        return const Duration(minutes: 15);
      case AutoLockDuration.never:
        return null;
    }
  }

  String get label {
    switch (this) {
      case AutoLockDuration.immediately:
        return 'Immediately';
      case AutoLockDuration.thirtySeconds:
        return '30 seconds';
      case AutoLockDuration.oneMinute:
        return '1 minute';
      case AutoLockDuration.fiveMinutes:
        return '5 minutes';
      case AutoLockDuration.fifteenMinutes:
        return '15 minutes';
      case AutoLockDuration.never:
        return 'Never';
    }
  }
}

enum SortOrder {
  newestFirst,
  oldestFirst,
  nameAZ,
  nameZA,
  sizeSmallest,
  sizeLargest;

  String get label {
    switch (this) {
      case SortOrder.newestFirst:
        return 'Newest first';
      case SortOrder.oldestFirst:
        return 'Oldest first';
      case SortOrder.nameAZ:
        return 'Name (A-Z)';
      case SortOrder.nameZA:
        return 'Name (Z-A)';
      case SortOrder.sizeSmallest:
        return 'Size (smallest)';
      case SortOrder.sizeLargest:
        return 'Size (largest)';
    }
  }
}

class SecuritySettings {
  final bool pinEnabled;
  final bool passwordEnabled;
  final bool biometricEnabled;
  final AuthMode authMode;
  final AutoLockDuration autoLockDuration;
  final bool requireAuthForShare;
  final bool requireAuthForDelete;
  final bool requireAuthForExport;
  final bool requireAuthForEdit;
  final bool requireAuthForSecuritySettings;
  final bool screenshotProtection;
  final int maxFailedAttempts;
  final int lockoutDurationSeconds;

  const SecuritySettings({
    this.pinEnabled = false,
    this.passwordEnabled = false,
    this.biometricEnabled = false,
    this.authMode = AuthMode.lockedOnly,
    this.autoLockDuration = AutoLockDuration.oneMinute,
    this.requireAuthForShare = false,
    this.requireAuthForDelete = false,
    this.requireAuthForExport = false,
    this.requireAuthForEdit = false,
    this.requireAuthForSecuritySettings = true,
    this.screenshotProtection = true,
    this.maxFailedAttempts = 5,
    this.lockoutDurationSeconds = 30,
  });

  SecuritySettings copyWith({
    bool? pinEnabled,
    bool? passwordEnabled,
    bool? biometricEnabled,
    AuthMode? authMode,
    AutoLockDuration? autoLockDuration,
    bool? requireAuthForShare,
    bool? requireAuthForDelete,
    bool? requireAuthForExport,
    bool? requireAuthForEdit,
    bool? requireAuthForSecuritySettings,
    bool? screenshotProtection,
    int? maxFailedAttempts,
    int? lockoutDurationSeconds,
  }) {
    return SecuritySettings(
      pinEnabled: pinEnabled ?? this.pinEnabled,
      passwordEnabled: passwordEnabled ?? this.passwordEnabled,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      authMode: authMode ?? this.authMode,
      autoLockDuration: autoLockDuration ?? this.autoLockDuration,
      requireAuthForShare: requireAuthForShare ?? this.requireAuthForShare,
      requireAuthForDelete: requireAuthForDelete ?? this.requireAuthForDelete,
      requireAuthForExport: requireAuthForExport ?? this.requireAuthForExport,
      requireAuthForEdit: requireAuthForEdit ?? this.requireAuthForEdit,
      requireAuthForSecuritySettings: requireAuthForSecuritySettings ?? this.requireAuthForSecuritySettings,
      screenshotProtection: screenshotProtection ?? this.screenshotProtection,
      maxFailedAttempts: maxFailedAttempts ?? this.maxFailedAttempts,
      lockoutDurationSeconds: lockoutDurationSeconds ?? this.lockoutDurationSeconds,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'pinEnabled': pinEnabled,
      'passwordEnabled': passwordEnabled,
      'biometricEnabled': biometricEnabled,
      'authMode': authMode.name,
      'autoLockDuration': autoLockDuration.name,
      'requireAuthForShare': requireAuthForShare,
      'requireAuthForDelete': requireAuthForDelete,
      'requireAuthForExport': requireAuthForExport,
      'requireAuthForEdit': requireAuthForEdit,
      'requireAuthForSecuritySettings': requireAuthForSecuritySettings,
      'screenshotProtection': screenshotProtection,
      'maxFailedAttempts': maxFailedAttempts,
      'lockoutDurationSeconds': lockoutDurationSeconds,
    };
  }

  factory SecuritySettings.fromMap(Map<String, dynamic> map) {
    return SecuritySettings(
      pinEnabled: map['pinEnabled'] as bool? ?? false,
      passwordEnabled: map['passwordEnabled'] as bool? ?? false,
      biometricEnabled: map['biometricEnabled'] as bool? ?? false,
      authMode: AuthMode.values.firstWhere(
        (e) => e.name == map['authMode'],
        orElse: () => AuthMode.lockedOnly,
      ),
      autoLockDuration: AutoLockDuration.values.firstWhere(
        (e) => e.name == map['autoLockDuration'],
        orElse: () => AutoLockDuration.oneMinute,
      ),
      requireAuthForShare: map['requireAuthForShare'] as bool? ?? false,
      requireAuthForDelete: map['requireAuthForDelete'] as bool? ?? false,
      requireAuthForExport: map['requireAuthForExport'] as bool? ?? false,
      requireAuthForEdit: map['requireAuthForEdit'] as bool? ?? false,
      requireAuthForSecuritySettings: map['requireAuthForSecuritySettings'] as bool? ?? true,
      screenshotProtection: map['screenshotProtection'] as bool? ?? true,
      maxFailedAttempts: map['maxFailedAttempts'] as int? ?? 5,
      lockoutDurationSeconds: map['lockoutDurationSeconds'] as int? ?? 30,
    );
  }
}
