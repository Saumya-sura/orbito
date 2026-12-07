import 'package:intl/intl.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../planner/domain/models/task_item.dart';
import '../models/focus_session.dart';

class FocusComboInfo {
  final double multiplier;
  final String label;

  const FocusComboInfo({required this.multiplier, required this.label});
}

class FocusBossQuest {
  final String id;
  final String title;
  final String subtitle;
  final int currentProgress;
  final int targetProgress;
  final int rewardXp;
  final String rewardTag;

  const FocusBossQuest({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.currentProgress,
    required this.targetProgress,
    required this.rewardXp,
    required this.rewardTag,
  });

  bool get isCompleted => currentProgress >= targetProgress;
  double get fraction => targetProgress <= 0 ? 0.0 : (currentProgress / targetProgress).clamp(0.0, 1.0);
}

class FocusGamificationEvaluation {
  final FocusAchievementTag primaryTag;
  final int xpEarned;
  final double comboMultiplier;
  final String comboLabel;
  final String completionRhyme;

  const FocusGamificationEvaluation({
    required this.primaryTag,
    required this.xpEarned,
    this.comboMultiplier = 1.0,
    this.comboLabel = '1.0× Standard',
    required this.completionRhyme,
  });
}

class FocusGamificationEngine {
  static const List<({int level, String title, int minXp})> _tiers = [
    (level: 1, title: 'Focus Initiate', minXp: 0),
    (level: 2, title: 'Calm Apprentice', minXp: 200),
    (level: 3, title: 'Deep Thinker', minXp: 500),
    (level: 4, title: 'Monk Mode', minXp: 1000),
    (level: 5, title: 'Flow Architect', minXp: 2000),
    (level: 6, title: 'Grandmaster Sovereign', minXp: 3500),
  ];

  /// Computes level and rank progress from lifetime earned XP
  static FocusRankProfile computeRankProfile(int totalXp) {
    var current = _tiers.first;
    ({int level, String title, int minXp})? nextTier;

    for (int i = 0; i < _tiers.length; i++) {
      if (totalXp >= _tiers[i].minXp) {
        current = _tiers[i];
        nextTier = i + 1 < _tiers.length ? _tiers[i + 1] : null;
      } else {
        break;
      }
    }

    return FocusRankProfile(
      level: current.level,
      rankTitle: current.title,
      nextRankTitle: nextTier?.title,
      totalXp: totalXp,
      currentLevelFloorXp: current.minXp,
      nextLevelCeilingXp: nextTier?.minXp ?? current.minXp,
    );
  }

  /// Evaluates active Combo Multiplier from daily sessions & multi-day streak
  static FocusComboInfo computeComboMultiplier({
    required int priorSessionsToday,
    int currentDayStreak = 0,
  }) {
    double mult = 1.0;
    if (priorSessionsToday >= 2) {
      mult += 0.5;
    } else if (priorSessionsToday == 1) {
      mult += 0.25;
    }

    if (currentDayStreak >= 7) {
      mult += 0.5;
    } else if (currentDayStreak >= 3) {
      mult += 0.25;
    }

    mult = mult.clamp(1.0, 2.0);
    final label = mult > 1.0
        ? '${mult.toStringAsFixed(mult % 1 == 0 ? 1 : 2)}× FOCUS COMBO'
        : '1.0× Base XP';
    return FocusComboInfo(multiplier: mult, label: label);
  }

