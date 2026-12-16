import 'package:intl/intl.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../habits/domain/models/habit.dart';
import '../../../habits/domain/models/habit_completion.dart';
import '../../../planner/domain/models/task_item.dart';
import '../../../knowledge_base/domain/models/note.dart';
import '../../../goals/domain/models/goal.dart';
import '../../../focus/domain/models/focus_session.dart';
import '../models/weekly_focus_contract.dart';

class ReadinessReport {
  final int overallScore;
  final String statusGrade;

  const ReadinessReport({
    required this.overallScore,
    required this.statusGrade,
  });
}

class WorkloadRealityEvaluation {
  final double totalEstimatedHours;
  final double historicalDailyCapacityHours;
  final bool isOverloaded;
  final String recommendation;

  const WorkloadRealityEvaluation({
    required this.totalEstimatedHours,
    required this.historicalDailyCapacityHours,
    required this.isOverloaded,
    required this.recommendation,
  });
}

class StaleReadLaterItem {
  final Note note;
  final int daysStale;

  const StaleReadLaterItem({required this.note, required this.daysStale});
}

class HabitFrictionDiagnostic {
  final Habit habit;
  final int skipCountPast14Days;
  final String suspectedCause;
  final String adjustmentSuggestion;

  const HabitFrictionDiagnostic({
    required this.habit,
    required this.skipCountPast14Days,
    required this.suspectedCause,
    required this.adjustmentSuggestion,
  });
}

class AssistantIntelligenceEngine {
  /// Evaluates morning planned workload vs user's historical daily capacity (e.g. 4.5 hours)
  static WorkloadRealityEvaluation evaluateMorningWorkload({
    required List<TaskItem> todayTasks,
    double historicalCapacityHours = 4.5,
  }) {
    int totalMinutes = 0;
    for (final t in todayTasks) {
      if (!t.isCompleted) {
        totalMinutes += t.estimatedDurationMinutes;
      }
    }

    final totalHours = totalMinutes / 60.0;
    final isOverloaded = totalHours > (historicalCapacityHours * 1.35);

    String recommendation = 'Workload is balanced and realistic.';
    if (isOverloaded) {
      final excessHours = (totalHours - historicalCapacityHours).toStringAsFixed(1);
      recommendation = 'You have planned ${totalHours.toStringAsFixed(1)}h of tasks, which exceeds your typical daily focus capacity (${historicalCapacityHours}h) by ${excessHours}h. '
          'To prevent cognitive fatigue, consider moving 2 lower-priority tasks to tomorrow.';
    }

    return WorkloadRealityEvaluation(
      totalEstimatedHours: totalHours,
      historicalDailyCapacityHours: historicalCapacityHours,
      isOverloaded: isOverloaded,
      recommendation: recommendation,
    );
  }

  /// Identifies notes containing links or marked as research/reading that have not been updated or opened in > 7 days
  static List<StaleReadLaterItem> findStaleReadLaterItems({
    required List<Note> notes,
    int staleThresholdDays = 7,
  }) {
    final now = DateTime.now();
    final List<StaleReadLaterItem> results = [];

    for (final note in notes) {
      final hasLink = note.content.contains('http://') || note.content.contains('https://') || note.tags.contains('read_later');
      if (hasLink && !note.isArchived && !note.isDeleted) {
        final daysOld = now.difference(note.updatedAt).inDays;
        if (daysOld >= staleThresholdDays) {
          results.add(StaleReadLaterItem(note: note, daysStale: daysOld));
        }
      }
    }

    results.sort((a, b) => b.daysStale.compareTo(a.daysStale));
    return results;
  }

