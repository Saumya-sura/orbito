import 'package:intl/intl.dart';
import '../../../habits/domain/models/habit.dart';
import '../../../habits/domain/models/habit_completion.dart';
import '../../../planner/domain/models/task_item.dart';
import '../../../planner/domain/models/routine_models.dart';
import '../../../focus/domain/models/focus_session.dart';
import '../../../focus/domain/services/focus_gamification_engine.dart';
import '../models/deterministic_metrics.dart';

class DeterministicAnalyticsEngine {
  /// Computes verified metrics across 14 to 30 days of real application data
  static DeterministicMetrics analyze({
    required List<Habit> habits,
    required List<HabitCompletion> completions,
    required List<TaskItem> tasks,
    required List<MorningStartup> morningRoutines,
    required List<EveningShutdown> eveningRoutines,
    List<FocusSession> focusSessions = const [],
    int lookbackDays = 14,
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayStr = DateFormat('yyyy-MM-dd').format(today);

    // --- 1. Habit Weekday Analysis ---
    final Map<int, int> weekdayScheduledCounts = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0};
    final Map<int, int> weekdayCompletedCounts = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0};
    final Map<String, int> habitSuccessCount = {};
    final Map<String, int> habitScheduledCount = {};

    final completionMap = <String, Set<String>>{}; // habitId -> Set of dateStr
    for (final c in completions) {
      if (c.isCompleted) {
        completionMap.putIfAbsent(c.habitId, () => <String>{}).add(c.completionDate);
      }
    }

    int totalScheduled = 0;
    int totalCompleted = 0;

    for (int i = 0; i < lookbackDays; i++) {
      final date = today.subtract(Duration(days: i));
      final dateStr = DateFormat('yyyy-MM-dd').format(date);
      final weekday = date.weekday;

      for (final h in habits) {
        if (h.isScheduledOn(date)) {
          weekdayScheduledCounts[weekday] = (weekdayScheduledCounts[weekday] ?? 0) + 1;
          habitScheduledCount[h.title] = (habitScheduledCount[h.title] ?? 0) + 1;
          totalScheduled++;

          final isDone = completionMap[h.id]?.contains(dateStr) ?? false;
          if (isDone) {
            weekdayCompletedCounts[weekday] = (weekdayCompletedCounts[weekday] ?? 0) + 1;
            habitSuccessCount[h.title] = (habitSuccessCount[h.title] ?? 0) + 1;
            totalCompleted++;
          }
        }
      }
    }

    final Map<int, double> weekdayRates = {};
    for (int d = 1; d <= 7; d++) {
      final sched = weekdayScheduledCounts[d] ?? 0;
      final comp = weekdayCompletedCounts[d] ?? 0;
      weekdayRates[d] = sched > 0 ? (comp / sched) * 100 : 0.0;
    }

    String? mostConsistent;
    double highestRate = -1;
    String? mostMissed;
    double lowestRate = 101;

    for (final h in habits) {
      final sched = habitScheduledCount[h.title] ?? 0;
      final comp = habitSuccessCount[h.title] ?? 0;
      if (sched > 0) {
        final rate = (comp / sched) * 100;
        if (rate > highestRate) {
          highestRate = rate;
          mostConsistent = h.title;
        }
        if (rate < lowestRate) {
          lowestRate = rate;
          mostMissed = h.title;
        }
      }
    }

    final avgHabitCompletion = totalScheduled > 0 ? (totalCompleted / totalScheduled) * 100 : 0.0;

    // --- 2. Task Analysis ---
    final frequentlyPostponed = tasks.where((t) => t.postponedCount >= 2).toList();
    final overdueCount = tasks.where((t) => !t.isCompleted && t.plannedDate.compareTo(todayStr) < 0).length;
    final completedTasks = tasks.where((t) => t.isCompleted).length;
    final totalTasks = tasks.length;
    final taskRate = totalTasks > 0 ? (completedTasks / totalTasks) * 100 : 0.0;

    // Category breakdown
    final Map<String, int> catTotal = {};
    final Map<String, int> catDone = {};
    for (final t in tasks) {
      catTotal[t.category] = (catTotal[t.category] ?? 0) + 1;
      if (t.isCompleted) {
        catDone[t.category] = (catDone[t.category] ?? 0) + 1;
      }
    }
    final Map<String, double> catRates = {};
    catTotal.forEach((cat, tot) {
      final done = catDone[cat] ?? 0;
      catRates[cat] = tot > 0 ? (done / tot) * 100 : 0.0;
    });

    // --- 3. Planning Performance & Correlation ---
    final morningDates = morningRoutines.where((r) => r.isCompleted).map((r) => r.routineDate).toSet();
    final eveningDates = eveningRoutines.where((r) => r.isCompleted).map((r) => r.routineDate).toSet();

    final morningConsistency = (morningDates.length / lookbackDays) * 100;
    final eveningConsistency = (eveningDates.length / lookbackDays) * 100;

    int tasksPlannedDayCompleted = 0;
    int tasksPlannedDayTotal = 0;
    int tasksUnplannedDayCompleted = 0;
    int tasksUnplannedDayTotal = 0;

    for (final t in tasks) {
      final isMorningPlanned = morningDates.contains(t.plannedDate);
      if (isMorningPlanned) {
        tasksPlannedDayTotal++;
        if (t.isCompleted) tasksPlannedDayCompleted++;
      } else {
        tasksUnplannedDayTotal++;
        if (t.isCompleted) tasksUnplannedDayCompleted++;
      }
    }

    final plannedRate = tasksPlannedDayTotal > 0 ? (tasksPlannedDayCompleted / tasksPlannedDayTotal) * 100 : 0.0;
    final unplannedRate = tasksUnplannedDayTotal > 0 ? (tasksUnplannedDayCompleted / tasksUnplannedDayTotal) * 100 : 0.0;

    final focusSummary = FocusAnalyticsEngine.summarize(
      sessions: focusSessions,
      referenceTime: now,
    );

    return DeterministicMetrics(
      weekdayHabitCompletionRates: weekdayRates,
      averageHabitCompletion: avgHabitCompletion,
      mostConsistentHabitTitle: mostConsistent,
      mostMissedHabitTitle: mostMissed,
      totalScheduledHabits: totalScheduled,
      totalCompletedHabits: totalCompleted,
      frequentlyPostponedTasks: frequentlyPostponed,
      overdueTasksCount: overdueCount,
      taskCompletionRate: taskRate,
      categoryTaskCompletion: catRates,
      morningStartupConsistency: morningConsistency.clamp(0.0, 100.0),
      eveningShutdownConsistency: eveningConsistency.clamp(0.0, 100.0),
      taskCompletionOnPlannedDays: plannedRate,
      taskCompletionOnUnplannedDays: unplannedRate,
      focusMinutesToday: focusSummary.today.totalMinutes,
      focusMinutesWeek: focusSummary.thisWeek.totalMinutes,
      focusMinutesMonth: focusSummary.thisMonth.totalMinutes,
      focusSessionsMonth: focusSummary.thisMonth.sessionCount,
      focusRankTitle: focusSummary.rankProfile.rankTitle,
      focusTotalXp: focusSummary.rankProfile.totalXp,
      focusTagsEarnedCount: focusSummary.tagUnlockCounts.values.fold<int>(0, (a, b) => a + b),
      weeklyFocusMinutes: focusSummary.weekdayMinutes,
    );
  }
}