  /// Generates weekly Boss Quests computed from current week's verified sessions
  static List<FocusBossQuest> computeWeeklyBossQuests({
    required List<FocusSession> sessions,
    int weeklyQuotaMinutes = 600,
    DateTime? referenceTime,
  }) {
    final now = referenceTime ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 6));

    int weekMinutes = 0;
    int weekSessions = 0;
    int weekPomodoros = 0;
    int weekSolo = 0;
    int sixtyPlusBlocks = 0;

    for (final s in sessions.where((e) => e.isCompleted)) {
      final parsedDate = DateTime.tryParse(s.sessionDate) ??
          DateTime(s.completedAt.year, s.completedAt.month, s.completedAt.day);
      final dayOnly = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
      if (!dayOnly.isBefore(weekStart) && !dayOnly.isAfter(weekEnd)) {
        weekMinutes += s.focusedMinutes;
        weekSessions++;
        if (s.mode == FocusMode.pomodoro) {
          weekPomodoros++;
        } else {
          weekSolo++;
        }
        if (s.focusedMinutes >= 60) {
          sixtyPlusBlocks++;
        }
      }
    }

    final dualModeProgress = (weekPomodoros.clamp(0, 3)) + (weekSolo.clamp(0, 2));

    return [
      FocusBossQuest(
        id: 'quest_weekly_tithe',
        title: 'Weekly Focus Quota',
        subtitle: 'Accumulate $weeklyQuotaMinutes focused minutes this week',
        currentProgress: weekMinutes.clamp(0, weeklyQuotaMinutes),
        targetProgress: weeklyQuotaMinutes,
        rewardXp: 300,
        rewardTag: 'Quota Sovereign',
      ),
      FocusBossQuest(
        id: 'quest_five_sprints',
        title: 'Five-Sprint Barrage',
        subtitle: 'Finish 5 deep focus sessions within this week',
        currentProgress: weekSessions.clamp(0, 5),
        targetProgress: 5,
        rewardXp: 150,
        rewardTag: 'Blitz Strategist',
      ),
      FocusBossQuest(
        id: 'quest_monolith_hour',
        title: 'Monolith Anchor',
        subtitle: 'Complete an uninterrupted 60+ min session',
        currentProgress: sixtyPlusBlocks.clamp(0, 1),
        targetProgress: 1,
        rewardXp: 200,
        rewardTag: 'Deep Anchor',
      ),
      FocusBossQuest(
        id: 'quest_dual_mastery',
        title: 'Dual-Mode Polymath',
        subtitle: 'Complete 3 Pomodoro & 2 Solo blocks this week',
        currentProgress: dualModeProgress.clamp(0, 5),
        targetProgress: 5,
        rewardXp: 180,
        rewardTag: 'Hybrid Architect',
      ),
    ];
  }

  /// Evaluates a concluded focus session and assigns an achievement tag, XP combo, and rhythmic completion rhyme
  static FocusGamificationEvaluation evaluateSession({
    required FocusMode mode,
    required int durationSeconds,
    required int pomodoroRounds,
    required DateTime completedAt,
    required int priorSessionsToday,
    int currentDayStreak = 0,
    FocusRhymeStyle rhymeStyle = FocusRhymeStyle.executive,
    String? customVerse,
  }) {
    final mins = durationSeconds / 60.0;
    final tag = _selectBestTag(
      mode: mode,
      minutes: mins,
      pomodoroRounds: pomodoroRounds,
      completedAt: completedAt,
      priorSessionsToday: priorSessionsToday,
    );

    final combo = computeComboMultiplier(
      priorSessionsToday: priorSessionsToday,
      currentDayStreak: currentDayStreak,
    );

    // Base XP: 1.5 XP per focused minute + Tag Bonus XP, scaled by active Focus Combo
    final baseXp = durationSeconds < 10 ? 5 : (mins * 1.5).round().clamp(10, 240);
    final preComboXp = baseXp + tag.bonusXp;
    final totalXp = (preComboXp * combo.multiplier).round();

    final rhyme = buildCompletionRhyme(
      mode: mode,
      tag: tag,
      focusedMinutes: mins.round().clamp(1, 999),
      xpEarned: totalXp,
      rhymeStyle: rhymeStyle,
      customVerse: customVerse,
    );

    return FocusGamificationEvaluation(
      primaryTag: tag,
      xpEarned: totalXp,
      comboMultiplier: combo.multiplier,
      comboLabel: combo.label,
      completionRhyme: rhyme,
    );
  }

  static FocusAchievementTag _selectBestTag({
    required FocusMode mode,
    required double minutes,
    required int pomodoroRounds,
    required DateTime completedAt,
    required int priorSessionsToday,
  }) {
    if (minutes >= 90) {
      return FocusAchievementTag.byId('ultra_deep_diver');
    }
    if (mode == FocusMode.pomodoro && pomodoroRounds >= 2) {
      return FocusAchievementTag.byId('multi_cycle_champion');
    }
    if (minutes >= 60) {
      return FocusAchievementTag.byId('flow_sovereign');
    }
    if (completedAt.hour < 9 && minutes >= 15) {
      return FocusAchievementTag.byId('dawn_monk');
    }
    if (completedAt.hour >= 21 && minutes >= 15) {
      return FocusAchievementTag.byId('midnight_architect');
    }
    if (priorSessionsToday >= 2 && minutes >= 10) {
      return FocusAchievementTag.byId('streak_keeper');
    }
    if (mode == FocusMode.pomodoro) {
      return FocusAchievementTag.byId('pomodoro_striker');
    }
    if (minutes >= 30) {
      return FocusAchievementTag.byId('iron_will');
    }
    return FocusAchievementTag.byId('spark_igniter');
  }

  /// Generates an unmistakable rhythmic spoken rhyme for the persistent completion notification
  static String buildCompletionRhyme({
    required FocusMode mode,
    required FocusAchievementTag tag,
    required int focusedMinutes,
    required int xpEarned,
    FocusRhymeStyle rhymeStyle = FocusRhymeStyle.executive,
    String? customVerse,
  }) {
    if (rhymeStyle == FocusRhymeStyle.custom &&
        customVerse != null &&
        customVerse.trim().isNotEmpty) {
      return '${customVerse.trim()} — ${tag.name} unlocked (+$xpEarned XP). Tap to turn off alarm.';
    }

    if (rhymeStyle == FocusRhymeStyle.poetic) {
      return 'Quiet hours softly close, from stillness deeper wisdom grows. '
          'Your ${tag.name} crest is forged in gold, with $xpEarned points proudly scrolled—'
          'tap to hush this gentle bell, and carry forth what you did well.';
    }

    if (rhymeStyle == FocusRhymeStyle.zenChimeOnly) {
      return 'Silent Sanctuary Chimes Active • $focusedMinutes min focused • '
          '${tag.name} (+$xpEarned XP) unlocked. Tap to turn off chime.';
    }

    if (mode == FocusMode.pomodoro) {
      return 'Timer down to zero, focus held the line! '
          'Pomodoro finished, every minute fine. '
          'You claimed the ${tag.name} tag and gained $xpEarned score—'
          'tap to stop this chime, then step toward one more!';
    }
    return 'Clock hit zero, calm and crystal clear! '
        '$focusedMinutes deep minutes conquered right in here. '
        'The ${tag.name} tag now shines upon your name—'
        'tap to silence me, and own your focus game!';
  }
}

