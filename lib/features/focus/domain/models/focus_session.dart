import 'package:equatable/equatable.dart';

/// Supported top-level Focus Modes in the Focus Centre
enum FocusMode {
  pomodoro,
  customOwn;

  String get displayName {
    switch (this) {
      case FocusMode.pomodoro:
        return 'Pomodoro';
      case FocusMode.customOwn:
        return 'Focus On My Own';
    }
  }

  static FocusMode fromString(String? val) {
    return FocusMode.values.firstWhere(
      (e) => e.name == val,
      orElse: () => FocusMode.pomodoro,
    );
  }
}

/// Sub-styles for how the timer operates
enum FocusSubMode {
  pomodoroCycle,
  customCountdown,
  openFlowStopwatch;

  String get displayName {
    switch (this) {
      case FocusSubMode.pomodoroCycle:
        return 'Pomodoro Cycle';
      case FocusSubMode.customCountdown:
        return 'Custom Timer';
      case FocusSubMode.openFlowStopwatch:
        return 'Open Flow';
    }
  }

  static FocusSubMode fromString(String? val) {
    return FocusSubMode.values.firstWhere(
      (e) => e.name == val,
      orElse: () => FocusSubMode.pomodoroCycle,
    );
  }
}

/// Curated user intent categories for focus tagging
class FocusCategory {
  static const List<String> presets = [
    'Deep Work',
    'Coding',
    'Study',
    'Reading',
    'Creative',
    'Strategy',
  ];
}

/// Gamified Achievement Tag unlocked upon completing a focus session
class FocusAchievementTag extends Equatable {
  final String id;
  final String name;
  final String description;
  final String rarity; // 'Common', 'Rare', 'Epic', 'Mythic'
  final String iconName;
  final int bonusXp;
  final int accentColorHex;

  const FocusAchievementTag({
    required this.id,
    required this.name,
    required this.description,
    required this.rarity,
    required this.iconName,
    required this.bonusXp,
    required this.accentColorHex,
  });

  static const List<FocusAchievementTag> catalog = [
    FocusAchievementTag(
      id: 'ultra_deep_diver',
      name: 'Ultra Deep Diver',
      description: 'Focused continuously for 90+ minutes in one session.',
      rarity: 'Mythic',
      iconName: 'diamond',
      bonusXp: 150,
      accentColorHex: 0xFFE5B84B,
    ),
    FocusAchievementTag(
      id: 'flow_sovereign',
      name: 'Flow Sovereign',
      description: 'Maintained unbroken concentration for 60+ minutes.',
      rarity: 'Epic',
      iconName: 'workspace_premium',
      bonusXp: 100,
      accentColorHex: 0xFFD4A253,
    ),
    FocusAchievementTag(
      id: 'multi_cycle_champion',
      name: 'Cycle Architect',
      description: 'Conquered 2 or more consecutive Pomodoro rounds.',
      rarity: 'Epic',
      iconName: 'bolt',
      bonusXp: 90,
      accentColorHex: 0xFF8EAA97,
    ),
    FocusAchievementTag(
      id: 'dawn_monk',
      name: 'Dawn Monk',
      description: 'Completed a disciplined focus session before 9:00 AM.',
      rarity: 'Rare',
      iconName: 'wb_twilight',
      bonusXp: 65,
      accentColorHex: 0xFFE69D45,
    ),
    FocusAchievementTag(
      id: 'midnight_architect',
      name: 'Midnight Architect',
      description: 'Delivered deep focus past 9:00 PM in quiet hours.',
      rarity: 'Rare',
      iconName: 'nights_stay',
      bonusXp: 65,
      accentColorHex: 0xFF9C8CE0,
    ),
    FocusAchievementTag(
      id: 'iron_will',
      name: 'Iron Will',
      description: 'Completed a 30–59 minute solo focus commitment.',
      rarity: 'Rare',
      iconName: 'shield',
      bonusXp: 60,
      accentColorHex: 0xFF6B9E7B,
    ),
    FocusAchievementTag(
      id: 'pomodoro_striker',
      name: 'Pomodoro Striker',
      description: 'Executed a clean Pomodoro focus sprint to zero.',
      rarity: 'Common',
      iconName: 'timer',
      bonusXp: 45,
      accentColorHex: 0xFF8EAA97,
    ),
    FocusAchievementTag(
      id: 'streak_keeper',
      name: 'Momentum Weaver',
      description: 'Stacked multiple focus sessions in the same day.',
      rarity: 'Rare',
      iconName: 'local_fire_department',
      bonusXp: 50,
      accentColorHex: 0xFFEB7D3C,
    ),
    FocusAchievementTag(
      id: 'spark_igniter',
      name: 'Spark Igniter',
      description: 'Activated self-paced focus momentum cleanly.',
      rarity: 'Common',
      iconName: 'auto_awesome',
      bonusXp: 25,
      accentColorHex: 0xFF7CA5B8,
    ),
  ];

