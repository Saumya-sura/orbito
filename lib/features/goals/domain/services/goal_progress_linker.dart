import 'package:intl/intl.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../focus/domain/models/focus_session.dart';
import '../../../habits/domain/models/habit.dart';
import '../../../habits/domain/models/habit_completion.dart';
import '../../../habits/domain/services/streak_calculator.dart';
import '../../../planner/domain/models/task_item.dart';
import '../../data/repositories/goal_repository.dart';
import '../models/goal.dart';

class GoalHabitExecutionStat {
  final Habit habit;
  final int completedDaysInWindow;
  final int scheduledDaysElapsed;
  final int scheduledDaysTotal;
  final bool isDoneToday;
  final int currentStreak;

  const GoalHabitExecutionStat({
    required this.habit,
    required this.completedDaysInWindow,
    required this.scheduledDaysElapsed,
    required this.scheduledDaysTotal,
    required this.isDoneToday,
    required this.currentStreak,
  });

  int get consistencyPercent => scheduledDaysElapsed <= 0
      ? 0
      : ((completedDaysInWindow / scheduledDaysElapsed) * 100).round().clamp(0, 100);
}

class GoalAttributionBreakdown {
  final int tasksPercent;
  final int habitsPercent;
  final int focusPercent;
  final int directPercent; // Milestones / numeric counter / manual check-ins

  const GoalAttributionBreakdown({
    required this.tasksPercent,
    required this.habitsPercent,
    required this.focusPercent,
    required this.directPercent,
  });

  bool get hasActivity =>
      tasksPercent + habitsPercent + focusPercent + directPercent > 0;
}

class GoalExecutionSummary {
  final Goal goal;
  final List<GoalHabitExecutionStat> linkedHabits;
  final List<TaskItem> linkedTasks;
  final int completedTasksCount;
  final int todayPendingTasksCount;
  final int focusSecondsInvested;
  final bool isCheckedInToday;
  final int effectiveProgressPercent;
  final GoalPaceForecast paceForecast;
  final GoalAttributionBreakdown attribution;

  const GoalExecutionSummary({
    required this.goal,
    required this.linkedHabits,
    required this.linkedTasks,
    required this.completedTasksCount,
    required this.todayPendingTasksCount,
    required this.focusSecondsInvested,
    required this.isCheckedInToday,
    required this.effectiveProgressPercent,
    required this.paceForecast,
    required this.attribution,
  });

  bool get isStandaloneUnlinked =>
      goal.milestones.isEmpty &&
      !goal.hasNumericTarget &&
      linkedHabits.isEmpty &&
      linkedTasks.isEmpty;

  bool get isHabitDrivenOnly =>
      goal.milestones.isEmpty &&
      !goal.hasNumericTarget &&
      linkedHabits.isNotEmpty;

  int get totalHabitHits =>
      linkedHabits.fold<int>(0, (s, h) => s + h.completedDaysInWindow);

  int get totalHabitScheduledElapsed =>
      linkedHabits.fold<int>(0, (s, h) => s + h.scheduledDaysElapsed);

  int get focusMinutesInvested => (focusSecondsInvested / 60).round();

  String get formattedFocusDuration {
    final mins = focusMinutesInvested;
    if (mins < 60) return '${mins}m';
    final h = mins ~/ 60;
    final m = mins % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }
}

/// Connects Planner Tasks (`connectedGoalId`), Habits (`goal_habit_links_v1`),
/// Focus Sessions, Numeric Targets, and Daily Check-ins to active Goals so
/// every goal shows verifiable achievement proof and #37 attribution.
class GoalProgressLinker {
  static const String _prefKey = 'goal_habit_links_v1';
  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');

  static Map<String, List<String>> _readLinks() {
    if (!sl.isRegistered<LocalStorageService>()) return {};
    final raw = sl<LocalStorageService>().getPreference(_prefKey);
    if (raw is Map) {
      return raw.map(
        (k, v) => MapEntry(
          k.toString(),
          v is List ? v.map((e) => e.toString()).toList() : <String>[],
        ),
      );
    }
    return {};
  }

  static List<String> getLinkedHabitIds(String goalId) {
    return _readLinks()[goalId] ?? const [];
  }

  static Future<void> setLinkedHabitIds(String goalId, List<String> habitIds) async {
    if (!sl.isRegistered<LocalStorageService>()) return;
    final map = _readLinks();
    if (habitIds.isEmpty) {
      map.remove(goalId);
    } else {
      map[goalId] = habitIds.toSet().toList();
    }
    await sl<LocalStorageService>().setPreference(_prefKey, map);
  }

