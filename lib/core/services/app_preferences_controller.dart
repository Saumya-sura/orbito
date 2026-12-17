import 'package:flutter/material.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/services/os_reminder_service.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/core/theme/color_palette.dart';

/// Focus completion rhyme & audio alert style options
enum FocusRhymeStyle {
  executive('Executive Rhyme + Chime', 'Executive tactical completion rhyme with bell'),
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
  ThemeMode _themeMode = ThemeMode.dark;
  OrbitoVisualTheme _visualTheme = OrbitoVisualTheme.spatial;
  TimeOfDay _morningStartupTime = const TimeOfDay(hour: 7, minute: 30);
  TimeOfDay _eveningShutdownTime = const TimeOfDay(hour: 21, minute: 30);

  // Focus Quotas & Alarm Customization
  int _dailyFocusQuotaMinutes = 120;
  int _weeklyFocusQuotaMinutes = 600;
  FocusRhymeStyle _rhymeStyle = FocusRhymeStyle.executive;
  String _customFocusRhyme = '';
  bool _autoStartBreakOnDismiss = false;
  bool _enableNotifications = true;
  double _weekdayCapacityHours = 5.0;
  double _weekendCapacityHours = 2.5;
  bool _weekendRechargeMode = true;
  String _syncConflictStrategy = 'last_write_wins';
  String _uiDensity = 'cozy'; // 'cozy' | 'compact' (#66)
  bool _vacationModeEnabled = false; // #21 Pause / Vacation shield
  String? _vacationStartDate; // yyyy-MM-dd
  String? _vacationEndDate; // yyyy-MM-dd
  bool _webPushEnabled = false; // #53 Web Push Notifications
  Map<String, dynamic>? _activeFocusHandoff; // #39 Cross-device Focus Handoff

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
  OrbitoVisualTheme get visualTheme => _visualTheme;
  TimeOfDay get morningStartupTime => _morningStartupTime;
  TimeOfDay get eveningShutdownTime => _eveningShutdownTime;
  int get dailyFocusQuotaMinutes => _dailyFocusQuotaMinutes;
  int get weeklyFocusQuotaMinutes => _weeklyFocusQuotaMinutes;
  FocusRhymeStyle get rhymeStyle => _rhymeStyle;
  String get customFocusRhyme => _customFocusRhyme;
  bool get autoStartBreakOnDismiss => _autoStartBreakOnDismiss;
  bool get enableNotifications => _enableNotifications;
  double get weekdayCapacityHours => _weekdayCapacityHours;
  double get weekendCapacityHours => _weekendCapacityHours;
  bool get weekendRechargeMode => _weekendRechargeMode;
  String get syncConflictStrategy => _syncConflictStrategy;
  String get uiDensity => _uiDensity;
  bool get isCompactDensity => _uiDensity == 'compact';
  bool get vacationModeEnabled => _vacationModeEnabled;
  String? get vacationStartDate => _vacationStartDate;
  String? get vacationEndDate => _vacationEndDate;
  bool get webPushEnabled => _webPushEnabled;
  Map<String, dynamic>? get activeFocusHandoff => _activeFocusHandoff;

  /// Returns true if [date] falls within an active Vacation / Pause Streak Shield (#21).
  bool isDateInVacation([DateTime? date]) {
    if (!_vacationModeEnabled ||
        _vacationStartDate == null ||
        _vacationEndDate == null) {
      return false;
    }
    final dt = date ?? DateTime.now();
    final key =
        '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    return key.compareTo(_vacationStartDate!) >= 0 &&
        key.compareTo(_vacationEndDate!) <= 0;
  }

  /// Effective sustainable daily capacity hours accounting for Mon-Fri Focus vs Sat-Sun Recharge profile.
  double effectiveDailyCapacityHours([DateTime? now]) {
    if (!_weekendRechargeMode) return _weekdayCapacityHours;
    final dt = now ?? DateTime.now();
    final isWeekend = dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday;
    return isWeekend ? _weekendCapacityHours : _weekdayCapacityHours;
  }

  LocalStorageService? get _storage =>
      sl.isRegistered<LocalStorageService>() ? sl<LocalStorageService>() : null;

