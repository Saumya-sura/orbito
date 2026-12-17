import 'package:equatable/equatable.dart';
import '../../../../shared/models/common_enums.dart';

/// Daily composite point powering the 7D / 30D / 90D Unified Momentum Curve (#1).
class MomentumPoint extends Equatable {
  final String dateKey; // 'yyyy-MM-dd'
  final String shortLabel; // e.g. 'Dec 16'
  final int momentumScore; // 0..100
  final int focusMinutes;
  final int habitRatePercent; // 0..100
  final int tasksDone;

  const MomentumPoint({
    required this.dateKey,
    required this.shortLabel,
    required this.momentumScore,
    required this.focusMinutes,
    required this.habitRatePercent,
    required this.tasksDone,
  });

  @override
  List<Object?> get props => [
        dateKey,
        shortLabel,
        momentumScore,
        focusMinutes,
        habitRatePercent,
        tasksDone,
      ];
}

/// One axis in the 6-Axis Life Balance Orbit Radar (#2).
class LifeBalanceAxis extends Equatable {
  final String label;
  final double currentScore; // 0..100
  final double previousScore; // 0..100

  const LifeBalanceAxis({
    required this.label,
    required this.currentScore,
    required this.previousScore,
  });

  int get delta => (currentScore - previousScore).round();

  @override
  List<Object?> get props => [label, currentScore, previousScore];
}

class GoalBurnupMilestoneMarker extends Equatable {
  final double stepX; // 0..stepsCount-1 normalized index on burnup chart
  final int percentY;
  final String label;
  final bool isCompleted;

  const GoalBurnupMilestoneMarker({
    required this.stepX,
    required this.percentY,
    required this.label,
    required this.isCompleted,
  });

  @override
  List<Object?> get props => [stepX, percentY, label, isCompleted];
}

/// Burnup series for one strategic Goal (#3 Goal Pace & Milestone Burnup).
class GoalBurnupSeries extends Equatable {
  final String goalId;
  final String title;
  final String horizonLabel;
  final int actualPercent;
  final int idealPercent;
  final String statusLabel;
  final bool isAheadOrOnTrack;
  final bool isBehindOrOverdue;
  final List<double> actualSteps; // 8 points from start -> today (0..100)
  final List<GoalBurnupMilestoneMarker> milestoneMarkers;

  const GoalBurnupSeries({
    required this.goalId,
    required this.title,
    required this.horizonLabel,
    required this.actualPercent,
    required this.idealPercent,
    required this.statusLabel,
    required this.isAheadOrOnTrack,
    required this.isBehindOrOverdue,
    required this.actualSteps,
    this.milestoneMarkers = const [],
  });

  @override
  List<Object?> get props => [
        goalId,
        title,
        horizonLabel,
        actualPercent,
        idealPercent,
        statusLabel,
        isAheadOrOnTrack,
        isBehindOrOverdue,
        actualSteps,
        milestoneMarkers,
      ];
}

/// Daily planned vs. actual completed workload point (#4).
class DailyWorkloadPoint extends Equatable {
  final String dateKey;
  final String dayLabel; // 'Mon'..'Sun'
  final int plannedMinutes;
  final int completedMinutes;
  final int postponedCount;

  const DailyWorkloadPoint({
    required this.dateKey,
    required this.dayLabel,
    required this.plannedMinutes,
    required this.completedMinutes,
    required this.postponedCount,
  });

  bool get isOverloaded =>
      postponedCount >= 2 ||
      (plannedMinutes > 0 && completedMinutes < plannedMinutes * 0.65);

  @override
  List<Object?> get props => [
        dateKey,
        dayLabel,
        plannedMinutes,
        completedMinutes,
        postponedCount,
      ];
}

/// One day's Day-Part breakdown for Day-Flow Energy Stacked Stream (#5).
class DayFlowDayPoint extends Equatable {
  final String dateKey;
  final String shortLabel;
  final Map<DayPart, int> focusMinutesByPart;
  final Map<DayPart, int> tasksDoneByPart;

  const DayFlowDayPoint({
    required this.dateKey,
    required this.shortLabel,
    required this.focusMinutesByPart,
    required this.tasksDoneByPart,
  });

  int totalFocus() => focusMinutesByPart.values.fold(0, (a, b) => a + b);
  int totalTasks() => tasksDoneByPart.values.fold(0, (a, b) => a + b);

  @override
  List<Object?> get props => [
        dateKey,
        shortLabel,
        focusMinutesByPart,
        tasksDoneByPart,
      ];
}

/// Daily Concentric Orbit Rings state (#6).
class OrbitDayRings extends Equatable {
  final String dateKey;
  final String dayInitial; // 'M'..'S'
  final String dateLabel; // 'Dec 16'
  final int focusMinutes;
  final int focusQuotaMinutes;
  final int habitsDone;
  final int habitsTotal;
  final int tasksDone;
  final int tasksTarget;

