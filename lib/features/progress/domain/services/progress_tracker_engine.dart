import 'dart:convert';
import 'dart:math' as math;
import 'package:intl/intl.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../focus/domain/models/focus_session.dart';
import '../../../goals/domain/models/goal.dart';
import '../../../goals/domain/services/goal_progress_linker.dart';
import '../../../habits/domain/models/habit.dart';
import '../../../habits/domain/models/habit_completion.dart';
import '../../../knowledge_base/domain/models/note.dart';
import '../../../planner/domain/models/task_item.dart';
import '../models/progress_snapshot.dart';

/// Single-pass deterministic analytics builder powering all 7 Progress Trackers
/// on Flutter (Dashboard + Insights Progress Hub) and Android Home-Screen Widgets.
class ProgressTrackerEngine {
  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');
  static final DateFormat _shortFmt = DateFormat('MMM d');
  static final DateFormat _dayAbbrFmt = DateFormat('E');

  static ProgressSnapshot computeFromStorage(
    LocalStorageService storage, {
    DateTime? referenceDate,
    int? dailyFocusQuotaMinutes,
  }) {
    final tasks =
        storage.getAllTasks().map((m) => TaskItem.fromMap(m)).toList();
    final habits =
        storage.getAllHabits().map((m) => Habit.fromMap(m)).toList();
    final completions = storage
        .getAllCompletions()
        .map((m) => HabitCompletion.fromMap(m))
        .toList();
    final focusSessions = storage
        .getAllFocusSessions()
        .map((m) => FocusSession.fromMap(m))
        .toList();
    final goals = storage.getAllGoals().map((m) => Goal.fromMap(m)).toList();
    final notes = storage.getAllNotes().map((m) => Note.fromMap(m)).toList();
    final routineRecords = storage.getAllRoutineRecords();

    return compute(
      tasks: tasks,
      habits: habits,
      completions: completions,
      focusSessions: focusSessions,
      goals: goals,
      notes: notes,
      routineRecords: routineRecords,
      dailyFocusQuotaMinutes:
          dailyFocusQuotaMinutes ??
          AppPreferencesController().dailyFocusQuotaMinutes,
      referenceDate: referenceDate,
    );
  }

