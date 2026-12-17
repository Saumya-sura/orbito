import 'package:equatable/equatable.dart';
import '../../../../shared/models/common_enums.dart';
import 'goal_milestone.dart';

enum GoalPaceStatus {
  completed,
  ahead,
  onTrack,
  behind,
  overdue,
}

class GoalPaceForecast extends Equatable {
  final GoalPaceStatus status;
  final int actualProgress;
  final int expectedProgress;
  final int deltaPercent;
  final int daysRemaining;
  final int remainingMilestones;
  final double? milestonesPerWeekNeeded;
  final String badgeLabel;
  final String detailLabel;

  const GoalPaceForecast({
    required this.status,
    required this.actualProgress,
    required this.expectedProgress,
    required this.deltaPercent,
    required this.daysRemaining,
    required this.remainingMilestones,
    this.milestonesPerWeekNeeded,
    required this.badgeLabel,
    required this.detailLabel,
  });

  @override
  List<Object?> get props => [
        status,
        actualProgress,
        expectedProgress,
        deltaPercent,
        daysRemaining,
        remainingMilestones,
        milestonesPerWeekNeeded,
        badgeLabel,
        detailLabel,
      ];
}

class Goal extends Equatable {
  final String id;
  final String title;
  final String? description;
  final GoalTimeframe timeframe; // weekly, monthly, or custom
  final DateTime targetDate;
  final String category;
  final Priority priority;
  final GoalStatus status;
  final int progressPercentage;
  final double currentValue;
  final double? targetValue;
  final String targetUnit;
  final List<String> checkInDates;
  final List<GoalMilestone> milestones;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Goal({
    required this.id,
    required this.title,
    this.description,
    required this.timeframe,
    required this.targetDate,
    this.category = 'Personal Growth',
    this.priority = Priority.medium,
    this.status = GoalStatus.active,
    this.progressPercentage = 0,
    this.currentValue = 0,
    this.targetValue,
    this.targetUnit = '',
    this.checkInDates = const [],
    this.milestones = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  bool get hasNumericTarget => targetValue != null && targetValue! > 0;

  int get totalSpanDays {
    final start = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final end = DateTime(targetDate.year, targetDate.month, targetDate.day);
    final diff = end.difference(start).inDays;
    return diff < 1 ? 1 : diff;
  }

  int calculateEffectiveProgress() {
    if (status == GoalStatus.completed) return 100;
    if (milestones.isNotEmpty) {
      final completed = milestones.where((m) => m.isCompleted).length;
      return ((completed / milestones.length) * 100).round().clamp(0, 100);
    }
    if (hasNumericTarget) {
      return ((currentValue / targetValue!) * 100).round().clamp(0, 100);
    }
    return progressPercentage.clamp(0, 100);
  }

  GoalPaceForecast computePaceForecast({
    DateTime? referenceDate,
    int? overrideActualProgress,
  }) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final target = DateTime(targetDate.year, targetDate.month, targetDate.day);

    final actual = (overrideActualProgress ?? calculateEffectiveProgress()).clamp(0, 100);
    final remainingMilestones =
        milestones.where((m) => !m.isCompleted).length;
    final daysRemaining = target.difference(today).inDays;

    if (status == GoalStatus.completed || actual >= 100) {
      return GoalPaceForecast(
        status: GoalPaceStatus.completed,
        actualProgress: actual,
        expectedProgress: 100,
        deltaPercent: 0,
        daysRemaining: daysRemaining,
        remainingMilestones: 0,
        badgeLabel: 'Completed',
        detailLabel: 'Goal reached 100%',
      );
    }

    if (daysRemaining < 0) {
      final overdueDays = -daysRemaining;
      return GoalPaceForecast(
        status: GoalPaceStatus.overdue,
        actualProgress: actual,
        expectedProgress: 100,
        deltaPercent: actual - 100,
        daysRemaining: daysRemaining,
        remainingMilestones: remainingMilestones,
        badgeLabel: 'Overdue ${overdueDays}d',
        detailLabel: remainingMilestones > 0
            ? '$remainingMilestones milestone${remainingMilestones == 1 ? '' : 's'} remaining past deadline'
            : '${100 - actual}% remaining past deadline',
      );
    }

    final totalSpanDays = target.difference(start).inDays;
    final elapsedDays = today.difference(start).inDays;
    final expected = totalSpanDays <= 0
        ? (daysRemaining == 0 ? 100 : 0)
        : ((elapsedDays.clamp(0, totalSpanDays) / totalSpanDays) * 100).round();
    final delta = actual - expected;

    double? ratePerWeek;
    if (remainingMilestones > 0) {
      final effectiveDays = daysRemaining <= 0 ? 1 : daysRemaining;
      ratePerWeek = (remainingMilestones * 7) / effectiveDays;
    }

    final GoalPaceStatus paceStatus;
    final String badgeLabel;
    if (delta >= 10) {
      paceStatus = GoalPaceStatus.ahead;
      badgeLabel = 'Ahead +$delta%';
    } else if (delta <= -12) {
      paceStatus = GoalPaceStatus.behind;
      if (ratePerWeek != null) {
        final formattedRate = ratePerWeek >= 10
            ? ratePerWeek.round().toString()
            : ratePerWeek.toStringAsFixed(1);
        badgeLabel = 'Needs $formattedRate/wk';
      } else {
        badgeLabel = 'Behind ${delta.abs()}%';
      }
    } else {
      paceStatus = GoalPaceStatus.onTrack;
      badgeLabel = 'On Track';
    }

    final String detailLabel;
    if (daysRemaining == 0) {
      detailLabel = 'Due today • Expected $expected% vs $actual% done';
    } else if (ratePerWeek != null) {
      final formattedRate = ratePerWeek >= 10
          ? ratePerWeek.round().toString()
          : ratePerWeek.toStringAsFixed(1);
      detailLabel =
          '${daysRemaining}d left • $remainingMilestones left ($formattedRate milestones/wk)';
    } else {
      detailLabel =
          '${daysRemaining}d left • Expected $expected% by now';
    }

    return GoalPaceForecast(
      status: paceStatus,
      actualProgress: actual,
      expectedProgress: expected,
      deltaPercent: delta,
      daysRemaining: daysRemaining,
      remainingMilestones: remainingMilestones,
      milestonesPerWeekNeeded: ratePerWeek,
      badgeLabel: badgeLabel,
      detailLabel: detailLabel,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'timeframe': timeframe.name,
      'target_date': targetDate.toIso8601String(),
      'category': category,
      'priority': priority.name,
      'status': status.name,
      'progress_percentage': calculateEffectiveProgress(),
      'current_value': currentValue,
      'target_value': targetValue,
      'target_unit': targetUnit,
      'check_in_dates': checkInDates,
      'milestones': milestones.map((m) => m.toMap()).toList(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Goal.fromMap(Map<String, dynamic> map) {
    return Goal(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Goal',
      description: map['description']?.toString(),
      timeframe: GoalTimeframe.fromString(map['timeframe']?.toString()),
      targetDate: DateTime.tryParse(map['target_date']?.toString() ?? '') ?? DateTime.now(),
      category: map['category']?.toString() ?? 'Personal Growth',
      priority: Priority.fromString(map['priority']?.toString()),
      status: GoalStatus.fromString(map['status']?.toString()),
      progressPercentage: (map['progress_percentage'] as num?)?.toInt() ?? 0,
      currentValue: (map['current_value'] as num?)?.toDouble() ?? 0,
      targetValue: (map['target_value'] as num?)?.toDouble(),
      targetUnit: map['target_unit']?.toString() ?? '',
      checkInDates: (map['check_in_dates'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
      milestones: (map['milestones'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((m) => GoalMilestone.fromMap(Map<String, dynamic>.from(m)))
              .toList() ??
          [],
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(map['updated_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  Goal copyWith({
    String? title,
    String? description,
    GoalTimeframe? timeframe,
    DateTime? targetDate,
    String? category,
    Priority? priority,
    GoalStatus? status,
    int? progressPercentage,
    double? currentValue,
    double? targetValue,
    bool clearTargetValue = false,
    String? targetUnit,
    List<String>? checkInDates,
    List<GoalMilestone>? milestones,
    DateTime? updatedAt,
  }) {
    return Goal(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      timeframe: timeframe ?? this.timeframe,
      targetDate: targetDate ?? this.targetDate,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      progressPercentage: progressPercentage ?? this.progressPercentage,
      currentValue: currentValue ?? this.currentValue,
      targetValue: clearTargetValue ? null : (targetValue ?? this.targetValue),
      targetUnit: targetUnit ?? this.targetUnit,
      checkInDates: checkInDates ?? this.checkInDates,
      milestones: milestones ?? this.milestones,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        timeframe,
        targetDate,
        category,
        priority,
        status,
        progressPercentage,
        currentValue,
        targetValue,
        targetUnit,
        checkInDates,
        milestones,
      ];
}