  static FocusAchievementTag byId(String id) {
    return catalog.firstWhere(
      (t) => t.id == id,
      orElse: () => catalog.last,
    );
  }

  @override
  List<Object?> get props => [id, name, rarity, bonusXp];
}

/// Persisted Focus Session record synced locally (Hive) and to Supabase
class FocusSession extends Equatable {
  final String id;
  final FocusMode mode;
  final FocusSubMode subMode;
  final String focusCategory;
  final String taskTitle;
  final String? connectedTaskId;
  final int plannedDurationSeconds;
  final int actualDurationSeconds;
  final int pomodoroRoundsCompleted;
  final String achievedTagId;
  final String achievedTagName;
  final int xpEarned;
  final String sessionDate; // YYYY-MM-DD
  final DateTime startedAt;
  final DateTime completedAt;
  final bool isCompleted;
  final String? focusQuality; // 'locked_in' | 'steady' | 'distracted'

  const FocusSession({
    required this.id,
    required this.mode,
    required this.subMode,
    this.focusCategory = 'Deep Work',
    required this.taskTitle,
    this.connectedTaskId,
    required this.plannedDurationSeconds,
    required this.actualDurationSeconds,
    this.pomodoroRoundsCompleted = 1,
    required this.achievedTagId,
    required this.achievedTagName,
    required this.xpEarned,
    required this.sessionDate,
    required this.startedAt,
    required this.completedAt,
    this.isCompleted = true,
    this.focusQuality,
  });

  FocusSession copyWith({String? focusQuality}) {
    return FocusSession(
      id: id,
      mode: mode,
      subMode: subMode,
      focusCategory: focusCategory,
      taskTitle: taskTitle,
      connectedTaskId: connectedTaskId,
      plannedDurationSeconds: plannedDurationSeconds,
      actualDurationSeconds: actualDurationSeconds,
      pomodoroRoundsCompleted: pomodoroRoundsCompleted,
      achievedTagId: achievedTagId,
      achievedTagName: achievedTagName,
      xpEarned: xpEarned,
      sessionDate: sessionDate,
      startedAt: startedAt,
      completedAt: completedAt,
      isCompleted: isCompleted,
      focusQuality: focusQuality ?? this.focusQuality,
    );
  }

  int get focusedMinutes => (actualDurationSeconds / 60).round();
  double get exactMinutes => actualDurationSeconds / 60.0;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'mode': mode.name,
      'sub_mode': subMode.name,
      'focus_category': focusCategory,
      'task_title': taskTitle,
      'connected_task_id': connectedTaskId,
      'planned_duration_seconds': plannedDurationSeconds,
      'actual_duration_seconds': actualDurationSeconds,
      'pomodoro_rounds_completed': pomodoroRoundsCompleted,
      'achieved_tag_id': achievedTagId,
      'achieved_tag_name': achievedTagName,
      'xp_earned': xpEarned,
      'session_date': sessionDate,
      'started_at': startedAt.toIso8601String(),
      'completed_at': completedAt.toIso8601String(),
      'is_completed': isCompleted,
      if (focusQuality != null) 'focus_quality': focusQuality,
    };
  }

  factory FocusSession.fromMap(Map<String, dynamic> map) {
    final started = map['started_at'] != null
        ? DateTime.tryParse(map['started_at'].toString()) ?? DateTime.now()
        : DateTime.now();
    final completed = map['completed_at'] != null
        ? DateTime.tryParse(map['completed_at'].toString()) ?? started
        : started;

    return FocusSession(
      id: map['id']?.toString() ?? '',
      mode: FocusMode.fromString(map['mode']?.toString()),
      subMode: FocusSubMode.fromString(map['sub_mode']?.toString()),
      focusCategory: map['focus_category']?.toString() ?? 'Deep Work',
      taskTitle: map['task_title']?.toString() ?? 'Focused Work Block',
      connectedTaskId: map['connected_task_id']?.toString(),
      plannedDurationSeconds: (map['planned_duration_seconds'] as num?)?.toInt() ?? 1500,
      actualDurationSeconds: (map['actual_duration_seconds'] as num?)?.toInt() ?? 1500,
      pomodoroRoundsCompleted: (map['pomodoro_rounds_completed'] as num?)?.toInt() ?? 1,
      achievedTagId: map['achieved_tag_id']?.toString() ?? 'spark_igniter',
      achievedTagName: map['achieved_tag_name']?.toString() ?? 'Spark Igniter',
      xpEarned: (map['xp_earned'] as num?)?.toInt() ?? 25,
      sessionDate: map['session_date']?.toString() ??
          '${completed.year.toString().padLeft(4, '0')}-${completed.month.toString().padLeft(2, '0')}-${completed.day.toString().padLeft(2, '0')}',
      startedAt: started,
      completedAt: completed,
      isCompleted: map['is_completed'] != false,
      focusQuality: map['focus_quality']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
        id,
        mode,
        subMode,
        focusCategory,
        taskTitle,
        actualDurationSeconds,
        pomodoroRoundsCompleted,
        achievedTagId,
        xpEarned,
        sessionDate,
        completedAt,
      ];
}