  const OrbitDayRings({
    required this.dateKey,
    required this.dayInitial,
    required this.dateLabel,
    required this.focusMinutes,
    required this.focusQuotaMinutes,
    required this.habitsDone,
    required this.habitsTotal,
    required this.tasksDone,
    required this.tasksTarget,
  });

  double get focusProgress => focusQuotaMinutes <= 0
      ? 0.0
      : (focusMinutes / focusQuotaMinutes).clamp(0.0, 1.0);

  double get habitsProgress =>
      habitsTotal <= 0 ? 0.0 : (habitsDone / habitsTotal).clamp(0.0, 1.0);

  double get tasksProgress =>
      tasksTarget <= 0 ? 0.0 : (tasksDone / tasksTarget).clamp(0.0, 1.0);

  bool get isFocusClosed => focusQuotaMinutes > 0 && focusMinutes >= focusQuotaMinutes;
  bool get isHabitsClosed => habitsTotal > 0 && habitsDone >= habitsTotal;
  bool get isTasksClosed => tasksTarget > 0 && tasksDone >= tasksTarget;
  bool get allRingsClosed =>
      (focusQuotaMinutes <= 0 || focusMinutes >= focusQuotaMinutes) &&
      (habitsTotal <= 0 || habitsDone >= habitsTotal) &&
      (tasksTarget <= 0 || tasksDone >= tasksTarget) &&
      (focusMinutes > 0 || habitsDone > 0 || tasksDone > 0);

  @override
  List<Object?> get props => [
        dateKey,
        dayInitial,
        dateLabel,
        focusMinutes,
        focusQuotaMinutes,
        habitsDone,
        habitsTotal,
        tasksDone,
        tasksTarget,
      ];
}

/// One day pixel in the 365-Day "Year in Pixels" grid (#2).
class YearPixelDay extends Equatable {
  final String dateKey;
  final int intensity; // 0..4 (or -1 for vacation shield)
  final int focusMinutes;
  final int tasksDone;
  final int habitRatePercent;
  final bool isVacation;

  const YearPixelDay({
    required this.dateKey,
    required this.intensity,
    required this.focusMinutes,
    required this.tasksDone,
    required this.habitRatePercent,
    this.isVacation = false,
  });

  @override
  List<Object?> get props => [
        dateKey,
        intensity,
        focusMinutes,
        tasksDone,
        habitRatePercent,
        isVacation,
      ];
}

/// Complete immutable telemetry snapshot powering all 7 Progress Trackers & widgets (#7).
class ProgressSnapshot extends Equatable {
  final List<MomentumPoint> momentum90d;
  final int currentMomentumScore;
  final int momentumDeltaPercent;
  final List<LifeBalanceAxis> balanceAxes;
  final int balanceScore;
  final int balanceDelta;
  final List<GoalBurnupSeries> goalBurnups;
  final String goalLeadLabel;
  final List<DailyWorkloadPoint> workloadWeek;
  final int workloadRealityPercent;
  final List<DayFlowDayPoint> dayFlow14d;
  final Map<DayPart, int> dayFlowFocusShares; // 0..100 percentages
  final Map<DayPart, int> dayFlowTaskShares; // 0..100 percentages
  final DayPart peakFocusWindow;
  final DayPart peakTaskWindow;
  final List<OrbitDayRings> orbitRingsWeek;
  final int closedDaysThisWeek;
  final int orbitRingsStreak;
  final List<YearPixelDay> yearPixels365;

  const ProgressSnapshot({
    required this.momentum90d,
    required this.currentMomentumScore,
    required this.momentumDeltaPercent,
    required this.balanceAxes,
    required this.balanceScore,
    required this.balanceDelta,
    required this.goalBurnups,
    required this.goalLeadLabel,
    required this.workloadWeek,
    required this.workloadRealityPercent,
    required this.dayFlow14d,
    required this.dayFlowFocusShares,
    required this.dayFlowTaskShares,
    required this.peakFocusWindow,
    required this.peakTaskWindow,
    required this.orbitRingsWeek,
    required this.closedDaysThisWeek,
    required this.orbitRingsStreak,
    this.yearPixels365 = const [],
  });

  List<MomentumPoint> momentumForRange(int days) {
    if (momentum90d.length <= days) return momentum90d;
    return momentum90d.sublist(momentum90d.length - days);
  }

  @override
  List<Object?> get props => [
        momentum90d,
        currentMomentumScore,
        momentumDeltaPercent,
        balanceAxes,
        balanceScore,
        balanceDelta,
        goalBurnups,
        goalLeadLabel,
        workloadWeek,
        workloadRealityPercent,
        dayFlow14d,
        dayFlowFocusShares,
        dayFlowTaskShares,
        peakFocusWindow,
        peakTaskWindow,
        orbitRingsWeek,
        closedDaysThisWeek,
        orbitRingsStreak,
        yearPixels365,
      ];
}