  void loadFromStorage() {
    final s = _storage;
    if (s == null) return;

    final rawName = s.getPreference('display_name', defaultValue: 'Explorer')?.toString();
    _displayName = (rawName == null || rawName.trim().isEmpty) ? 'Explorer' : rawName.trim();
    _hasCompletedOnboarding = s.getPreference('onboarding_completed', defaultValue: false) == true;

    final rawTheme = s.getPreference('theme_mode', defaultValue: 'dark')?.toString();
    _themeMode = _parseThemeMode(rawTheme);

    final rawVisual = s.getPreference('visual_theme', defaultValue: 'spatial')?.toString();
    _visualTheme = OrbitoVisualTheme.fromString(rawVisual);
    CalmColors.setActiveTheme(_visualTheme);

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
    _weekdayCapacityHours =
        ((s.getPreference('weekday_capacity_hours', defaultValue: 5.0) as num?)?.toDouble() ?? 5.0)
            .clamp(1.0, 12.0);
    _weekendCapacityHours =
        ((s.getPreference('weekend_capacity_hours', defaultValue: 2.5) as num?)?.toDouble() ?? 2.5)
            .clamp(0.5, 10.0);
    _weekendRechargeMode =
        s.getPreference('weekend_recharge_mode', defaultValue: true) != false;
    _syncConflictStrategy =
        s.getPreference('sync_conflict_strategy', defaultValue: 'last_write_wins')?.toString() ??
            'last_write_wins';
    _uiDensity =
        s.getPreference('ui_density', defaultValue: 'cozy')?.toString() == 'compact'
            ? 'compact'
            : 'cozy';
    _vacationModeEnabled =
        s.getPreference('vacation_mode_enabled', defaultValue: false) == true;
    _vacationStartDate = s.getPreference('vacation_start_date')?.toString();
    _vacationEndDate = s.getPreference('vacation_end_date')?.toString();
    _webPushEnabled =
        s.getPreference('web_push_enabled', defaultValue: false) == true;
    final rawHandoff = s.getPreference('active_focus_handoff');
    _activeFocusHandoff =
        rawHandoff is Map ? Map<String, dynamic>.from(rawHandoff) : null;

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
    _themeMode = ThemeMode.dark;
    _visualTheme = OrbitoVisualTheme.spatial;
    CalmColors.setActiveTheme(_visualTheme);
    _morningStartupTime = const TimeOfDay(hour: 7, minute: 30);
    _eveningShutdownTime = const TimeOfDay(hour: 21, minute: 30);
    _dailyFocusQuotaMinutes = 120;
    _weeklyFocusQuotaMinutes = 600;
    _rhymeStyle = FocusRhymeStyle.executive;
    _customFocusRhyme = '';
    _autoStartBreakOnDismiss = false;
    _enableNotifications = true;
    _weekdayCapacityHours = 5.0;
    _weekendCapacityHours = 2.5;
    _weekendRechargeMode = true;
    _syncConflictStrategy = 'last_write_wins';
    _uiDensity = 'cozy';
    _vacationModeEnabled = false;
    _vacationStartDate = null;
    _vacationEndDate = null;
    _webPushEnabled = false;
    _activeFocusHandoff = null;

    await Future.wait([
      _storage?.removePreference('display_name') ?? Future.value(),
      _storage?.removePreference('onboarding_completed') ?? Future.value(),
      _storage?.removePreference('theme_mode') ?? Future.value(),
      _storage?.removePreference('visual_theme') ?? Future.value(),
      _storage?.removePreference('morning_startup_time') ?? Future.value(),
      _storage?.removePreference('evening_shutdown_time') ?? Future.value(),
      _storage?.removePreference('daily_focus_quota_mins') ?? Future.value(),
      _storage?.removePreference('weekly_focus_quota_mins') ?? Future.value(),
      _storage?.removePreference('focus_rhyme_style') ?? Future.value(),
      _storage?.removePreference('custom_focus_rhyme') ?? Future.value(),
      _storage?.removePreference('auto_start_break_after_alarm') ?? Future.value(),
      _storage?.removePreference('enable_notifications') ?? Future.value(),
      _storage?.removePreference('weekday_capacity_hours') ?? Future.value(),
      _storage?.removePreference('weekend_capacity_hours') ?? Future.value(),
      _storage?.removePreference('weekend_recharge_mode') ?? Future.value(),
      _storage?.removePreference('sync_conflict_strategy') ?? Future.value(),
      _storage?.removePreference('ui_density') ?? Future.value(),
      _storage?.removePreference('vacation_mode_enabled') ?? Future.value(),
      _storage?.removePreference('vacation_start_date') ?? Future.value(),
      _storage?.removePreference('vacation_end_date') ?? Future.value(),
      _storage?.removePreference('web_push_enabled') ?? Future.value(),
      _storage?.removePreference('active_focus_handoff') ?? Future.value(),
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
    notifyListeners();
    await _storage?.setPreference('theme_mode', _themeKey(mode));
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setVisualTheme(
    OrbitoVisualTheme theme, {
    bool notifyCloud = true,
    bool applyRecommendedBrightness = false,
  }) async {
    _visualTheme = theme;
    CalmColors.setActiveTheme(theme);
    if (applyRecommendedBrightness) {
      _themeMode = theme.darkDefault ? ThemeMode.dark : ThemeMode.light;
    }
    notifyListeners();
    await _storage?.setPreference('visual_theme', theme.name);
    if (applyRecommendedBrightness) {
      await _storage?.setPreference('theme_mode', _themeKey(_themeMode));
    }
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

  Future<void> setUiDensity(String density, {bool notifyCloud = true}) async {
    _uiDensity = density == 'compact' ? 'compact' : 'cozy';
    await _storage?.setPreference('ui_density', _uiDensity);
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setVacationMode({
    required bool enabled,
    String? startDate,
    String? endDate,
    bool notifyCloud = true,
  }) async {
    _vacationModeEnabled = enabled;
    if (startDate != null) _vacationStartDate = startDate;
    if (endDate != null) _vacationEndDate = endDate;
    await _storage?.setPreference('vacation_mode_enabled', _vacationModeEnabled);
    if (_vacationStartDate != null) {
      await _storage?.setPreference('vacation_start_date', _vacationStartDate);
    }
    if (_vacationEndDate != null) {
      await _storage?.setPreference('vacation_end_date', _vacationEndDate);
    }
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setWebPushEnabled(bool enabled, {bool notifyCloud = true}) async {
    _webPushEnabled = enabled;
    await _storage?.setPreference('web_push_enabled', _webPushEnabled);
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setActiveFocusHandoff(
    Map<String, dynamic>? handoff, {
    bool notifyCloud = true,
  }) async {
    _activeFocusHandoff = handoff;
    if (handoff == null) {
      await _storage?.removePreference('active_focus_handoff');
    } else {
      await _storage?.setPreference('active_focus_handoff', handoff);
    }
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setDayProfileConfiguration({
    double? weekdayHours,
    double? weekendHours,
    bool? weekendRechargeMode,
    bool notifyCloud = true,
  }) async {
    if (weekdayHours != null) {
      _weekdayCapacityHours = weekdayHours.clamp(1.0, 12.0);
      await _storage?.setPreference('weekday_capacity_hours', _weekdayCapacityHours);
    }
    if (weekendHours != null) {
      _weekendCapacityHours = weekendHours.clamp(0.5, 10.0);
      await _storage?.setPreference('weekend_capacity_hours', _weekendCapacityHours);
    }
    if (weekendRechargeMode != null) {
      _weekendRechargeMode = weekendRechargeMode;
      await _storage?.setPreference('weekend_recharge_mode', _weekendRechargeMode);
    }
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  Future<void> setSyncConflictStrategy(String strategy, {bool notifyCloud = true}) async {
    _syncConflictStrategy = strategy == 'keep_local' ? 'keep_local' : 'last_write_wins';
    await _storage?.setPreference('sync_conflict_strategy', _syncConflictStrategy);
    notifyListeners();
    if (notifyCloud) onCloudPreferencesChanged?.call();
  }

  /// Applies cloud-pulled user preferences without re-triggering an upload loop.
  Future<void> applyRemotePreferences(Map<String, dynamic> row) async {
    if (row['theme_mode'] != null) {
      _themeMode = _parseThemeMode(row['theme_mode'].toString());
      await _storage?.setPreference('theme_mode', _themeKey(_themeMode));
    }
    if (row['visual_theme'] != null) {
      _visualTheme = OrbitoVisualTheme.fromString(row['visual_theme'].toString());
      CalmColors.setActiveTheme(_visualTheme);
      await _storage?.setPreference('visual_theme', _visualTheme.name);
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
    if (row['weekday_capacity_hours'] != null) {
      _weekdayCapacityHours =
          ((row['weekday_capacity_hours'] as num?)?.toDouble() ?? _weekdayCapacityHours)
              .clamp(1.0, 12.0);
      await _storage?.setPreference('weekday_capacity_hours', _weekdayCapacityHours);
    }
    if (row['weekend_capacity_hours'] != null) {
      _weekendCapacityHours =
          ((row['weekend_capacity_hours'] as num?)?.toDouble() ?? _weekendCapacityHours)
              .clamp(0.5, 10.0);
      await _storage?.setPreference('weekend_capacity_hours', _weekendCapacityHours);
    }
    if (row['weekend_recharge_mode'] != null) {
      _weekendRechargeMode = row['weekend_recharge_mode'] == true;
      await _storage?.setPreference('weekend_recharge_mode', _weekendRechargeMode);
    }
    if (row['sync_conflict_strategy'] != null) {
      _syncConflictStrategy = row['sync_conflict_strategy'].toString() == 'keep_local'
          ? 'keep_local'
          : 'last_write_wins';
      await _storage?.setPreference('sync_conflict_strategy', _syncConflictStrategy);
    }
    if (row['ui_density'] != null) {
      _uiDensity = row['ui_density'].toString() == 'compact' ? 'compact' : 'cozy';
      await _storage?.setPreference('ui_density', _uiDensity);
    }
    if (row['vacation_mode_enabled'] != null) {
      _vacationModeEnabled = row['vacation_mode_enabled'] == true;
      await _storage?.setPreference('vacation_mode_enabled', _vacationModeEnabled);
    }
    if (row['vacation_start_date'] != null) {
      _vacationStartDate = row['vacation_start_date'].toString();
      await _storage?.setPreference('vacation_start_date', _vacationStartDate);
    }
    if (row['vacation_end_date'] != null) {
      _vacationEndDate = row['vacation_end_date'].toString();
      await _storage?.setPreference('vacation_end_date', _vacationEndDate);
    }
    if (row['web_push_enabled'] != null) {
      _webPushEnabled = row['web_push_enabled'] == true;
      await _storage?.setPreference('web_push_enabled', _webPushEnabled);
    }
    if (row.containsKey('active_focus_handoff')) {
      final rawH = row['active_focus_handoff'];
      _activeFocusHandoff = rawH is Map ? Map<String, dynamic>.from(rawH) : null;
      if (_activeFocusHandoff == null) {
        await _storage?.removePreference('active_focus_handoff');
      } else {
        await _storage?.setPreference('active_focus_handoff', _activeFocusHandoff);
      }
    }
    notifyListeners();
  }

  Map<String, dynamic> toRemoteUserPreferencesMap(String userId) {
    return {
      'user_id': userId,
      'preferred_startup_time': _formatHHmm(_morningStartupTime),
      'preferred_shutdown_time': _formatHHmm(_eveningShutdownTime),
      'theme_mode': _themeKey(_themeMode),
      'visual_theme': _visualTheme.name,
      'daily_focus_quota_mins': _dailyFocusQuotaMinutes,
      'weekly_focus_quota_mins': _weeklyFocusQuotaMinutes,
      'focus_rhyme_style': _rhymeStyle.name,
      'custom_focus_rhyme': _customFocusRhyme,
      'auto_start_break_after_alarm': _autoStartBreakOnDismiss,
      'enable_notifications': _enableNotifications,
      'onboarding_completed': _hasCompletedOnboarding,
      'weekday_capacity_hours': _weekdayCapacityHours,
      'weekend_capacity_hours': _weekendCapacityHours,
      'weekend_recharge_mode': _weekendRechargeMode,
      'sync_conflict_strategy': _syncConflictStrategy,
      'ui_density': _uiDensity,
      'vacation_mode_enabled': _vacationModeEnabled,
      'vacation_start_date': _vacationStartDate,
      'vacation_end_date': _vacationEndDate,
      'web_push_enabled': _webPushEnabled,
      'active_focus_handoff': _activeFocusHandoff,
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
      case 'system':
        return ThemeMode.system;
      case 'dark':
      default:
        return ThemeMode.dark;
    }
  }
}