  static ProgressSnapshot compute({
    required List<TaskItem> tasks,
    required List<Habit> habits,
    required List<HabitCompletion> completions,
    required List<FocusSession> focusSessions,
    required List<Goal> goals,
    required List<Note> notes,
    List<Map<String, dynamic>> routineRecords = const [],
    int dailyFocusQuotaMinutes = 60,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final quota = dailyFocusQuotaMinutes < 15 ? 60 : dailyFocusQuotaMinutes;
    final activeHabits = habits.where((h) => h.isActive).toList();

    // Index all entities once by yyyy-MM-dd to avoid O(90 * N) scans.
    final tasksByDate = <String, List<TaskItem>>{};
    for (final t in tasks) {
      tasksByDate.putIfAbsent(t.plannedDate, () => []).add(t);
    }

    final doneHabitsByDate = <String, Set<String>>{};
    for (final c in completions) {
      if (c.isCompleted) {
        doneHabitsByDate
            .putIfAbsent(c.completionDate, () => <String>{})
            .add(c.habitId);
      }
    }

    final focusByDate = <String, List<FocusSession>>{};
    for (final s in focusSessions) {
      if (s.actualDurationSeconds > 0) {
        focusByDate.putIfAbsent(s.sessionDate, () => []).add(s);
      }
    }

    final morningDoneDates = <String>{};
    final eveningDoneDates = <String>{};
    for (final r in routineRecords) {
      if (r['is_completed'] != true) continue;
      final id = r['id']?.toString() ?? '';
      final dateStr = r['routine_date']?.toString() ?? '';
      if (id.startsWith('morning_')) {
        morningDoneDates.add(
          dateStr.isNotEmpty ? dateStr : id.substring('morning_'.length),
        );
      } else if (id.startsWith('evening_')) {
        eveningDoneDates.add(
          dateStr.isNotEmpty ? dateStr : id.substring('evening_'.length),
        );
      } else if (dateStr.isNotEmpty) {
        if (r.containsKey('priorities_json') || r.containsKey('intent')) {
          morningDoneDates.add(dateStr);
        } else {
          eveningDoneDates.add(dateStr);
        }
      }
    }

    // -----------------------------------------------------------------------
    // 1. Unified Momentum Curve (90D) + 365-Day Year in Pixels (#2)
    // -----------------------------------------------------------------------
    final prefs = AppPreferencesController();
    final momentum90d = <MomentumPoint>[];
    final yearPixels365 = <YearPixelDay>[];
    for (int offset = 364; offset >= 0; offset--) {
      final d = today.subtract(Duration(days: offset));
      final key = _dateFmt.format(d);
      final dayTasks = tasksByDate[key] ?? const <TaskItem>[];
      final doneTasks = dayTasks.where((t) => t.isCompleted).length;
      final isVac = prefs.isDateInVacation(d);

      final scheduledHabits =
          activeHabits.where((h) => h.isScheduledOn(d)).toList();
      final doneHabitSet = doneHabitsByDate[key] ?? const <String>{};
      final doneHabits =
          scheduledHabits.where((h) => doneHabitSet.contains(h.id)).length;
      final habitRate = scheduledHabits.isNotEmpty
          ? (isVac && doneHabits == 0
              ? 100
              : ((doneHabits / scheduledHabits.length) * 100).round().clamp(0, 100))
          : 0;

      final dayFocusMins = (focusByDate[key] ?? const <FocusSession>[])
          .fold<int>(0, (sum, s) => sum + s.focusedMinutes);

      // Composite daily momentum score (0..100) weighted cleanly across pillars
      final focusComponent = (dayFocusMins / quota).clamp(0.0, 1.0) * 40.0;
      final habitComponent = (habitRate / 100.0) * 35.0;
      final taskRatio = dayTasks.isNotEmpty
          ? (doneTasks / dayTasks.length).clamp(0.0, 1.0)
          : (dayFocusMins > 0 || doneHabits > 0 ? 0.5 : 0.0);
      final taskComponent = taskRatio * 25.0;
      final rawScore = (focusComponent + habitComponent + taskComponent).round();
      final momentumScore = rawScore.clamp(0, 100);

      final intensity = isVac
          ? 2
          : (momentumScore >= 80
              ? 4
              : (momentumScore >= 55
                  ? 3
                  : (momentumScore >= 25
                      ? 2
                      : (momentumScore > 0 ? 1 : 0))));

      yearPixels365.add(
        YearPixelDay(
          dateKey: key,
          intensity: intensity,
          focusMinutes: dayFocusMins,
          tasksDone: doneTasks,
          habitRatePercent: habitRate,
          isVacation: isVac,
        ),
      );

      if (offset < 90) {
        momentum90d.add(
          MomentumPoint(
            dateKey: key,
            shortLabel: _shortFmt.format(d),
            momentumScore: momentumScore,
            focusMinutes: dayFocusMins,
            habitRatePercent: habitRate,
            tasksDone: doneTasks,
          ),
        );
      }
    }

    final currentMomentumScore =
        momentum90d.isNotEmpty ? momentum90d.last.momentumScore : 0;
    final thisWeekMom = momentum90d.sublist(math.max(0, momentum90d.length - 7));
    final prevWeekMom = momentum90d.sublist(
      math.max(0, momentum90d.length - 14),
      math.max(0, momentum90d.length - 7),
    );
    final thisWeekAvg = thisWeekMom.isEmpty
        ? 0.0
        : thisWeekMom.map((e) => e.momentumScore).reduce((a, b) => a + b) /
            thisWeekMom.length;
    final prevWeekAvg = prevWeekMom.isEmpty
        ? 0.0
        : prevWeekMom.map((e) => e.momentumScore).reduce((a, b) => a + b) /
            prevWeekMom.length;
    final momentumDeltaPercent = prevWeekAvg <= 0.1
        ? (thisWeekAvg > 0 ? thisWeekAvg.round() : 0)
        : (thisWeekAvg - prevWeekAvg).round();

    // -----------------------------------------------------------------------
    // 2. Life Balance Orbit Radar (6-Axis This Week vs Last Week)
    // -----------------------------------------------------------------------
    double computeWindowScore(
      int startOffsetInclusive,
      int endOffsetInclusive,
      String metric,
    ) {
      int totalTasks = 0, doneTasks = 0;
      int totalHabitSlots = 0, doneHabits = 0;
      int focusMins = 0;
      int routinesDone = 0;
      for (int off = startOffsetInclusive; off <= endOffsetInclusive; off++) {
        final d = today.subtract(Duration(days: off));
        final key = _dateFmt.format(d);
        final dt = tasksByDate[key] ?? const <TaskItem>[];
        totalTasks += dt.length;
        doneTasks += dt.where((t) => t.isCompleted).length;

        final sh = activeHabits.where((h) => h.isScheduledOn(d)).toList();
        totalHabitSlots += sh.length;
        final dh = doneHabitsByDate[key] ?? const <String>{};
        doneHabits += sh.where((h) => dh.contains(h.id)).length;

        focusMins += (focusByDate[key] ?? const <FocusSession>[])
            .fold<int>(0, (s, e) => s + e.focusedMinutes);

        if (morningDoneDates.contains(key)) routinesDone++;
        if (eveningDoneDates.contains(key)) routinesDone++;
      }

      final startWin = today.subtract(Duration(days: endOffsetInclusive));
      final endWin = today.subtract(Duration(days: startOffsetInclusive - 1));
      final noteCount = notes
          .where(
            (n) =>
                !n.isDeleted &&
                !n.updatedAt.isBefore(startWin) &&
                n.updatedAt.isBefore(endWin),
          )
          .length;

      switch (metric) {
        case 'focus':
          return ((focusMins / (quota * 7)) * 100).clamp(0.0, 100.0);
        case 'habits':
          return totalHabitSlots == 0
              ? 0.0
              : ((doneHabits / totalHabitSlots) * 100).clamp(0.0, 100.0);
        case 'tasks':
          return totalTasks == 0
              ? 0.0
              : ((doneTasks / totalTasks) * 100).clamp(0.0, 100.0);
        case 'routines':
          return ((routinesDone / 14.0) * 100).clamp(0.0, 100.0);
        case 'notes':
          return ((noteCount / 5.0) * 100).clamp(0.0, 100.0);
        default:
          return 0.0;
      }
    }

    final activeGoals = goals.where((g) {
      final live = GoalProgressLinker.computeExecutionSummary(
        goal: g,
        allHabits: habits,
        allCompletions: completions,
        allTasks: tasks,
        allFocusSessions: focusSessions,
        referenceDate: today,
      );
      return g.status == GoalStatus.active || live.effectiveProgressPercent < 100;
    }).toList();
    double goalPaceCurr = 0.0;
    double goalPacePrev = 0.0;
    if (goals.isNotEmpty) {
      double sumCurr = 0.0;
      double sumPrev = 0.0;
      for (final g in goals) {
        final summary = GoalProgressLinker.computeExecutionSummary(
          goal: g,
          allHabits: habits,
          allCompletions: completions,
          allTasks: tasks,
          allFocusSessions: focusSessions,
          referenceDate: today,
        );
        final fCurr = summary.paceForecast;
        final fPrev = g.computePaceForecast(
          referenceDate: today.subtract(const Duration(days: 7)),
          overrideActualProgress: summary.effectiveProgressPercent,
        );
        final currScore = fCurr.expectedProgress <= 0
            ? fCurr.actualProgress.toDouble()
            : ((fCurr.actualProgress / fCurr.expectedProgress) * 85.0)
                .clamp(0.0, 100.0);
        final prevScore = fPrev.expectedProgress <= 0
            ? fPrev.actualProgress.toDouble()
            : ((fPrev.actualProgress / fPrev.expectedProgress) * 85.0)
                .clamp(0.0, 100.0);
        sumCurr += currScore;
        sumPrev += prevScore;
      }
      goalPaceCurr = (sumCurr / goals.length).clamp(0.0, 100.0);
      goalPacePrev = (sumPrev / goals.length).clamp(0.0, 100.0);
    }

    final balanceAxes = <LifeBalanceAxis>[
      LifeBalanceAxis(
        label: 'Deep Focus',
        currentScore: computeWindowScore(0, 6, 'focus'),
        previousScore: computeWindowScore(7, 13, 'focus'),
      ),
      LifeBalanceAxis(
        label: 'Habits',
        currentScore: computeWindowScore(0, 6, 'habits'),
        previousScore: computeWindowScore(7, 13, 'habits'),
      ),
      LifeBalanceAxis(
        label: 'Tasks Done',
        currentScore: computeWindowScore(0, 6, 'tasks'),
        previousScore: computeWindowScore(7, 13, 'tasks'),
      ),
      LifeBalanceAxis(
        label: 'Goal Pace',
        currentScore: goalPaceCurr,
        previousScore: goalPacePrev,
      ),
      LifeBalanceAxis(
        label: 'Routines',
        currentScore: computeWindowScore(0, 6, 'routines'),
        previousScore: computeWindowScore(7, 13, 'routines'),
      ),
      LifeBalanceAxis(
        label: 'Notes',
        currentScore: computeWindowScore(0, 6, 'notes'),
        previousScore: computeWindowScore(7, 13, 'notes'),
      ),
    ];

    final balanceScore = (balanceAxes
                .map((e) => e.currentScore)
                .reduce((a, b) => a + b) /
            balanceAxes.length)
        .round();
    final prevBalanceScore = (balanceAxes
                .map((e) => e.previousScore)
                .reduce((a, b) => a + b) /
            balanceAxes.length)
        .round();
    final balanceDelta = balanceScore - prevBalanceScore;

    // -----------------------------------------------------------------------
    // 3. Goal Pace & Milestone Burnup Series
    // -----------------------------------------------------------------------
    final goalPool = activeGoals.isNotEmpty ? activeGoals : goals;
    final goalBurnups = <GoalBurnupSeries>[];
    for (final g in goalPool.take(6)) {
      final execSummary = GoalProgressLinker.computeExecutionSummary(
        goal: g,
        allHabits: habits,
        allCompletions: completions,
        allTasks: tasks,
        allFocusSessions: focusSessions,
        referenceDate: today,
      );
      final f = execSummary.paceForecast;
      final steps = <double>[];
      final actual = f.actualProgress.toDouble();
      final ms = g.milestones;
      final completedMs = ms.where((m) => m.isCompleted).toList();
      final totalMs = ms.length;

      // Construct 8 clean chronological burnup points (0..7)
      for (int i = 0; i < 8; i++) {
        if (i == 0) {
          steps.add(0);
          continue;
        }
        if (i == 7) {
          steps.add(actual);
          continue;
        }
        final frac = i / 7.0;
        if (totalMs > 0) {
          final achievedStep = (completedMs.length * frac).floor();
          final pct = ((achievedStep / totalMs) * 100.0).clamp(0.0, actual);
          steps.add(pct);
        } else {
          final curved = actual * math.pow(frac, 0.92);
          steps.add(curved.roundToDouble().clamp(0.0, actual));
        }
      }

      final markers = <GoalBurnupMilestoneMarker>[];
      if (ms.isNotEmpty) {
        final doneMs = ms.where((m) => m.isCompleted).take(3).toList();
        final showMs = doneMs.isNotEmpty ? doneMs : ms.take(3).toList();
        for (int idx = 0; idx < showMs.length; idx++) {
          final stepX = ((idx + 1) / (showMs.length + 1)) * 7.0;
          final y = showMs[idx].isCompleted
              ? (((idx + 1) / ms.length) * 100).round().clamp(5, actual.round())
              : f.expectedProgress.clamp(10, 95);
          final label = showMs[idx].title.length > 14
              ? '${showMs[idx].title.substring(0, 12)}..'
              : showMs[idx].title;
          markers.add(
            GoalBurnupMilestoneMarker(
              stepX: stepX,
              percentY: y,
              label: label,
              isCompleted: showMs[idx].isCompleted,
            ),
          );
        }
      }

      final isAheadOrOnTrack = f.status == GoalPaceStatus.ahead ||
          f.status == GoalPaceStatus.onTrack ||
          f.status == GoalPaceStatus.completed;
      goalBurnups.add(
        GoalBurnupSeries(
          goalId: g.id,
          title: g.title,
          horizonLabel:
              '${g.timeframe.displayName} • ${f.daysRemaining >= 0 ? '${f.daysRemaining}d left' : '${-f.daysRemaining}d overdue'}',
          actualPercent: f.actualProgress,
          idealPercent: f.expectedProgress,
          statusLabel: f.badgeLabel,
          isAheadOrOnTrack: isAheadOrOnTrack,
          isBehindOrOverdue: !isAheadOrOnTrack,
          actualSteps: steps,
          milestoneMarkers: markers,
        ),
      );
    }

    final goalLeadLabel = goalBurnups.isEmpty
        ? 'No goals'
        : goalBurnups.first.statusLabel;

    // -----------------------------------------------------------------------
    // 4. Planned vs. Completed Workload Reality (Last 7 Days)
    // -----------------------------------------------------------------------
    final workloadWeek = <DailyWorkloadPoint>[];
    int totalPlannedW = 0;
    int totalCompletedW = 0;
    for (int off = 6; off >= 0; off--) {
      final d = today.subtract(Duration(days: off));
      final key = _dateFmt.format(d);
      final dt = tasksByDate[key] ?? const <TaskItem>[];
      int plannedM = 0;
      int completedM = 0;
      int postponedCount = 0;
      for (final t in dt) {
        final est = t.estimatedDurationMinutes > 0
            ? t.estimatedDurationMinutes
            : 25;
        plannedM += est;
        if (t.isCompleted) {
          completedM += (t.actualDurationMinutes != null &&
                  t.actualDurationMinutes! > 0)
              ? t.actualDurationMinutes!
              : est;
        }
        if (!t.isCompleted && t.postponedCount > 0) {
          postponedCount++;
        }
      }
      final loggedFocusM = (focusByDate[key] ?? const <FocusSession>[])
          .fold<int>(0, (s, e) => s + e.focusedMinutes);
      // Avoid double counting if focus sessions linked to completed tasks:
      completedM = math.max(completedM, loggedFocusM);

      totalPlannedW += plannedM;
      totalCompletedW += completedM;

      workloadWeek.add(
        DailyWorkloadPoint(
          dateKey: key,
          dayLabel: _dayAbbrFmt.format(d),
          plannedMinutes: plannedM,
          completedMinutes: completedM,
          postponedCount: postponedCount,
        ),
      );
    }
    final workloadRealityPercent = totalPlannedW == 0
        ? (totalCompletedW > 0 ? 100 : 0)
        : ((totalCompletedW / totalPlannedW) * 100).round().clamp(0, 150);

    // -----------------------------------------------------------------------
    // 5. Day-Flow Energy Stacked Stream (14 Days x 4 DayParts)
    // -----------------------------------------------------------------------
    final dayFlow14d = <DayFlowDayPoint>[];
    final aggFocus = {
      for (final p in DayPart.timeWindows) p: 0,
    };
    final aggTasks = {
      for (final p in DayPart.timeWindows) p: 0,
    };

    for (int off = 13; off >= 0; off--) {
      final d = today.subtract(Duration(days: off));
      final key = _dateFmt.format(d);
      final focusMap = {for (final p in DayPart.timeWindows) p: 0};
      final taskMap = {for (final p in DayPart.timeWindows) p: 0};

      for (final s in focusByDate[key] ?? const <FocusSession>[]) {
        final part = DayPart.fromHour(s.startedAt.hour);
        final targetPart = part == DayPart.anytime ? DayPart.morning : part;
        focusMap[targetPart] = (focusMap[targetPart] ?? 0) + s.focusedMinutes;
        aggFocus[targetPart] = (aggFocus[targetPart] ?? 0) + s.focusedMinutes;
      }

      for (final t in tasksByDate[key] ?? const <TaskItem>[]) {
        if (!t.isCompleted) continue;
        var part = t.dayPart;
        if (part == DayPart.anytime) {
          part = t.completedAt != null
              ? DayPart.fromHour(t.completedAt!.hour)
              : DayPart.morning;
        }
        if (part == DayPart.anytime) part = DayPart.morning;
        taskMap[part] = (taskMap[part] ?? 0) + 1;
        aggTasks[part] = (aggTasks[part] ?? 0) + 1;
      }

      dayFlow14d.add(
        DayFlowDayPoint(
          dateKey: key,
          shortLabel: _shortFmt.format(d),
          focusMinutesByPart: focusMap,
          tasksDoneByPart: taskMap,
        ),
      );
    }

    final totalFocusAgg = aggFocus.values.fold<int>(0, (a, b) => a + b);
    final totalTaskAgg = aggTasks.values.fold<int>(0, (a, b) => a + b);

    final dayFlowFocusShares = {
      for (final p in DayPart.timeWindows)
        p: totalFocusAgg == 0
            ? 0
            : ((aggFocus[p]! / totalFocusAgg) * 100).round(),
    };
    final dayFlowTaskShares = {
      for (final p in DayPart.timeWindows)
        p: totalTaskAgg == 0
            ? 0
            : ((aggTasks[p]! / totalTaskAgg) * 100).round(),
    };

    var peakFocusWindow = DayPart.morning;
    int maxFocusWin = -1;
    for (final p in DayPart.timeWindows) {
      if (aggFocus[p]! > maxFocusWin) {
        maxFocusWin = aggFocus[p]!;
        peakFocusWindow = p;
      }
    }

    var peakTaskWindow = DayPart.morning;
    int maxTaskWin = -1;
    for (final p in DayPart.timeWindows) {
      if (aggTasks[p]! > maxTaskWin) {
        maxTaskWin = aggTasks[p]!;
        peakTaskWindow = p;
      }
    }

    // -----------------------------------------------------------------------
    // 6. Concentric Orbit Rings + 7-Day Closure Streak
    // -----------------------------------------------------------------------
    final orbitRingsWeek = <OrbitDayRings>[];
    int closedDaysThisWeek = 0;
    for (int off = 6; off >= 0; off--) {
      final d = today.subtract(Duration(days: off));
      final key = _dateFmt.format(d);
      final dayFocusMins = (focusByDate[key] ?? const <FocusSession>[])
          .fold<int>(0, (s, e) => s + e.focusedMinutes);

      final scheduled =
          activeHabits.where((h) => h.isScheduledOn(d)).toList();
      final doneHabitSet = doneHabitsByDate[key] ?? const <String>{};
      final doneH = scheduled.where((h) => doneHabitSet.contains(h.id)).length;

      final dayTasks = tasksByDate[key] ?? const <TaskItem>[];
      final doneT = dayTasks.where((t) => t.isCompleted).length;
      final targetT = dayTasks.isEmpty ? 3 : math.max(1, dayTasks.length);

      final ringDay = OrbitDayRings(
        dateKey: key,
        dayInitial: _dayAbbrFmt.format(d).substring(0, 1).toUpperCase(),
        dateLabel: _shortFmt.format(d),
        focusMinutes: dayFocusMins,
        focusQuotaMinutes: quota,
        habitsDone: doneH,
        habitsTotal: scheduled.length,
        tasksDone: doneT,
        tasksTarget: targetT,
      );
      if (ringDay.allRingsClosed) closedDaysThisWeek++;
      orbitRingsWeek.add(ringDay);
    }

    int ringsStreak = 0;
    for (int i = orbitRingsWeek.length - 1; i >= 0; i--) {
      if (orbitRingsWeek[i].allRingsClosed) {
        ringsStreak++;
      } else {
        // Allow today to still be in progress without breaking streak from yesterday
        if (i == orbitRingsWeek.length - 1) continue;
        break;
      }
    }

    return ProgressSnapshot(
      momentum90d: momentum90d,
      currentMomentumScore: currentMomentumScore,
      momentumDeltaPercent: momentumDeltaPercent,
      balanceAxes: balanceAxes,
      balanceScore: balanceScore,
      balanceDelta: balanceDelta,
      goalBurnups: goalBurnups,
      goalLeadLabel: goalLeadLabel,
      workloadWeek: workloadWeek,
      workloadRealityPercent: workloadRealityPercent,
      dayFlow14d: dayFlow14d,
      dayFlowFocusShares: dayFlowFocusShares,
      dayFlowTaskShares: dayFlowTaskShares,
      peakFocusWindow: peakFocusWindow,
      peakTaskWindow: peakTaskWindow,
      orbitRingsWeek: orbitRingsWeek,
      closedDaysThisWeek: closedDaysThisWeek,
      orbitRingsStreak: ringsStreak,
      yearPixels365: yearPixels365,
    );
  }

  /// Serializes compact JSON maps for the 7 Android Home-Screen Progress Widgets.
  static Map<String, String> encodeWidgetPayloads(ProgressSnapshot s) {
    final mom30 = s.momentumForRange(30);
    final momPayload = jsonEncode({
      'score': s.currentMomentumScore,
      'delta': s.momentumDeltaPercent,
      'scores': mom30.map((e) => e.momentumScore).toList(),
      'focus': mom30.map((e) => e.focusMinutes).toList(),
      'subtitle':
          '30D avg ${_avg(mom30.map((e) => e.momentumScore))} • ${s.momentumDeltaPercent >= 0 ? '+' : ''}${s.momentumDeltaPercent}% vs last wk',
    });

    final radarPayload = jsonEncode({
      'score': s.balanceScore,
      'delta': s.balanceDelta,
      'axes': s.balanceAxes
          .map(
            (a) => {
              'label': a.label,
              'curr': a.currentScore.round(),
              'prev': a.previousScore.round(),
            },
          )
          .toList(),
    });

    final topGoal = s.goalBurnups.isNotEmpty ? s.goalBurnups.first : null;
    final goalPayload = jsonEncode({
      'title': topGoal?.title ?? 'No Active Goal',
      'horizon': topGoal?.horizonLabel ?? 'Add a goal in Planner',
      'actual': topGoal?.actualPercent ?? 0,
      'ideal': topGoal?.idealPercent ?? 0,
      'status': topGoal?.statusLabel ?? 'Ready',
      'ahead': topGoal?.isAheadOrOnTrack ?? true,
      'steps':
          topGoal?.actualSteps.map((e) => e.round()).toList() ?? [0, 0, 0, 0, 0, 0, 0, 0],
      'goals': s.goalBurnups
          .map(
            (g) => {
              'id': g.goalId,
              'title': g.title,
              'horizon': g.horizonLabel,
              'actual': g.actualPercent,
              'ideal': g.idealPercent,
              'status': g.statusLabel,
              'ahead': g.isAheadOrOnTrack,
              'steps': g.actualSteps.map((e) => e.round()).toList(),
            },
          )
          .toList(),
    });

    final workloadPayload = jsonEncode({
      'reality': s.workloadRealityPercent,
      'days': s.workloadWeek
          .map(
            (w) => {
              'd': w.dayLabel.substring(0, 1),
              'p': w.plannedMinutes,
              'c': w.completedMinutes,
              'o': w.isOverloaded ? 1 : 0,
            },
          )
          .toList(),
    });

    final peakPct = s.dayFlowFocusShares[s.peakFocusWindow] ?? 0;
    final dayFlowPayload = jsonEncode({
      'peak': '${s.peakFocusWindow.displayName} ($peakPct%)',
      'days': s.dayFlow14d
          .map(
            (d) => [
              d.focusMinutesByPart[DayPart.morning] ?? 0,
              d.focusMinutesByPart[DayPart.afternoon] ?? 0,
              d.focusMinutesByPart[DayPart.evening] ?? 0,
              d.focusMinutesByPart[DayPart.night] ?? 0,
            ],
          )
          .toList(),
    });

    final todayRing = s.orbitRingsWeek.last;
    final ringsPayload = jsonEncode({
      'focus': todayRing.focusMinutes,
      'focusQuota': todayRing.focusQuotaMinutes,
      'habits': todayRing.habitsDone,
      'habitsTotal': todayRing.habitsTotal,
      'tasks': todayRing.tasksDone,
      'tasksTarget': todayRing.tasksTarget,
      'closedCount': s.closedDaysThisWeek,
      'streak': s.orbitRingsStreak,
      'week': s.orbitRingsWeek
          .map(
            (r) => {
              'd': r.dayInitial,
              'f': (r.focusProgress * 100).round(),
              'h': (r.habitsProgress * 100).round(),
              't': (r.tasksProgress * 100).round(),
              'closed': r.allRingsClosed ? 1 : 0,
            },
          )
          .toList(),
    });

    final hubPayload = jsonEncode({
      'momentum': s.currentMomentumScore,
      'delta': s.momentumDeltaPercent,
      'balance': s.balanceScore,
      'streak': s.orbitRingsStreak,
      'goalLead': s.goalLeadLabel,
      'focus': todayRing.focusMinutes,
      'focusQuota': todayRing.focusQuotaMinutes,
      'habits': todayRing.habitsDone,
      'habitsTotal': todayRing.habitsTotal,
      'tasks': todayRing.tasksDone,
      'tasksTarget': todayRing.tasksTarget,
      'curve': s.momentumForRange(14).map((e) => e.momentumScore).toList(),
    });

    return {
      'progress_momentum_json': momPayload,
      'progress_radar_json': radarPayload,
      'progress_goal_burnup_json': goalPayload,
      'progress_workload_json': workloadPayload,
      'progress_dayflow_json': dayFlowPayload,
      'progress_rings_json': ringsPayload,
      'progress_hub_json': hubPayload,
    };
  }

  static int _avg(Iterable<int> values) {
    final list = values.toList();
    if (list.isEmpty) return 0;
    return (list.reduce((a, b) => a + b) / list.length).round();
  }
}