  /// Computes a real-time verified proof summary for [goal] reading from storage.
  static GoalExecutionSummary computeExecutionSummaryFromStorage(
    Goal goal, {
    DateTime? referenceDate,
  }) {
    if (!sl.isRegistered<LocalStorageService>()) {
      return computeExecutionSummary(
        goal: goal,
        allHabits: const [],
        allCompletions: const [],
        allTasks: const [],
        allFocusSessions: const [],
        referenceDate: referenceDate,
      );
    }
    final storage = sl<LocalStorageService>();
    final habits = storage.getAllHabits().map((m) => Habit.fromMap(m)).toList();
    final completions =
        storage.getAllCompletions().map((m) => HabitCompletion.fromMap(m)).toList();
    final tasks = storage.getAllTasks().map((m) => TaskItem.fromMap(m)).toList();
    final sessions =
        storage.getAllFocusSessions().map((m) => FocusSession.fromMap(m)).toList();

    return computeExecutionSummary(
      goal: goal,
      allHabits: habits,
      allCompletions: completions,
      allTasks: tasks,
      allFocusSessions: sessions,
      referenceDate: referenceDate,
    );
  }

  static GoalExecutionSummary computeExecutionSummary({
    required Goal goal,
    required List<Habit> allHabits,
    required List<HabitCompletion> allCompletions,
    required List<TaskItem> allTasks,
    required List<FocusSession> allFocusSessions,
    List<String>? explicitLinkedHabitIds,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayStr = _dateFmt.format(today);
    final goalStart = DateTime(goal.createdAt.year, goal.createdAt.month, goal.createdAt.day);
    final goalEnd = DateTime(goal.targetDate.year, goal.targetDate.month, goal.targetDate.day);
    final elapsedEnd = today.isBefore(goalEnd) ? today : goalEnd;

    final linkedHabitIds = explicitLinkedHabitIds ?? getLinkedHabitIds(goal.id);
    final habitById = {for (final h in allHabits) h.id: h};

    final completionsByHabit = <String, List<HabitCompletion>>{};
    for (final c in allCompletions) {
      completionsByHabit.putIfAbsent(c.habitId, () => []).add(c);
    }

    final habitStats = <GoalHabitExecutionStat>[];
    for (final hId in linkedHabitIds) {
      final h = habitById[hId];
      if (h == null) continue;
      final hCompletions = completionsByHabit[hId] ?? const <HabitCompletion>[];
      final doneDates = hCompletions
          .where((c) => c.countsTowardStreak)
          .map((c) => c.completionDate)
          .toSet();

      final habitStart = DateTime(h.startDate.year, h.startDate.month, h.startDate.day);
      final windowStart = habitStart.isAfter(goalStart) ? habitStart : goalStart;

      int scheduledElapsed = 0;
      int completedWindow = 0;
      if (!elapsedEnd.isBefore(windowStart)) {
        for (var d = windowStart;
            !d.isAfter(elapsedEnd);
            d = d.add(const Duration(days: 1))) {
          if (h.isScheduledOn(d)) {
            scheduledElapsed++;
            if (doneDates.contains(_dateFmt.format(d))) {
              completedWindow++;
            }
          }
        }
      }

      int scheduledTotal = 0;
      if (!goalEnd.isBefore(windowStart)) {
        for (var d = windowStart;
            !d.isAfter(goalEnd);
            d = d.add(const Duration(days: 1))) {
          if (h.isScheduledOn(d)) {
            scheduledTotal++;
          }
        }
      }

      final streak = StreakCalculator.calculateCurrentStreak(
        habit: h,
        completions: hCompletions,
        referenceDate: today,
      );

      habitStats.add(
        GoalHabitExecutionStat(
          habit: h,
          completedDaysInWindow: completedWindow,
          scheduledDaysElapsed: scheduledElapsed,
          scheduledDaysTotal: scheduledTotal,
          isDoneToday: doneDates.contains(todayStr),
          currentStreak: streak,
        ),
      );
    }

    final linkedTasks = allTasks.where((t) => t.connectedGoalId == goal.id).toList();
    final completedTasksCount = linkedTasks.where((t) => t.isCompleted).length;
    final todayPendingTasksCount = linkedTasks
        .where((t) => !t.isCompleted && t.plannedDate == todayStr)
        .length;

    final linkedTaskIds = linkedTasks.map((t) => t.id).toSet();
    final goalTitleLower = goal.title.trim().toLowerCase();
    int focusSeconds = 0;
    for (final s in allFocusSessions) {
      final byTask = s.connectedTaskId != null && linkedTaskIds.contains(s.connectedTaskId);
      final byTitle = goalTitleLower.length >= 4 &&
          s.taskTitle.toLowerCase().contains(goalTitleLower);
      if (byTask || byTitle) {
        focusSeconds += s.actualDurationSeconds;
      }
    }

    final isCheckedInToday = goal.checkInDates.contains(todayStr);

    // Honest live progress calculation
    final int effectiveProgress;
    if (goal.status == GoalStatus.completed) {
      effectiveProgress = 100;
    } else if (goal.milestones.isNotEmpty) {
      effectiveProgress = goal.calculateEffectiveProgress();
    } else if (goal.hasNumericTarget) {
      effectiveProgress = goal.calculateEffectiveProgress();
    } else if (habitStats.isNotEmpty || linkedTasks.isNotEmpty) {
      final habitElapsedTotal =
          habitStats.fold<int>(0, (s, h) => s + h.scheduledDaysElapsed);
      final habitHitsTotal =
          habitStats.fold<int>(0, (s, h) => s + h.completedDaysInWindow);
      final habitWindowTotal =
          habitStats.fold<int>(0, (s, h) => s + h.scheduledDaysTotal);

      // Measure against overall goal target horizon when possible so a monthly
      // habit goal reflects overall completion rather than jumping to 100% on day 1.
      final habitDenom = habitWindowTotal > 0 ? habitWindowTotal : habitElapsedTotal;
      final habitScore =
          habitDenom > 0 ? (habitHitsTotal / habitDenom).clamp(0.0, 1.0) : 0.0;
      final taskScore = linkedTasks.isNotEmpty
          ? (completedTasksCount / linkedTasks.length).clamp(0.0, 1.0)
          : 0.0;

      final double blended;
      if (habitStats.isNotEmpty && linkedTasks.isNotEmpty) {
        blended = (habitScore * 0.55) + (taskScore * 0.45);
      } else if (habitStats.isNotEmpty) {
        blended = habitScore;
      } else {
        blended = taskScore;
      }

      final computedPct = (blended * 100).round().clamp(0, 100);
      effectiveProgress = computedPct;
    } else {
      effectiveProgress = goal.progressPercentage.clamp(0, 100);
    }

    // #37 Attribution Breakdown (Tasks vs Habits vs Focus vs Direct/Milestones)
    final taskPts = completedTasksCount * 22.0;
    final totalHabitHits =
        habitStats.fold<int>(0, (s, h) => s + h.completedDaysInWindow);
    final habitPts = totalHabitHits * 14.0;
    final focusPts = (focusSeconds / 600.0) * 8.0; // ~8 pts per 10m focus block
    final doneMilestones = goal.milestones.where((m) => m.isCompleted).length;
    final directPts = (doneMilestones * 18.0) +
        (goal.hasNumericTarget ? goal.currentValue * 6.0 : 0.0) +
        (goal.checkInDates.length * 10.0) +
        ((doneMilestones == 0 &&
                !goal.hasNumericTarget &&
                completedTasksCount == 0 &&
                totalHabitHits == 0 &&
                focusSeconds == 0 &&
                goal.progressPercentage > 0)
            ? goal.progressPercentage.toDouble()
            : 0.0);

    final totalPts = taskPts + habitPts + focusPts + directPts;
    final GoalAttributionBreakdown attribution;
    if (totalPts <= 0.01) {
      attribution = const GoalAttributionBreakdown(
        tasksPercent: 0,
        habitsPercent: 0,
        focusPercent: 0,
        directPercent: 0,
      );
    } else {
      final tPct = ((taskPts / totalPts) * 100).round();
      final hPct = ((habitPts / totalPts) * 100).round();
      final fPct = ((focusPts / totalPts) * 100).round();
      final dPct = (100 - tPct - hPct - fPct).clamp(0, 100);
      attribution = GoalAttributionBreakdown(
        tasksPercent: tPct,
        habitsPercent: hPct,
        focusPercent: fPct,
        directPercent: dPct,
      );
    }

    return GoalExecutionSummary(
      goal: goal,
      linkedHabits: habitStats,
      linkedTasks: linkedTasks,
      completedTasksCount: completedTasksCount,
      todayPendingTasksCount: todayPendingTasksCount,
      focusSecondsInvested: focusSeconds,
      isCheckedInToday: isCheckedInToday,
      effectiveProgressPercent: effectiveProgress,
      paceForecast: goal.computePaceForecast(
        referenceDate: today,
        overrideActualProgress: effectiveProgress,
      ),
      attribution: attribution,
    );
  }

  /// Resolves per-day Goal execution & deadline events for Monthly Calendar markers.
  static Map<String, ({int deadlines, int activityHits, List<String> goalTitles})>
      buildCalendarGoalMarkers({
    required List<Goal> goals,
    required List<HabitCompletion> completions,
    required List<TaskItem> tasks,
  }) {
    final result =
        <String, ({int deadlines, int activityHits, List<String> goalTitles})>{};
    final links = _readLinks();
    final goalById = {for (final g in goals) g.id: g};

    void addEvent(String dateStr, String title, {bool isDeadline = false}) {
      final prev = result[dateStr] ??
          (deadlines: 0, activityHits: 0, goalTitles: <String>[]);
      final nextTitles = [...prev.goalTitles];
      if (!nextTitles.contains(title)) nextTitles.add(title);
      result[dateStr] = (
        deadlines: prev.deadlines + (isDeadline ? 1 : 0),
        activityHits: prev.activityHits + (isDeadline ? 0 : 1),
        goalTitles: nextTitles,
      );
    }

    for (final g in goals) {
      final dueStr = _dateFmt.format(g.targetDate);
      addEvent(dueStr, '${g.title} (Target)', isDeadline: true);
      for (final d in g.checkInDates) {
        addEvent(d, '${g.title} (Check-in)');
      }
    }

    for (final t in tasks) {
      if (t.isCompleted && t.connectedGoalId != null) {
        final g = goalById[t.connectedGoalId!];
        if (g != null) {
          addEvent(t.plannedDate, '${g.title}: ${t.title}');
        }
      }
    }

    for (final c in completions) {
      if (!c.countsTowardStreak) continue;
      for (final g in goals) {
        final habitIds = links[g.id] ?? const [];
        if (habitIds.contains(c.habitId)) {
          addEvent(c.completionDate, '${g.title} (Habit hit)');
        }
      }
    }

    return result;
  }

  /// Advances a single [goal] cleanly: completes its next pending milestone if any,
  /// otherwise adds [percentStep] to `progressPercentage`.
  static Goal advanceGoalByStep(Goal goal, {int percentStep = 15}) {
    if (goal.status == GoalStatus.completed) return goal;
    final nextPendingIdx = goal.milestones.indexWhere((m) => !m.isCompleted);
    if (nextPendingIdx >= 0) {
      final updatedMilestones = List.of(goal.milestones);
      updatedMilestones[nextPendingIdx] =
          updatedMilestones[nextPendingIdx].copyWith(isCompleted: true);
      final done = updatedMilestones.where((m) => m.isCompleted).length;
      final pct = ((done / updatedMilestones.length) * 100).round().clamp(0, 100);
      return goal.copyWith(
        milestones: updatedMilestones,
        progressPercentage: pct,
        status: pct >= 100 ? GoalStatus.completed : goal.status,
        updatedAt: DateTime.now(),
      );
    }

    if (goal.hasNumericTarget) {
      final maxVal = goal.targetValue!;
      final nextVal = (goal.currentValue + 1).clamp(0.0, maxVal * 2);
      final pct = ((nextVal / maxVal) * 100).round().clamp(0, 100);
      return goal.copyWith(
        currentValue: nextVal,
        progressPercentage: pct,
        status: nextVal >= maxVal ? GoalStatus.completed : goal.status,
        updatedAt: DateTime.now(),
      );
    }

    final todayStr = _dateFmt.format(DateTime.now());
    final checkIns = goal.checkInDates.contains(todayStr)
        ? goal.checkInDates
        : [...goal.checkInDates, todayStr];
    final nextPct = (goal.progressPercentage + percentStep).clamp(0, 100);
    return goal.copyWith(
      checkInDates: checkIns,
      progressPercentage: nextPct,
      status: nextPct >= 100 ? GoalStatus.completed : goal.status,
      updatedAt: DateTime.now(),
    );
  }

  static Future<Goal?> advanceGoalForCompletedTask(TaskItem task) async {
    final goalId = task.connectedGoalId;
    if (!task.isCompleted || goalId == null || goalId.isEmpty) return null;
    if (!sl.isRegistered<GoalRepository>()) return null;

    final repo = sl<GoalRepository>();
    final goal = repo.getAllGoals().where((g) => g.id == goalId).firstOrNull;
    if (goal == null || goal.status == GoalStatus.completed) return null;

    final updated = advanceGoalByStep(goal, percentStep: 15);
    await repo.saveGoal(updated);
    return updated;
  }

  static Future<List<Goal>> advanceGoalsForCompletedHabit(String habitId) async {
    if (!sl.isRegistered<GoalRepository>()) return const [];
    final links = _readLinks();
    final repo = sl<GoalRepository>();
    final goals = repo.getAllGoals();
    final updatedGoals = <Goal>[];

    for (final g in goals) {
      if (g.status != GoalStatus.active) continue;
      final linkedHabits = links[g.id] ?? const [];
      if (!linkedHabits.contains(habitId)) continue;
      final updated = advanceGoalByStep(g, percentStep: 10);
      await repo.saveGoal(updated);
      updatedGoals.add(updated);
    }
    return updatedGoals;
  }
}
