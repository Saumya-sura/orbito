import 'package:intl/intl.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../models/habit.dart';
import '../models/habit_completion.dart';

class HabitPeriodEntry {
  final Habit habit;
  final int completedDays;
  final int scheduledDays;
  final double completionRate;
  final int currentStreak;
  final int longestStreakInPeriod;
  final int overallLongestStreak;

  const HabitPeriodEntry({
    required this.habit,
    required this.completedDays,
    required this.scheduledDays,
    required this.completionRate,
    required this.currentStreak,
    required this.longestStreakInPeriod,
    required this.overallLongestStreak,
  });
}

class HabitPeriodSummary {
  final bool isMonthly;
  final String periodLabel;
  final DateTime startDate;
  final DateTime endDate;
  final int totalCompletions;
  final int totalScheduled;
  final double overallRate;
  final int perfectDaysCount;
  final List<HabitPeriodEntry> leaderboard;

  const HabitPeriodSummary({
    required this.isMonthly,
    required this.periodLabel,
    required this.startDate,
    required this.endDate,
    required this.totalCompletions,
    required this.totalScheduled,
    required this.overallRate,
    required this.perfectDaysCount,
    required this.leaderboard,
  });

  HabitPeriodEntry? get topStreakHabit =>
      leaderboard.isNotEmpty ? leaderboard.first : null;
}

class CalendarDayStatus {
  final DateTime date;
  final int completedCount;
  final int scheduledCount;
  final double ratio;
  final bool isFuture;
  final List<String> completedHabitTitles;
  final List<String> missedHabitTitles;

  const CalendarDayStatus({
    required this.date,
    required this.completedCount,
    required this.scheduledCount,
    required this.ratio,
    required this.isFuture,
    required this.completedHabitTitles,
    required this.missedHabitTitles,
  });
}

