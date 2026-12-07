import 'package:flutter/material.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/services/os_reminder_service.dart';
import 'package:orbito/core/storage/local_storage_service.dart';

/// Focus completion rhyme & audio alert style options
enum FocusRhymeStyle {
  executive('Executive Rhyme + Chime', 'J.A.R.V.I.S. tactical completion rhyme with bell'),
  poetic('Poetic Mantra + Chime', 'Soothing lyrical mindfulness verse with bell'),
  zenChimeOnly('Zen Chime Only', 'Pure looping harmonic bells without spoken voice'),
  custom('Custom Mantra Rhyme', 'Your personal completion verse spoken on loop');

  final String label;
  final String subtitle;
  const FocusRhymeStyle(this.label, this.subtitle);

  static FocusRhymeStyle fromString(String? raw) {
    return FocusRhymeStyle.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => FocusRhymeStyle.executive,
    );
  }
}

/// Manages global reactive user preferences (Profile, Theme, Ritual Schedule, Quotas & Rhyme Styles)
class AppPreferencesController extends ChangeNotifier {
  static final AppPreferencesController _instance = AppPreferencesController._internal();
  factory AppPreferencesController() => _instance;
  AppPreferencesController._internal();

  String _displayName = 'Explorer';
  bool _hasCompletedOnboarding = false;
  ThemeMode _themeMode = ThemeMode.system;
  TimeOfDay _morningStartupTime = const TimeOfDay(hour: 7, minute: 30);
  TimeOfDay _eveningShutdownTime = const TimeOfDay(hour: 21, minute: 30);

  // Focus Quotas & Alarm Customization
  int _dailyFocusQuotaMinutes = 120;
  int _weeklyFocusQuotaMinutes = 600;
  FocusRhymeStyle _rhymeStyle = FocusRhymeStyle.executive;
  String _customFocusRhyme = '';
  bool _autoStartBreakOnDismiss = false;
  bool _enableNotifications = true;
  double _jarvisVoicePitch = 1.0;
  double _jarvisVoiceSpeed = 0.5;

  /// Optional cloud push hook wired by service locator / SyncManager
  VoidCallback? onCloudPreferencesChanged;

  String get displayName => _displayName;
  String get displayInitial {
    final trimmed = _displayName.trim();
    if (trimmed.isEmpty) return 'O';
    return trimmed[0].toUpperCase();
  }

  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  ThemeMode get themeMode => _themeMode;
  TimeOfDay get morningStartupTime => _morningStartupTime;
  TimeOfDay get eveningShutdownTime => _eveningShutdownTime;
  int get dailyFocusQuotaMinutes => _dailyFocusQuotaMinutes;
  int get weeklyFocusQuotaMinutes => _weeklyFocusQuotaMinutes;
  FocusRhymeStyle get rhymeStyle => _rhymeStyle;
  String get customFocusRhyme => _customFocusRhyme;
  bool get autoStartBreakOnDismiss => _autoStartBreakOnDismiss;
  bool get enableNotifications => _enableNotifications;
  double get jarvisVoicePitch => _jarvisVoicePitch;
  double get jarvisVoiceSpeed => _jarvisVoiceSpeed;

  LocalStorageService? get _storage =>
      sl.isRegistered<LocalStorageService>() ? sl<LocalStorageService>() : null;

  void loadFromStorage() {
    final s = _storage;
    if (s == null) return;

    final rawName = s.getPreference('display_name', defaultValue: 'Explorer')?.toString();
    _displayName = (rawName == null || rawName.trim().isEmpty) ? 'Explorer' : rawName.trim();
    _hasCompletedOnboarding = s.getPreference('onboarding_completed', defaultValue: false) == true;

    final rawTheme = s.getPreference('theme_mode', defaultValue: 'system')?.toString();
    _themeMode = _parseThemeMode(rawTheme);

    final rawMorning = s.getPreference('morning_startup_time', defaultValue: '07:30')?.toString();
    _morningStartupTime = _parseTimeOfDay(rawMorning, const TimeOfDay(hour: 7, minute: 30));

    final rawEvening = s.getPreference('evening_shutdown_time', defaultValue: '21:30')?.toString();
    _eveningShutdownTime = _parseTimeOfDay(rawEvening, const TimeOfDay(hour: 21, minute: 30));

    _dailyFocusQuotaMinutes =
        (s.getPreference('daily_focus_quota_mins', defaultValue: 120) as num?)?.toInt() ?? 120;
    _weeklyFocusQuotaMinutes =
        (s.getPreference('weekly_focus_quota_mins', defaultValue: 600) as num?)?.toInt() ?? 600;

    final rawStyle = s.getPreference('focus_rhyme_style', defaultValue: 'executive')?.toString();
    _rhymeStyle = FocusRhymeStyle.fromString(rawStyle);
    _customFocusRhyme = s.getPreference('custom_focus_rhyme', defaultValue: '')?.toString() ?? '';
    _autoStartBreakOnDismiss =
        s.getPreference('auto_start_break_after_alarm', defaultValue: false) == true;
    _enableNotifications =
        s.getPreference('enable_notifications', defaultValue: true) != false;
    _jarvisVoicePitch =
        ((s.getPreference('jarvis_voice_pitch', defaultValue: 1.0) as num?)?.toDouble() ?? 1.0)
            .clamp(0.6, 1.4);
    _jarvisVoiceSpeed =
        ((s.getPreference('jarvis_voice_speed', defaultValue: 0.5) as num?)?.toDouble() ?? 0.5)
            .clamp(0.3, 0.85);

    OsReminderService.syncDailyRitualReminders(
      morning: _morningStartupTime,
      evening: _eveningShutdownTime,
      enabled: _enableNotifications,
    );

    notifyListeners();
  }

