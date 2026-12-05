import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Schedules native OS reminders for Focus end times and Morning/Evening rituals.
/// No-op on Flutter Web or test hosts lacking Android AlarmManager channels.
class OsReminderService {
  static const MethodChannel _channel = MethodChannel('com.example.orbito/focus_alarm');
  static const int focusEndReminderId = 9101;
  static const int morningRitualReminderId = 9102;
  static const int eveningRitualReminderId = 9103;

  static Future<void> scheduleFocusEndReminder({
    required DateTime targetEnd,
    required String taskTitle,
  }) async {
    if (kIsWeb) return;
    if (targetEnd.isBefore(DateTime.now().add(const Duration(seconds: 3)))) return;
    try {
      await _channel.invokeMethod('scheduleReminder', {
        'id': focusEndReminderId,
        'triggerAtEpochMs': targetEnd.millisecondsSinceEpoch,
        'title': 'Orbito Focus Complete',
        'body': 'Session finished for "$taskTitle". Tap to turn off alarm & claim your XP.',
        'routeUri': 'orbito://focus',
        'repeatingDaily': false,
      });
    } catch (_) {}
  }

  static Future<void> cancelFocusEndReminder() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('cancelReminder', {'id': focusEndReminderId});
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
