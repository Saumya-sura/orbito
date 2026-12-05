import 'package:equatable/equatable.dart';
import '../../../planner/domain/models/task_item.dart';

class DeterministicMetrics extends Equatable {
  final Map<int, double> weekdayHabitCompletionRates; // 1 = Mon ... 7 = Sun, value 0.0 - 100.0
  final double averageHabitCompletion;
  final String? mostConsistentHabitTitle;
  final String? mostMissedHabitTitle;
  final int totalScheduledHabits;
  final int totalCompletedHabits;

  final List<TaskItem> frequentlyPostponedTasks;
  final int overdueTasksCount;
  final double taskCompletionRate;
  final Map<String, double> categoryTaskCompletion;

  final double morningStartupConsistency; // % of past 14 days
  final double eveningShutdownConsistency; // % of past 14 days
  final double taskCompletionOnPlannedDays;
  final double taskCompletionOnUnplannedDays;

  // Focus Centre Telemetry (Day / Week / Month + Gamification)
  final int focusMinutesToday;
  final int focusMinutesWeek;
  final int focusMinutesMonth;
  final int focusSessionsMonth;
  final String focusRankTitle;
  final int focusTotalXp;
  final int focusTagsEarnedCount;
  final Map<int, int> weeklyFocusMinutes;

  const DeterministicMetrics({
    required this.weekdayHabitCompletionRates,
    required this.averageHabitCompletion,
    this.mostConsistentHabitTitle,
    this.mostMissedHabitTitle,
    required this.totalScheduledHabits,
    required this.totalCompletedHabits,
    required this.frequentlyPostponedTasks,
    required this.overdueTasksCount,
    required this.taskCompletionRate,
    required this.categoryTaskCompletion,
    required this.morningStartupConsistency,
    required this.eveningShutdownConsistency,
    required this.taskCompletionOnPlannedDays,
    required this.taskCompletionOnUnplannedDays,
    this.focusMinutesToday = 0,
    this.focusMinutesWeek = 0,
    this.focusMinutesMonth = 0,
    this.focusSessionsMonth = 0,
    this.focusRankTitle = 'Focus Initiate',
    this.focusTotalXp = 0,
    this.focusTagsEarnedCount = 0,
    this.weeklyFocusMinutes = const {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0},
  });

  Map<String, dynamic> toMap() {
    return {
      'weekday_habit_rates': weekdayHabitCompletionRates.map((k, v) => MapEntry(k.toString(), v)),
      'avg_habit_completion': averageHabitCompletion,
      'most_consistent_habit': mostConsistentHabitTitle,
      'most_missed_habit': mostMissedHabitTitle,
      'total_scheduled_habits': totalScheduledHabits,
      'total_completed_habits': totalCompletedHabits,
      'frequently_postponed_count': frequentlyPostponedTasks.length,
      'overdue_tasks_count': overdueTasksCount,
      'task_completion_rate': taskCompletionRate,
      'category_completion': categoryTaskCompletion,
      'morning_consistency': morningStartupConsistency,
      'evening_consistency': eveningShutdownConsistency,
      'completion_on_planned_days': taskCompletionOnPlannedDays,
      'completion_on_unplanned_days': taskCompletionOnUnplannedDays,
      'focus_minutes_today': focusMinutesToday,
      'focus_minutes_week': focusMinutesWeek,
      'focus_minutes_month': focusMinutesMonth,
      'focus_sessions_month': focusSessionsMonth,
      'focus_rank_title': focusRankTitle,
      'focus_total_xp': focusTotalXp,
      'focus_tags_earned_count': focusTagsEarnedCount,
    };
  }

  @override
  List<Object?> get props => [
        weekdayHabitCompletionRates,
        averageHabitCompletion,
        mostConsistentHabitTitle,
        mostMissedHabitTitle,
        totalScheduledHabits,
        totalCompletedHabits,
        frequentlyPostponedTasks,
        overdueTasksCount,
        taskCompletionRate,
        categoryTaskCompletion,
        morningStartupConsistency,
        eveningShutdownConsistency,
        taskCompletionOnPlannedDays,
        taskCompletionOnUnplannedDays,
        focusMinutesToday,
        focusMinutesWeek,
        focusMinutesMonth,
        focusTotalXp,
      ];
}