/// Represents user's progressive Focus Mastery Level
class FocusRankProfile extends Equatable {
  final int level;
  final String rankTitle;
  final String? nextRankTitle;
  final int totalXp;
  final int currentLevelFloorXp;
  final int nextLevelCeilingXp;

  const FocusRankProfile({
    required this.level,
    required this.rankTitle,
    this.nextRankTitle,
    required this.totalXp,
    required this.currentLevelFloorXp,
    required this.nextLevelCeilingXp,
  });

  double get progressToNextLevel {
    if (nextRankTitle == null) return 1.0;
    final span = nextLevelCeilingXp - currentLevelFloorXp;
    if (span <= 0) return 1.0;
    return ((totalXp - currentLevelFloorXp) / span).clamp(0.0, 1.0);
  }

  int get xpRemainingForNext =>
      nextRankTitle == null ? 0 : (nextLevelCeilingXp - totalXp).clamp(0, nextLevelCeilingXp);

  @override
  List<Object?> get props => [level, rankTitle, totalXp, nextLevelCeilingXp];
}

/// Deterministic End-of-Day, Week, and Month Focus Telemetry
class FocusPeriodBucket extends Equatable {
  final int totalSeconds;
  final int sessionCount;
  final int pomodoroCount;
  final int customOwnCount;
  final int totalXp;
  final List<String> earnedTags;

  const FocusPeriodBucket({
    required this.totalSeconds,
    required this.sessionCount,
    required this.pomodoroCount,
    required this.customOwnCount,
    required this.totalXp,
    required this.earnedTags,
  });

  int get totalMinutes => (totalSeconds / 60).round();
  double get totalHours => totalSeconds / 3600.0;

  String get formattedDuration {
    final mins = totalMinutes;
    if (mins < 60) return '${mins}m';
    final h = mins ~/ 60;
    final m = mins % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  String get spokenDuration {
    final mins = totalMinutes;
    if (mins == 0) return '0 minutes';
    if (mins < 60) return '$mins minutes';
    final h = mins ~/ 60;
    final m = mins % 60;
    final hLabel = h == 1 ? '1 hour' : '$h hours';
    if (m == 0) return hLabel;
    return '$hLabel and $m minutes';
  }

  @override
  List<Object?> get props => [
        totalSeconds,
        sessionCount,
        pomodoroCount,
        customOwnCount,
        totalXp,
        earnedTags,
      ];
}

class FocusStatsSummary extends Equatable {
  final FocusPeriodBucket today;
  final FocusPeriodBucket thisWeek;
  final FocusPeriodBucket thisMonth;
  final FocusPeriodBucket allTime;
  final FocusRankProfile rankProfile;
  final int currentDayStreak;
  final Map<int, int> weekdayMinutes; // 1 = Mon .. 7 = Sun for current week
  final Map<String, int> categoryMinutesThisMonth;
  final Map<String, int> tagUnlockCounts; // achievedTagId -> count
  final String? topFocusCategory;

  const FocusStatsSummary({
    required this.today,
    required this.thisWeek,
    required this.thisMonth,
    required this.allTime,
    required this.rankProfile,
    required this.currentDayStreak,
    required this.weekdayMinutes,
    required this.categoryMinutesThisMonth,
    required this.tagUnlockCounts,
    this.topFocusCategory,
  });

  @override
  List<Object?> get props => [
        today,
        thisWeek,
        thisMonth,
        allTime,
        rankProfile,
        currentDayStreak,
        weekdayMinutes,
        tagUnlockCounts,
      ];
}