  Future<void> setDisplayName(String name, {bool notifyCloud = true}) async {
    final clean = name.trim();
    _displayName = clean.isEmpty ? 'Explorer' : clean;
    await _storage?.setPreference('display_name', _displayName);
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setOnboardingCompleted(bool completed, {bool notifyCloud = true}) async {
    _hasCompletedOnboarding = completed;
    await _storage?.setPreference('onboarding_completed', completed);
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> resetProfileForSignOut() async {
    _displayName = 'Explorer';
    _hasCompletedOnboarding = false;
    _themeMode = ThemeMode.system;
    _morningStartupTime = const TimeOfDay(hour: 7, minute: 30);
    _eveningShutdownTime = const TimeOfDay(hour: 21, minute: 30);
    _dailyFocusQuotaMinutes = 120;
    _weeklyFocusQuotaMinutes = 600;
    _rhymeStyle = FocusRhymeStyle.executive;
    _customFocusRhyme = '';
    _autoStartBreakOnDismiss = false;
    _enableNotifications = true;
    _jarvisVoicePitch = 1.0;
    _jarvisVoiceSpeed = 0.5;

    await Future.wait([
      _storage?.removePreference('display_name') ?? Future.value(),
      _storage?.removePreference('onboarding_completed') ?? Future.value(),
      _storage?.removePreference('theme_mode') ?? Future.value(),
      _storage?.removePreference('morning_startup_time') ?? Future.value(),
      _storage?.removePreference('evening_shutdown_time') ?? Future.value(),
      _storage?.removePreference('daily_focus_quota_mins') ?? Future.value(),
      _storage?.removePreference('weekly_focus_quota_mins') ?? Future.value(),
      _storage?.removePreference('focus_rhyme_style') ?? Future.value(),
      _storage?.removePreference('custom_focus_rhyme') ?? Future.value(),
      _storage?.removePreference('auto_start_break_after_alarm') ?? Future.value(),
      _storage?.removePreference('enable_notifications') ?? Future.value(),
      _storage?.removePreference('jarvis_voice_pitch') ?? Future.value(),
      _storage?.removePreference('jarvis_voice_speed') ?? Future.value(),
    ]);

    OsReminderService.syncDailyRitualReminders(
      morning: _morningStartupTime,
      evening: _eveningShutdownTime,
      enabled: _enableNotifications,
    );
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode, {bool notifyCloud = true}) async {
    _themeMode = mode;
    await _storage?.setPreference('theme_mode', _themeKey(mode));
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setMorningStartupTime(TimeOfDay time, {bool notifyCloud = true}) async {
    _morningStartupTime = time;
    await _storage?.setPreference('morning_startup_time', _formatHHmm(time));
    OsReminderService.syncDailyRitualReminders(
      morning: _morningStartupTime,
      evening: _eveningShutdownTime,
      enabled: _enableNotifications,
    );
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setEveningShutdownTime(TimeOfDay time, {bool notifyCloud = true}) async {
    _eveningShutdownTime = time;
    await _storage?.setPreference('evening_shutdown_time', _formatHHmm(time));
    OsReminderService.syncDailyRitualReminders(
      morning: _morningStartupTime,
      evening: _eveningShutdownTime,
      enabled: _enableNotifications,
    );
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setFocusQuotas({
    required int dailyMinutes,
    required int weeklyMinutes,
    bool notifyCloud = true,
  }) async {
    _dailyFocusQuotaMinutes = dailyMinutes.clamp(15, 720);
    _weeklyFocusQuotaMinutes = weeklyMinutes.clamp(60, 4200);
    await _storage?.setPreference('daily_focus_quota_mins', _dailyFocusQuotaMinutes);
    await _storage?.setPreference('weekly_focus_quota_mins', _weeklyFocusQuotaMinutes);
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setRhymeConfiguration({
    required FocusRhymeStyle style,
    String? customRhyme,
    bool? autoStartBreak,
    bool notifyCloud = true,
  }) async {
    _rhymeStyle = style;
    await _storage?.setPreference('focus_rhyme_style', style.name);

    if (customRhyme != null) {
      _customFocusRhyme = customRhyme.trim();
      await _storage?.setPreference('custom_focus_rhyme', _customFocusRhyme);
    }
    if (autoStartBreak != null) {
      _autoStartBreakOnDismiss = autoStartBreak;
      await _storage?.setPreference('auto_start_break_after_alarm', autoStartBreak);
    }
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setNotificationsEnabled(bool enabled, {bool notifyCloud = true}) async {
    _enableNotifications = enabled;
    await _storage?.setPreference('enable_notifications', enabled);
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  /// Persists J.A.R.V.I.S. vocal pitch & pacing modulation preferences
  Future<void> setJarvisVoiceModulation({
    double? pitch,
    double? speed,
  }) async {
    if (pitch != null) {
      _jarvisVoicePitch = pitch.clamp(0.6, 1.4);
      await _storage?.setPreference('jarvis_voice_pitch', _jarvisVoicePitch);
    }
    if (speed != null) {
      _jarvisVoiceSpeed = speed.clamp(0.3, 0.85);
      await _storage?.setPreference('jarvis_voice_speed', _jarvisVoiceSpeed);
    }
    notifyListeners();
  }

  /// Applies cloud-pulled user preferences without re-triggering an upload loop
  Future<void> applyRemotePreferences(Map<String, dynamic> row) async {
    if (row['theme_mode'] != null) {
      _themeMode = _parseThemeMode(row['theme_mode'].toString());
      await _storage?.setPreference('theme_mode', _themeKey(_themeMode));
    }
    if (row['preferred_startup_time'] != null) {
      _morningStartupTime = _parseTimeOfDay(
        row['preferred_startup_time'].toString(),
        _morningStartupTime,
      );
      await _storage?.setPreference('morning_startup_time', _formatHHmm(_morningStartupTime));
    }
    if (row['preferred_shutdown_time'] != null) {
      _eveningShutdownTime = _parseTimeOfDay(
        row['preferred_shutdown_time'].toString(),
        _eveningShutdownTime,
      );
      await _storage?.setPreference('evening_shutdown_time', _formatHHmm(_eveningShutdownTime));
    }
    if (row['daily_focus_quota_mins'] != null) {
      _dailyFocusQuotaMinutes =
          (row['daily_focus_quota_mins'] as num?)?.toInt().clamp(15, 720) ?? _dailyFocusQuotaMinutes;
      await _storage?.setPreference('daily_focus_quota_mins', _dailyFocusQuotaMinutes);
    }
    if (row['weekly_focus_quota_mins'] != null) {
      _weeklyFocusQuotaMinutes =
          (row['weekly_focus_quota_mins'] as num?)?.toInt().clamp(60, 4200) ?? _weeklyFocusQuotaMinutes;
      await _storage?.setPreference('weekly_focus_quota_mins', _weeklyFocusQuotaMinutes);
    }
    if (row['focus_rhyme_style'] != null) {
      _rhymeStyle = FocusRhymeStyle.fromString(row['focus_rhyme_style'].toString());
      await _storage?.setPreference('focus_rhyme_style', _rhymeStyle.name);
    }
    if (row['custom_focus_rhyme'] != null) {
      _customFocusRhyme = row['custom_focus_rhyme'].toString();
      await _storage?.setPreference('custom_focus_rhyme', _customFocusRhyme);
    }
    if (row['auto_start_break_after_alarm'] != null) {
      _autoStartBreakOnDismiss = row['auto_start_break_after_alarm'] == true;
      await _storage?.setPreference('auto_start_break_after_alarm', _autoStartBreakOnDismiss);
    }
    if (row['enable_notifications'] != null) {
      _enableNotifications = row['enable_notifications'] == true;
      await _storage?.setPreference('enable_notifications', _enableNotifications);
    }
    if (row['onboarding_completed'] != null) {
      _hasCompletedOnboarding = row['onboarding_completed'] == true;
      await _storage?.setPreference('onboarding_completed', _hasCompletedOnboarding);
    }
    notifyListeners();
  }

  Map<String, dynamic> toRemoteUserPreferencesMap(String userId) {
    return {
      'user_id': userId,
      'preferred_startup_time': _formatHHmm(_morningStartupTime),
      'preferred_shutdown_time': _formatHHmm(_eveningShutdownTime),
      'theme_mode': _themeKey(_themeMode),
      'daily_focus_quota_mins': _dailyFocusQuotaMinutes,
      'weekly_focus_quota_mins': _weeklyFocusQuotaMinutes,
      'focus_rhyme_style': _rhymeStyle.name,
      'custom_focus_rhyme': _customFocusRhyme,
      'auto_start_break_after_alarm': _autoStartBreakOnDismiss,
      'enable_notifications': _enableNotifications,
      'onboarding_completed': _hasCompletedOnboarding,
    };
  }

  String formatTimeDisplay(TimeOfDay time) {
    final hour12 = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final mins = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour12:$mins $period';
  }

  static String _themeKey(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };

  static String _formatHHmm(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  static TimeOfDay _parseTimeOfDay(String? raw, TimeOfDay fallback) {
    if (raw == null || !raw.contains(':')) return fallback;
    final parts = raw.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return fallback;
    return TimeOfDay(hour: h, minute: m);
  }

  static ThemeMode _parseThemeMode(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