class FocusTaskCategoryStat {
  final String category;
  final int minutes;
  final int sessions;
  final double share;

  const FocusTaskCategoryStat({
    required this.category,
    required this.minutes,
    required this.sessions,
    required this.share,
  });
}

class FocusCalendarDay {
  final DateTime date;
  final int focusMinutes;
  final int sessionCount;
  final int xpEarned;
  final int tasksCompleted;
  final int tasksPlanned;
  final Map<String, int> categoryMinutes;

  const FocusCalendarDay({
    required this.date,
    required this.focusMinutes,
    required this.sessionCount,
    required this.xpEarned,
    required this.tasksCompleted,
    required this.tasksPlanned,
    required this.categoryMinutes,
  });

  String? get topCategory {
    if (categoryMinutes.isEmpty) return null;
    final sorted = categoryMinutes.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }
}

class FocusTaskPeriodSummary {
  final bool isWeekly;
  final DateTime periodStart;
  final DateTime periodEnd;
  final String rangeLabel;
  final int totalFocusMinutes;
  final int totalFocusSeconds;
  final int sessionCount;
  final int pomodoroCount;
  final int customOwnCount;
  final int totalXp;
  final int activeFocusDays;
  final int avgFocusMinutesPerActiveDay;
  final String? topCategory;
  final int topCategoryMinutes;
  final List<FocusTaskCategoryStat> categoryBreakdown;
  final DateTime? peakDay;
  final int peakDayMinutes;
  final int tasksPlanned;
  final int tasksCompleted;
  final double taskCompletionRate;
  final Map<DateTime, int> dailyFocusMinutes;
  final int lockedInCount;
  final int steadyCount;
  final int distractedCount;

  const FocusTaskPeriodSummary({
    required this.isWeekly,
    required this.periodStart,
    required this.periodEnd,
    required this.rangeLabel,
    required this.totalFocusMinutes,
    required this.totalFocusSeconds,
    required this.sessionCount,
    required this.pomodoroCount,
    required this.customOwnCount,
    required this.totalXp,
    required this.activeFocusDays,
    required this.avgFocusMinutesPerActiveDay,
    this.topCategory,
    required this.topCategoryMinutes,
    required this.categoryBreakdown,
    this.peakDay,
    required this.peakDayMinutes,
    required this.tasksPlanned,
    required this.tasksCompleted,
    required this.taskCompletionRate,
    required this.dailyFocusMinutes,
    this.lockedInCount = 0,
    this.steadyCount = 0,
    this.distractedCount = 0,
  });