class StreakCalculator {
  /// Calculates current active streak for a habit.
  /// If today is scheduled and completed, streak includes today.
  /// If today is scheduled but not yet completed, streak is evaluated starting from yesterday.
  static int calculateCurrentStreak({
    required Habit habit,
    required List<HabitCompletion> completions,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final completionDates = completions
        .where((c) => c.countsTowardStreak)
        .map((c) => c.completionDate)
        .toSet();

    int streak = 0;
    DateTime cursor = DateTime(now.year, now.month, now.day);

    // If today is scheduled and completed, start counting from today
    final isTodayCompleted = completionDates.contains(todayStr);
    final isTodayScheduled = habit.isScheduledOn(cursor);

    final prefs = AppPreferencesController();
    final isTodayShielded =
        isTodayCompleted || prefs.isDateInVacation(cursor);

    if (isTodayScheduled && !isTodayShielded) {
      // Step back 1 day to check previous streak continuity
      cursor = cursor.subtract(const Duration(days: 1));
    }

    // Go backwards in time
    while (true) {
      if (cursor.isBefore(DateTime(habit.startDate.year, habit.startDate.month, habit.startDate.day))) {
        break;
      }

      final isScheduled = habit.isScheduledOn(cursor);
      if (isScheduled) {
        final dateStr = DateFormat('yyyy-MM-dd').format(cursor);
        if (completionDates.contains(dateStr) || prefs.isDateInVacation(cursor)) {
          streak++;
        } else {
          // Missed scheduled day: streak ends
          break;
        }
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }

    return streak;
  }

  /// Calculates the longest unbroken streak in history
  static int calculateLongestStreak({
    required Habit habit,
    required List<HabitCompletion> completions,
  }) {
    if (completions.isEmpty) return 0;

    final completionDates = completions
        .where((c) => c.countsTowardStreak)
        .map((c) => c.completionDate)
        .toSet();

    final now = DateTime.now();
    DateTime cursor = DateTime(habit.startDate.year, habit.startDate.month, habit.startDate.day);
    final today = DateTime(now.year, now.month, now.day);
    final prefs = AppPreferencesController();

    int longestStreak = 0;
    int currentRun = 0;

    while (!cursor.isAfter(today)) {
      if (habit.isScheduledOn(cursor)) {
        final dateStr = DateFormat('yyyy-MM-dd').format(cursor);
        if (completionDates.contains(dateStr) || prefs.isDateInVacation(cursor)) {
          currentRun++;
          if (currentRun > longestStreak) {
            longestStreak = currentRun;
          }
        } else {
          currentRun = 0;
        }
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    return longestStreak;
  }

  /// Calculates percentage completion over the past [days]
  static double calculateCompletionRate({
    required Habit habit,
    required List<HabitCompletion> completions,
    int days = 30,
  }) {
    final now = DateTime.now();
    final completionDates = completions
        .where((c) => c.isCompleted)
        .map((c) => c.completionDate)
        .toSet();

    int scheduledDays = 0;
    int completedDays = 0;

    for (int i = 0; i < days; i++) {
      final date = now.subtract(Duration(days: i));
      if (date.isBefore(habit.startDate)) break;

      if (habit.isScheduledOn(date)) {
        scheduledDays++;
        final dateStr = DateFormat('yyyy-MM-dd').format(date);
        if (completionDates.contains(dateStr)) {
          completedDays++;
        }
      }
    }

    if (scheduledDays == 0) return 0.0;
    return (completedDays / scheduledDays) * 100;
  }

  /// Generates a map of dates to status for GitHub-style heatmap:
  /// 0 = Not scheduled, 1 = Missed, 2 = Completed
  static Map<String, int> getHeatmapData({
    required Habit habit,
    required List<HabitCompletion> completions,
    int days = 90,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final completionDates = completions
        .where((c) => c.isCompleted)
        .map((c) => c.completionDate)
        .toSet();

    final Map<String, int> result = {};

    for (int i = days - 1; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dateStr = DateFormat('yyyy-MM-dd').format(date);

      if (!habit.isScheduledOn(date)) {
        result[dateStr] = 0; // Not scheduled
      } else if (completionDates.contains(dateStr)) {
        result[dateStr] = 2; // Completed
      } else {
        result[dateStr] = 1; // Missed
      }
    }

    return result;
  }

  /// Computes a Weekly or Monthly summary across all habits with a streak leaderboard.
  /// [periodOffset] = 0 is the current week/month, -1 is previous week/month, etc.
  static HabitPeriodSummary computePeriodSummary({
    required List<Habit> habits,
    required List<HabitCompletion> allCompletions,
    required bool isMonthly,
    int periodOffset = 0,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final DateTime start;
    final DateTime end;
    final String label;

    if (isMonthly) {
      final targetMonth = DateTime(today.year, today.month + periodOffset, 1);
      start = targetMonth;
      end = DateTime(targetMonth.year, targetMonth.month + 1, 0);
      label = DateFormat('MMMM yyyy').format(start);
    } else {
      final currentWeekStart = today.subtract(Duration(days: today.weekday - 1));
      start = currentWeekStart.add(Duration(days: periodOffset * 7));
      end = start.add(const Duration(days: 6));
      final sameMonth = start.month == end.month;
      label = sameMonth
          ? '${DateFormat('MMM d').format(start)} – ${DateFormat('d, yyyy').format(end)}'
          : '${DateFormat('MMM d').format(start)} – ${DateFormat('MMM d, yyyy').format(end)}';
    }

    // Cap evaluation at today so future days in the current week/month don't penalize consistency
    final evalEnd = end.isAfter(today) ? today : end;
    final activeHabits = habits.where((h) => h.isActive).toList();

    final completionsByHabit = <String, Set<String>>{};
    for (final c in allCompletions) {
      if (!c.isCompleted) continue;
      completionsByHabit.putIfAbsent(c.habitId, () => <String>{}).add(c.completionDate);
    }

    int totalCompleted = 0;
    int totalScheduled = 0;
    final entries = <HabitPeriodEntry>[];

    for (final habit in activeHabits) {
      final habitStart = DateTime(habit.startDate.year, habit.startDate.month, habit.startDate.day);
      final doneDates = completionsByHabit[habit.id] ?? const <String>{};

      int hCompleted = 0;
      int hScheduled = 0;
      int hRun = 0;
      int hLongestInPeriod = 0;

      if (!evalEnd.isBefore(start)) {
        var cursor = start;
        while (!cursor.isAfter(evalEnd)) {
          if (!cursor.isBefore(habitStart) && habit.isScheduledOn(cursor)) {
            hScheduled++;
            final dStr = DateFormat('yyyy-MM-dd').format(cursor);
            if (doneDates.contains(dStr)) {
              hCompleted++;
              hRun++;
              if (hRun > hLongestInPeriod) hLongestInPeriod = hRun;
            } else {
              hRun = 0;
            }
          }
          cursor = cursor.add(const Duration(days: 1));
        }
      }

      totalCompleted += hCompleted;
      totalScheduled += hScheduled;

      final hComps = allCompletions.where((c) => c.habitId == habit.id).toList();
      final currStreak = calculateCurrentStreak(
        habit: habit,
        completions: hComps,
        referenceDate: today,
      );
      final overallLongest = calculateLongestStreak(
        habit: habit,
        completions: hComps,
      );

      entries.add(
        HabitPeriodEntry(
          habit: habit,
          completedDays: hCompleted,
          scheduledDays: hScheduled,
          completionRate: hScheduled > 0 ? (hCompleted / hScheduled) * 100 : 0.0,
          currentStreak: currStreak,
          longestStreakInPeriod: hLongestInPeriod,
          overallLongestStreak: overallLongest,
        ),
      );
    }

    entries.sort((a, b) {
      final streakCmp = b.longestStreakInPeriod.compareTo(a.longestStreakInPeriod);
      if (streakCmp != 0) return streakCmp;
      final currCmp = b.currentStreak.compareTo(a.currentStreak);
      if (currCmp != 0) return currCmp;
      final rateCmp = b.completionRate.compareTo(a.completionRate);
      if (rateCmp != 0) return rateCmp;
      return b.completedDays.compareTo(a.completedDays);
    });

    int perfectDays = 0;
    if (!evalEnd.isBefore(start) && activeHabits.isNotEmpty) {
      var cursor = start;
      while (!cursor.isAfter(evalEnd)) {
        final dStr = DateFormat('yyyy-MM-dd').format(cursor);
        int dayScheduled = 0;
        int dayDone = 0;
        for (final habit in activeHabits) {
          final habitStart = DateTime(habit.startDate.year, habit.startDate.month, habit.startDate.day);
          if (!cursor.isBefore(habitStart) && habit.isScheduledOn(cursor)) {
            dayScheduled++;
            if ((completionsByHabit[habit.id] ?? const <String>{}).contains(dStr)) {
              dayDone++;
            }
          }
        }
        if (dayScheduled > 0 && dayDone == dayScheduled) {
          perfectDays++;
        }
        cursor = cursor.add(const Duration(days: 1));
      }
    }

    return HabitPeriodSummary(
      isMonthly: isMonthly,
      periodLabel: label,
      startDate: start,
      endDate: end,
      totalCompletions: totalCompleted,
      totalScheduled: totalScheduled,
      overallRate: totalScheduled > 0 ? (totalCompleted / totalScheduled) * 100 : 0.0,
      perfectDaysCount: perfectDays,
      leaderboard: entries,
    );
  }

  /// Generates day-by-day completion intensity for a calendar month (days 1..N).
  static Map<int, CalendarDayStatus> getMonthlyCalendarHeatmap({
    required List<Habit> habits,
    required List<HabitCompletion> allCompletions,
    required int year,
    required int month,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final activeHabits = habits.where((h) => h.isActive).toList();

    final completionsByHabit = <String, Set<String>>{};
    for (final c in allCompletions) {
      if (!c.isCompleted) continue;
      completionsByHabit.putIfAbsent(c.habitId, () => <String>{}).add(c.completionDate);
    }

    final result = <int, CalendarDayStatus>{};
    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(year, month, day);
      final dateStr = DateFormat('yyyy-MM-dd').format(date);
      final isFuture = date.isAfter(today);

      int scheduled = 0;
      int completed = 0;
      final completedTitles = <String>[];
      final missedTitles = <String>[];

      for (final habit in activeHabits) {
        final habitStart = DateTime(habit.startDate.year, habit.startDate.month, habit.startDate.day);
        if (date.isBefore(habitStart) || !habit.isScheduledOn(date)) continue;

        scheduled++;
        final isDone = (completionsByHabit[habit.id] ?? const <String>{}).contains(dateStr);
        if (isDone) {
          completed++;
          completedTitles.add(habit.title);
        } else if (!isFuture) {
          missedTitles.add(habit.title);
        }
      }

      result[day] = CalendarDayStatus(
        date: date,
        completedCount: completed,
        scheduledCount: scheduled,
        ratio: scheduled > 0 ? completed / scheduled : 0.0,
        isFuture: isFuture,
        completedHabitTitles: completedTitles,
        missedHabitTitles: missedTitles,
      );
    }

    return result;
  }

  /// Tallies Streak Freeze / Skip pattern reasons sorted by frequency descending.
  static List<({String reason, int count})> summarizeFreezePatterns(
    List<HabitCompletion> completions,
  ) {
    final counts = <String, int>{};
    final bracketPattern = RegExp(r'^\[Freeze Reason:\s*([^\]]+)\]', caseSensitive: false);
    for (final c in completions) {
      if (!c.isFrozen) continue;
      final raw = (c.notes ?? '').trim();
      final match = bracketPattern.firstMatch(raw);
      final normalized = match != null ? match.group(1)!.trim() : raw;
      final label = normalized.isEmpty || normalized == 'Streak Shield active'
          ? 'General Shield'
          : normalized;
      counts[label] = (counts[label] ?? 0) + 1;
    }
    final list = counts.entries.map((e) => (reason: e.key, count: e.value)).toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    return list;
  }
}