  /// Habit Friction Detective: Identifies habits skipped >= 3 times in the past 14 days and diagnoses root causes
  static List<HabitFrictionDiagnostic> diagnoseHabitFriction({
    required List<Habit> habits,
    required List<HabitCompletion> completions,
    int lookbackDays = 14,
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final List<HabitFrictionDiagnostic> diagnostics = [];

    final completionMap = <String, Set<String>>{};
    for (final c in completions) {
      if (c.isCompleted) {
        completionMap.putIfAbsent(c.habitId, () => <String>{}).add(c.completionDate);
      }
    }

    for (final habit in habits) {
      int scheduledCount = 0;
      int completedCount = 0;

      for (int i = 0; i < lookbackDays; i++) {
        final d = today.subtract(Duration(days: i));
        if (habit.isScheduledOn(d)) {
          scheduledCount++;
          final dStr = DateFormat('yyyy-MM-dd').format(d);
          if (completionMap[habit.id]?.contains(dStr) == true) {
            completedCount++;
          }
        }
      }

      final missedCount = scheduledCount - completedCount;
      if (missedCount >= 3) {
        String cause = 'Recurring evening friction or high task scope';
        String suggestion = 'Shift to a 15-minute starter slot earlier in the day or lower the daily target.';

        if (habit.frequencyType == FrequencyType.daily) {
          cause = 'Daily habit fatigue without designated rest days';
          suggestion = 'Switch to Mon-Fri schedule to give yourself intentional recovery on weekends.';
        }

        diagnostics.add(HabitFrictionDiagnostic(
          habit: habit,
          skipCountPast14Days: missedCount,
          suspectedCause: cause,
          adjustmentSuggestion: suggestion,
        ));
      }
    }

    return diagnostics;
  }

  /// Prepares Sunday Weekly Focus Contract from active monthly goals
  static WeeklyFocusContract draftWeeklyFocusContract({
    required List<Goal> activeGoals,
    required List<TaskItem> pendingTasks,
  }) {
    final now = DateTime.now();
    // Monday of next week
    final nextMonday = now.add(Duration(days: (8 - now.weekday) % 7));
    final nextSunday = nextMonday.add(const Duration(days: 6));

    final outcomes = <String>[];
    for (final g in activeGoals.take(2)) {
      final incomplete = g.milestones.where((m) => !m.isCompleted).toList();
      if (incomplete.isNotEmpty) {
        outcomes.add('${g.title}: Complete milestone "${incomplete.first.title}"');
      } else if (g.milestones.isNotEmpty) {
        outcomes.add('${g.title}: Maintain completed milestones');
      } else {
        outcomes.add('${g.title}: Advance weekly progress to +25%');
      }
    }

    if (outcomes.length < 3 && pendingTasks.isNotEmpty) {
      final highPrio = pendingTasks.where((t) => t.isTopPriority || t.priority == Priority.urgent).toList();
      if (highPrio.isNotEmpty) {
        outcomes.add('Complete top deferred priority: "${highPrio.first.title}"');
      }
    }

    final fallbackAnchors = [
      'Complete Morning Startup routine on 5 consecutive days.',
      'Establish a 60-minute uninterrupted deep work block.',
      'Conduct Sunday weekly review and clear backlog.',
    ];

    for (final anchor in fallbackAnchors) {
      if (outcomes.length >= 3) break;
      outcomes.add(anchor);
    }

    return WeeklyFocusContract(
      id: 'contract_${DateFormat('yyyyMMdd').format(nextMonday)}',
      weekStartDate: DateFormat('yyyy-MM-dd').format(nextMonday),
      weekEndDate: DateFormat('yyyy-MM-dd').format(nextSunday),
      strategicOutcomes: outcomes.take(3).toList(),
      strategicRationale: 'Focusing on 3 strategic anchors eliminates context switching and drives tangible progress on your monthly goals.',
      isApproved: false,
      createdAt: DateTime.now(),
    );
  }

  /// Computes a composite daily readiness score across tasks, habits, rituals, and focus blocks.
  static ReadinessReport computeReadinessIndex({
    required String userName,
    required List<TaskItem> todayTasks,
    required List<Habit> scheduledHabits,
    required List<HabitCompletion> todayCompletions,
    required bool isMorningDone,
    required bool isEveningDone,
    List<FocusSession> focusSessions = const [],
  }) {
    final activeHabits = scheduledHabits.where((h) => h.isActive).toList();
    final taskRatio = todayTasks.isEmpty
        ? 0.6
        : todayTasks.where((t) => t.isCompleted).length / todayTasks.length;
    final habitRatio = activeHabits.isEmpty
        ? 0.6
        : activeHabits
                .where((h) => todayCompletions
                    .any((c) => c.habitId == h.id && c.isCompleted))
                .length /
            activeHabits.length;

    final todayIso = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final todayFocusMinutes = focusSessions
        .where((s) => s.isCompleted && s.sessionDate == todayIso)
        .fold<int>(0, (sum, s) => sum + (s.actualDurationSeconds ~/ 60));

    final ritualScore = (isMorningDone ? 10 : 0) + (isEveningDone ? 5 : 0);
    final focusScore = ((todayFocusMinutes / 45.0).clamp(0.0, 1.0) * 15).round();
    final raw = (taskRatio * 40).round() +
        (habitRatio * 30).round() +
        ritualScore +
        focusScore;
    final score = raw.clamp(0, 100);

    final grade = score >= 80
        ? 'OPTIMAL'
        : score >= 55
            ? 'STEADY'
            : score >= 30
                ? 'BUILDING'
                : 'LOW';

    return ReadinessReport(
      overallScore: score,
      statusGrade: grade,
    );
  }
}
