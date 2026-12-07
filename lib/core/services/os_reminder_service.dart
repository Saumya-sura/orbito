import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Snapshot of Android OS permissions that guarantee reliable background alarms.
class AndroidBackgroundHealth {
  final bool exactAlarmAllowed;
  final bool batteryUnrestricted;
  final bool notificationsAllowed;

  const AndroidBackgroundHealth({
    this.exactAlarmAllowed = true,
    this.batteryUnrestricted = true,
    this.notificationsAllowed = true,
  });

  bool get allHealthy =>
      exactAlarmAllowed && batteryUnrestricted && notificationsAllowed;
}

/// Schedules native OS reminders for Focus end times and Morning/Evening rituals.
/// No-op on Flutter Web or test hosts lacking Android AlarmManager channels.
class OsReminderService {
  static const MethodChannel _channel = MethodChannel('com.example.orbito/focus_alarm');
  static const int focusEndReminderId = 9101;
  static const int morningRitualReminderId = 9102;
  static const int eveningRitualReminderId = 9103;
  static const int midnightWidgetResetId = 9104;

  static Future<AndroidBackgroundHealth> getBackgroundHealthStatus() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const AndroidBackgroundHealth();
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getBackgroundHealthStatus',
      );
      if (raw == null) return const AndroidBackgroundHealth();
      return AndroidBackgroundHealth(
        exactAlarmAllowed: raw['exactAlarmAllowed'] == true,
        batteryUnrestricted: raw['batteryUnrestricted'] == true,
        notificationsAllowed: raw['notificationsAllowed'] == true,
      );
    } catch (_) {
      return const AndroidBackgroundHealth();
    }
  }

  static Future<void> requestExactAlarmPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('requestExactAlarmPermission');
    } catch (_) {}
  }

  static Future<void> requestIgnoreBatteryOptimizations() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('requestIgnoreBatteryOptimizations');
    } catch (_) {}
  }

  static Future<void> openAppNotificationSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('openAppNotificationSettings');
    } catch (_) {}
  }

  static Future<void> scheduleFocusEndReminder({
    required DateTime targetEnd,
    required String taskTitle,
    bool isBreak = false,
  }) async {
    if (kIsWeb) return;
    if (targetEnd.isBefore(DateTime.now().add(const Duration(seconds: 3)))) return;
    try {
      await _channel.invokeMethod('scheduleReminder', {
        'id': focusEndReminderId,
        'triggerAtEpochMs': targetEnd.millisecondsSinceEpoch,
        'title': isBreak ? 'Orbito Rest Break Complete' : 'Orbito Focus Complete',
        'body': isBreak
            ? 'Break finished. Tap Stop Alarm and begin your next Focus round!'
            : 'Session finished for "$taskTitle". Tap Stop Alarm to silence and claim XP.',
        'routeUri': 'orbito://focus',
        'repeatingDaily': false,
        'actionType': 'focus_alarm',
      });
    } catch (_) {}
  }

  static Future<void> cancelFocusEndReminder() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('cancelReminder', {'id': focusEndReminderId});
    } catch (_) {}
  }

  static Future<void> updateRunningFocusNotification({
    required String title,
    required bool isRunning,
    required bool isCountdown,
    required int targetEpochMs,
    required int remainingSecs,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('updateRunningFocusNotification', {
        'title': title,
        'isRunning': isRunning,
        'isCountdown': isCountdown,
        'targetEpochMs': targetEpochMs,
        'remainingSecs': remainingSecs,
      });
    } catch (_) {}
  }

  static Future<void> cancelRunningFocusNotification() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('cancelRunningFocusNotification');
    } catch (_) {}
  }

  static Future<void> syncDailyRitualReminders({
    required TimeOfDay morning,
    required TimeOfDay evening,
    required bool enabled,
  }) async {
    if (kIsWeb) return;
    try {
      if (!enabled) {
        await _channel.invokeMethod('cancelReminder', {'id': morningRitualReminderId});
        await _channel.invokeMethod('cancelReminder', {'id': eveningRitualReminderId});
        return;
      }

      final nextMorning = _nextOccurrence(morning);
      final nextEvening = _nextOccurrence(evening);

      await _channel.invokeMethod('scheduleReminder', {
        'id': morningRitualReminderId,
        'triggerAtEpochMs': nextMorning.millisecondsSinceEpoch,
        'title': 'Morning Startup Ritual',
        'body': 'Lock in today\'s Top 3 priorities with Orbito.',
        'routeUri': 'orbito://action/open',
        'repeatingDaily': true,
      });

      await _channel.invokeMethod('scheduleReminder', {
        'id': eveningRitualReminderId,
        'triggerAtEpochMs': nextEvening.millisecondsSinceEpoch,
        'title': 'Evening Shutdown & Focus Review',
        'body': 'Wrap up today, review your focus ledger, and stage tomorrow.',
        'routeUri': 'orbito://action/open',
        'repeatingDaily': true,
      });

      await scheduleMidnightWidgetReset();
    } catch (_) {}
  }

  /// Schedules a silent daily midnight refresh so Android widgets clear yesterday's checkmarks.
  static Future<void> scheduleMidnightWidgetReset() async {
    if (kIsWeb) return;
    try {
      final now = DateTime.now();
      final nextMidnight = DateTime(now.year, now.month, now.day + 1, 0, 1);
      await _channel.invokeMethod('scheduleReminder', {
        'id': midnightWidgetResetId,
        'triggerAtEpochMs': nextMidnight.millisecondsSinceEpoch,
        'title': 'Orbito Daily Reset',
        'body': '',
        'routeUri': 'orbito://bg/refresh',
        'repeatingDaily': true,
        'actionType': 'midnight_widget_reset',
      });
    } catch (_) {}
  }

  static DateTime _nextOccurrence(TimeOfDay time) {
    final now = DateTime.now();
    var candidate = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }
}