  int get ratedQualityCount => lockedInCount + steadyCount + distractedCount;

  double get deepFlowRate =>
      ratedQualityCount == 0 ? 0.0 : lockedInCount / ratedQualityCount;

  String get formattedDuration {
    final hours = totalFocusMinutes ~/ 60;
    final mins = totalFocusMinutes % 60;
    if (hours > 0) return '${hours}h ${mins}m';
    if (totalFocusMinutes > 0) return '${totalFocusMinutes}m';
    if (totalFocusSeconds > 0) return '${totalFocusSeconds}s';
    return '0m';
  }
}

class FocusAnalyticsEngine {
  /// Aggregates End-of-Day, Current Week (Mon-Sun), Current Month, and Lifetime Focus metrics
  static FocusStatsSummary summarize({
    required List<FocusSession> sessions,
    DateTime? referenceTime,
  }) {
    final now = referenceTime ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayStr = DateFormat('yyyy-MM-dd').format(today);

    // Current week start (Monday 00:00)
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 6));

    // Current month start
    final monthStart = DateTime(now.year, now.month, 1);
    final nextMonthStart = now.month == 12
        ? DateTime(now.year + 1, 1, 1)
        : DateTime(now.year, now.month + 1, 1);

    final completed = sessions.where((s) => s.isCompleted).toList();

    final todayList = <FocusSession>[];
    final weekList = <FocusSession>[];
    final monthList = <FocusSession>[];

    final weekdayMinutes = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0};
    final categoryMinutesThisMonth = <String, int>{};
    final tagUnlockCounts = <String, int>{};
    final activeDates = <String>{};

    int lifetimeXp = 0;

    for (final s in completed) {
      lifetimeXp += s.xpEarned;
      tagUnlockCounts[s.achievedTagId] = (tagUnlockCounts[s.achievedTagId] ?? 0) + 1;
      activeDates.add(s.sessionDate);

      final parsedDate = DateTime.tryParse(s.sessionDate) ??
          DateTime(s.completedAt.year, s.completedAt.month, s.completedAt.day);
      final dayOnly = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);

      if (s.sessionDate == todayStr) {
        todayList.add(s);
      }

      if (!dayOnly.isBefore(weekStart) && !dayOnly.isAfter(weekEnd)) {
        weekList.add(s);
        final wd = dayOnly.weekday;
        weekdayMinutes[wd] = (weekdayMinutes[wd] ?? 0) + s.focusedMinutes;
      }

      if (!dayOnly.isBefore(monthStart) && dayOnly.isBefore(nextMonthStart)) {
        monthList.add(s);
        categoryMinutesThisMonth[s.focusCategory] =
            (categoryMinutesThisMonth[s.focusCategory] ?? 0) + s.focusedMinutes;
      }
    }

    // Calculate consecutive focus day streak ending today or yesterday
    int streak = 0;
    DateTime cursor = activeDates.contains(todayStr)
        ? today
        : today.subtract(const Duration(days: 1));
    while (activeDates.contains(DateFormat('yyyy-MM-dd').format(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    // Determine top focus category this month
    String? topCategory;
    int topCategoryMins = 0;
    categoryMinutesThisMonth.forEach((cat, mins) {
      if (mins > topCategoryMins) {
        topCategoryMins = mins;
        topCategory = cat;
      }
    });

    return FocusStatsSummary(
      today: _buildBucket(todayList),
      thisWeek: _buildBucket(weekList),
      thisMonth: _buildBucket(monthList),
      allTime: _buildBucket(completed),
      rankProfile: FocusGamificationEngine.computeRankProfile(lifetimeXp),
      currentDayStreak: streak,
      weekdayMinutes: weekdayMinutes,
      categoryMinutesThisMonth: categoryMinutesThisMonth,
      tagUnlockCounts: tagUnlockCounts,
      topFocusCategory: topCategory,
    );
  }

  static FocusPeriodBucket _buildBucket(List<FocusSession> list) {
    int totalSeconds = 0;
    int pomodoroCount = 0;
    int customOwnCount = 0;
    int totalXp = 0;
    final tags = <String>{};

    for (final s in list) {
      totalSeconds += s.actualDurationSeconds;
      if (s.mode == FocusMode.pomodoro) {
        pomodoroCount++;
      } else {
        customOwnCount++;
      }
      totalXp += s.xpEarned;
      tags.add(s.achievedTagName);
    }

    return FocusPeriodBucket(
      totalSeconds: totalSeconds,
      sessionCount: list.length,
      pomodoroCount: pomodoroCount,
      customOwnCount: customOwnCount,
      totalXp: totalXp,
      earnedTags: tags.toList(),
    );
  }

  /// Generates spoken telemetry summary for J.A.R.V.I.S. covering Day, Week, and Month
  static String buildJarvisFocusSummary({
    required String userName,
    required FocusStatsSummary summary,
    String periodQuery = 'all', // 'today', 'week', 'month', 'all'
  }) {
    final sb = StringBuffer();
    final rank = summary.rankProfile;

    if (periodQuery == 'today') {
      if (summary.today.sessionCount == 0) {
        sb.write('No completed focus blocks logged yet today, $userName. ');
        sb.write('Your weekly total sits at ${summary.thisWeek.spokenDuration}, and monthly focus stands at ${summary.thisMonth.spokenDuration}. ');
        sb.write('Say "Start Pomodoro" or "Focus on my own" to lock in your first tag today.');
      } else {
        sb.write('Today you have completed ${summary.today.sessionCount} focus session${summary.today.sessionCount == 1 ? "" : "s"}, totaling ${summary.today.spokenDuration}, $userName. ');
        sb.write('Tags earned today: ${summary.today.earnedTags.join(", ")}. ');
        sb.write('Across this week you stand at ${summary.thisWeek.spokenDuration}, and this month at ${summary.thisMonth.spokenDuration}.');
      }
      return sb.toString();
    }

    if (periodQuery == 'week') {
      sb.write('Weekly focus telemetry for $userName: ');
      sb.write('You focused for ${summary.thisWeek.spokenDuration} across ${summary.thisWeek.sessionCount} session${summary.thisWeek.sessionCount == 1 ? "" : "s"} ');
      sb.write('(${summary.thisWeek.pomodoroCount} Pomodoro and ${summary.thisWeek.customOwnCount} solo sessions). ');
      sb.write('Today contributes ${summary.today.spokenDuration}, and this month totals ${summary.thisMonth.spokenDuration}. ');
      sb.write('Current rank: Level ${rank.level} ${rank.rankTitle}.');
      return sb.toString();
    }

    if (periodQuery == 'month') {
      sb.write('Monthly focus report for $userName: ');
      sb.write('You have accumulated ${summary.thisMonth.spokenDuration} across ${summary.thisMonth.sessionCount} session${summary.thisMonth.sessionCount == 1 ? "" : "s"} this month. ');
      if (summary.topFocusCategory != null) {
        sb.write('Dominant focus domain: ${summary.topFocusCategory}. ');
      }
      sb.write('Today stands at ${summary.today.spokenDuration} and this week at ${summary.thisWeek.spokenDuration}. ');
      sb.write('You are ranked Level ${rank.level} ${rank.rankTitle} with ${rank.totalXp} XP and a ${summary.currentDayStreak}-day focus streak.');
      return sb.toString();
    }

    // Comprehensive 'all' report (Day + Week + Month + Rank)
    sb.write('Focus Centre telemetry for $userName: ');
    sb.write('Today you focused for ${summary.today.spokenDuration} (${summary.today.sessionCount} sessions). ');
    sb.write('This week totals ${summary.thisWeek.spokenDuration} across ${summary.thisWeek.sessionCount} sessions. ');
    sb.write('This month stands at ${summary.thisMonth.spokenDuration} across ${summary.thisMonth.sessionCount} sessions. ');
    sb.write('Mastery standing: Level ${rank.level} ${rank.rankTitle} with ${rank.totalXp} XP and ${summary.tagUnlockCounts.values.fold<int>(0, (a, b) => a + b)} total tags achieved.');
    return sb.toString();
  }

  static DateTime _sessionDay(FocusSession s) {
    final parsed = DateTime.tryParse(s.sessionDate) ??
        DateTime(s.completedAt.year, s.completedAt.month, s.completedAt.day);
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static FocusTaskPeriodSummary computePeriodSummary({
    required List<FocusSession> sessions,
    required List<TaskItem> tasks,
    required bool isWeekly,
    int periodOffset = 0,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final DateTime periodStart;
    final DateTime periodEnd;
    final String rangeLabel;
    if (isWeekly) {
      final currentWeekStart = today.subtract(Duration(days: today.weekday - 1));
      periodStart = currentWeekStart.add(Duration(days: periodOffset * 7));
      periodEnd = periodStart.add(const Duration(days: 6));
      final sameMonth = periodStart.month == periodEnd.month &&
          periodStart.year == periodEnd.year;
      rangeLabel = sameMonth
          ? '${DateFormat('MMM d').format(periodStart)} - ${DateFormat('d, yyyy').format(periodEnd)}'
          : '${DateFormat('MMM d').format(periodStart)} - ${DateFormat('MMM d, yyyy').format(periodEnd)}';
    } else {
      final targetMonth = DateTime(today.year, today.month + periodOffset, 1);
      periodStart = DateTime(targetMonth.year, targetMonth.month, 1);
      periodEnd = DateTime(targetMonth.year, targetMonth.month + 1, 0);
      rangeLabel = DateFormat('MMMM yyyy').format(periodStart);
    }

    int totalSeconds = 0;
    int sessionCount = 0;
    int pomodoroCount = 0;
    int customOwnCount = 0;
    int totalXp = 0;
    int lockedInCount = 0;
    int steadyCount = 0;
    int distractedCount = 0;

    final dailyMinutes = <DateTime, int>{};
    final catMinutes = <String, int>{};
    final catSessions = <String, int>{};

    for (final s in sessions) {
      if (!s.isCompleted) continue;
      final day = _sessionDay(s);
      if (day.isBefore(periodStart) || day.isAfter(periodEnd)) continue;

      sessionCount++;
      totalSeconds += s.actualDurationSeconds;
      if (s.mode == FocusMode.pomodoro) {
        pomodoroCount++;
      } else {
        customOwnCount++;
      }
      totalXp += s.xpEarned;
      switch (s.focusQuality) {
        case 'locked_in':
          lockedInCount++;
          break;
        case 'steady':
          steadyCount++;
          break;
        case 'distracted':
          distractedCount++;
          break;
      }

      final mins = s.actualDurationSeconds ~/ 60;
      dailyMinutes[day] = (dailyMinutes[day] ?? 0) + mins;
      final cat = s.focusCategory.trim().isEmpty ? 'General' : s.focusCategory;
      catMinutes[cat] = (catMinutes[cat] ?? 0) + mins;
      catSessions[cat] = (catSessions[cat] ?? 0) + 1;
    }

    int tasksPlanned = 0;
    int tasksCompleted = 0;
    for (final t in tasks) {
      final parsedPlan = DateTime.tryParse(t.plannedDate);
      final plannedDay = parsedPlan != null
          ? DateTime(parsedPlan.year, parsedPlan.month, parsedPlan.day)
          : null;
      final inPlannedRange = plannedDay != null &&
          !plannedDay.isBefore(periodStart) &&
          !plannedDay.isAfter(periodEnd);

      if (inPlannedRange) {
        tasksPlanned++;
        if (t.status == TaskStatus.completed) {
          tasksCompleted++;
        }
      } else if (t.status == TaskStatus.completed && t.completedAt != null) {
        final compDay = DateTime(
          t.completedAt!.year,
          t.completedAt!.month,
          t.completedAt!.day,
        );
        if (!compDay.isBefore(periodStart) && !compDay.isAfter(periodEnd)) {
          tasksCompleted++;
        }
      }
    }

    final totalMinutes = totalSeconds ~/ 60;
    final activeFocusDays = dailyMinutes.keys.length;
    final avgPerActiveDay =
        activeFocusDays == 0 ? 0 : (totalMinutes / activeFocusDays).round();

    DateTime? peakDay;
    int peakDayMinutes = 0;
    dailyMinutes.forEach((day, mins) {
      if (mins > peakDayMinutes ||
          (mins == peakDayMinutes &&
              (peakDay == null || day.isAfter(peakDay!)))) {
        peakDayMinutes = mins;
        peakDay = day;
      }
    });

    final totalCatMins =
        catMinutes.values.fold<int>(0, (sum, m) => sum + m);
    final catEntries = catMinutes.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final breakdown = catEntries.map((e) {
      final share = totalCatMins > 0 ? e.value / totalCatMins : 0.0;
      return FocusTaskCategoryStat(
        category: e.key,
        minutes: e.value,
        sessions: catSessions[e.key] ?? 0,
        share: share,
      );
    }).toList();

    final denom = tasksPlanned > 0 ? tasksPlanned : tasksCompleted;
    final taskRate =
        denom == 0 ? 0.0 : (tasksCompleted / denom).clamp(0.0, 1.0);

    return FocusTaskPeriodSummary(
      isWeekly: isWeekly,
      periodStart: periodStart,
      periodEnd: periodEnd,
      rangeLabel: rangeLabel,
      totalFocusMinutes: totalMinutes,
      totalFocusSeconds: totalSeconds,
      sessionCount: sessionCount,
      pomodoroCount: pomodoroCount,
      customOwnCount: customOwnCount,
      totalXp: totalXp,
      activeFocusDays: activeFocusDays,
      avgFocusMinutesPerActiveDay: avgPerActiveDay,
      topCategory: breakdown.isEmpty ? null : breakdown.first.category,
      topCategoryMinutes: breakdown.isEmpty ? 0 : breakdown.first.minutes,
      categoryBreakdown: breakdown,
      peakDay: peakDay,
      peakDayMinutes: peakDayMinutes,
      tasksPlanned: tasksPlanned,
      tasksCompleted: tasksCompleted,
      taskCompletionRate: taskRate,
      dailyFocusMinutes: dailyMinutes,
      lockedInCount: lockedInCount,
      steadyCount: steadyCount,
      distractedCount: distractedCount,
    );
  }

  static List<FocusCalendarDay> getMonthlyFocusHeatmap({
    required List<FocusSession> sessions,
    required List<TaskItem> tasks,
    required int year,
    required int month,
  }) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final focusSecMap = <int, int>{};
    final sessionCountMap = <int, int>{};
    final xpMap = <int, int>{};
    final catMap = <int, Map<String, int>>{};
    final taskDoneMap = <int, int>{};
    final taskPlanMap = <int, int>{};

    for (final s in sessions) {
      if (!s.isCompleted) continue;
      final d = _sessionDay(s);
      if (d.year != year || d.month != month) continue;
      focusSecMap[d.day] = (focusSecMap[d.day] ?? 0) + s.actualDurationSeconds;
      sessionCountMap[d.day] = (sessionCountMap[d.day] ?? 0) + 1;
      xpMap[d.day] = (xpMap[d.day] ?? 0) + s.xpEarned;
      final cat = s.focusCategory.trim().isEmpty ? 'General' : s.focusCategory;
      final dayCats = catMap.putIfAbsent(d.day, () => {});
      dayCats[cat] = (dayCats[cat] ?? 0) + (s.actualDurationSeconds ~/ 60);
    }

    for (final t in tasks) {
      final parsedPlan = DateTime.tryParse(t.plannedDate);
      if (parsedPlan != null &&
          parsedPlan.year == year &&
          parsedPlan.month == month) {
        taskPlanMap[parsedPlan.day] = (taskPlanMap[parsedPlan.day] ?? 0) + 1;
        if (t.status == TaskStatus.completed) {
          taskDoneMap[parsedPlan.day] =
              (taskDoneMap[parsedPlan.day] ?? 0) + 1;
        }
      } else if (t.status == TaskStatus.completed && t.completedAt != null) {
        final cd = t.completedAt!;
        if (cd.year == year && cd.month == month) {
          taskDoneMap[cd.day] = (taskDoneMap[cd.day] ?? 0) + 1;
        }
      }
    }

    return List.generate(daysInMonth, (index) {
      final day = index + 1;
      return FocusCalendarDay(
        date: DateTime(year, month, day),
        focusMinutes: (focusSecMap[day] ?? 0) ~/ 60,
        sessionCount: sessionCountMap[day] ?? 0,
        xpEarned: xpMap[day] ?? 0,
        tasksCompleted: taskDoneMap[day] ?? 0,
        tasksPlanned: taskPlanMap[day] ?? 0,
        categoryMinutes: catMap[day] ?? const {},
      );
    });
  }
}
