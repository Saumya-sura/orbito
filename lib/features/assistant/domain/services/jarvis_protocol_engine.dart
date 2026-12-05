import 'package:intl/intl.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/domain/services/focus_gamification_engine.dart';
import 'package:orbito/shared/models/common_enums.dart';

enum JarvisActionType {
  telemetryReport,
  clearTheDecks,
  initiateFocus,
  launchFocusCentre,
  focusTelemetry,
  standDown,
  secondBrainRecall,
  habitCheckin,
  collisionWarning,
  remainingSchedule,
  goalsStatus,
  timePrediction,
  eveningDebriefAndStaging,
  crossEntitySynthesis,
  cognitiveDebtAudit,
  incubatorVaultResurfacer,
  createTask,
  completeTask,
  startFocusDirect,
  createQuickNote,
  undoLastAction,
  generalDialogue,
}

class JarvisReadinessReport {
  final int overallScore; // 0 - 100
  final String statusGrade; // 'OPTIMAL', 'CALIBRATED', 'FRICTION DETECTED'
  final double workloadHours;
  final double capacityHours;
  final int activeHabitCount;
  final int completedHabitCount;
  final bool isMorningComplete;
  final bool isEveningComplete;
  final String spokenTelemetry;
  final List<String> telemetryCards;

  const JarvisReadinessReport({
    required this.overallScore,
    required this.statusGrade,
    required this.workloadHours,
    required this.capacityHours,
    required this.activeHabitCount,
    required this.completedHabitCount,
    required this.isMorningComplete,
    required this.isEveningComplete,
    required this.spokenTelemetry,
    required this.telemetryCards,
  });
}

class JarvisCollisionResult {
  final bool hasCollision;
  final String? collisionType; // 'CAPACITY_EXCEEDED', 'PRIORITY_CAP_REACHED'
  final String spokenAdvice;
  final String? alternativeSuggestion;
  final String? taskToDeferTitle;

  const JarvisCollisionResult({
    required this.hasCollision,
    this.collisionType,
    required this.spokenAdvice,
    this.alternativeSuggestion,
    this.taskToDeferTitle,
  });
}

class JarvisDecksClearedResult {
  final int tasksRescheduledToTomorrow;
  final int topPrioritiesPreserved;
  final String spokenSummary;

  const JarvisDecksClearedResult({
    required this.tasksRescheduledToTomorrow,
    required this.topPrioritiesPreserved,
    required this.spokenSummary,
  });
}

class JarvisSecondBrainRecallResult {
  final bool found;
  final String? noteTitle;
  final String? excerpt;
  final String spokenRecall;

  const JarvisSecondBrainRecallResult({
    required this.found,
    this.noteTitle,
    this.excerpt,
    required this.spokenRecall,
  });
}

class JarvisHabitLogResult {
  final bool success;
  final String habitTitle;
  final int currentStreak;
  final int recordStreak;
  final String spokenFeedback;
  final String? stackedHabitSuggestion;

  const JarvisHabitLogResult({
    required this.success,
    required this.habitTitle,
    required this.currentStreak,
    required this.recordStreak,
    required this.spokenFeedback,
    this.stackedHabitSuggestion,
  });
}

class JarvisEveningDebriefResult {
  final int completedTasks;
  final int sweptTasksCount;
  final List<String> stagedTomorrowAnchors;
  final int focusMinutesToday;
  final int focusMinutesWeek;
  final int focusMinutesMonth;
  final List<String> earnedFocusTagsToday;
  final String spokenDebrief;

  const JarvisEveningDebriefResult({
    required this.completedTasks,
    required this.sweptTasksCount,
    required this.stagedTomorrowAnchors,
    this.focusMinutesToday = 0,
    this.focusMinutesWeek = 0,
    this.focusMinutesMonth = 0,
    this.earnedFocusTagsToday = const [],
    required this.spokenDebrief,
  });
}

class JarvisCrossEntitySynthesisResult {
  final bool found;
  final String topic;
  final String? noteTitle;
  final String? excerpt;
  final String? connectedGoalTitle;
  final int? goalProgress;
  final List<String> connectedActionTasks;
  final String spokenSynthesis;

  const JarvisCrossEntitySynthesisResult({
    required this.found,
    required this.topic,
    this.noteTitle,
    this.excerpt,
    this.connectedGoalTitle,
    this.goalProgress,
    this.connectedActionTasks = const [],
    required this.spokenSynthesis,
  });
}

class JarvisCognitiveDebtResult {
  final int ghostTaskCount;
  final double totalDebtHours;
  final String? oldestGhostTaskTitle;
  final int highestPostponedCount;
  final List<String> ghostTaskTitles;
  final bool isPurged;
  final String spokenAudit;

  const JarvisCognitiveDebtResult({
    required this.ghostTaskCount,
    required this.totalDebtHours,
    this.oldestGhostTaskTitle,
    this.highestPostponedCount = 0,
    required this.ghostTaskTitles,
    this.isPurged = false,
    required this.spokenAudit,
  });
}

class JarvisIncubatorResurfacerResult {
  final bool found;
  final String? ideaTitle;
  final String? ideaExcerpt;
  final int daysInVault;
  final String? alignedGoalTitle;
  final int? goalProgress;
  final String spokenPitch;

  const JarvisIncubatorResurfacerResult({
    required this.found,
    this.ideaTitle,
    this.ideaExcerpt,
    this.daysInVault = 0,
    this.alignedGoalTitle,
    this.goalProgress,
    required this.spokenPitch,
  });
}

class JarvisResponse {
  final JarvisActionType actionType;
  final String spokenDialogue;
  final Map<String, dynamic> metadata;

  const JarvisResponse({
    required this.actionType,
    required this.spokenDialogue,
    this.metadata = const {},
  });
}

class JarvisProtocolEngine {
  /// Computes the comprehensive 0-100% Orbito Readiness Index
  static JarvisReadinessReport computeReadinessIndex({
    required String userName,
    required List<TaskItem> todayTasks,
    required List<Habit> scheduledHabits,
    required List<HabitCompletion> todayCompletions,
    required bool isMorningDone,
    required bool isEveningDone,
    List<FocusSession> focusSessions = const [],
    double capacityHours = 4.5,
  }) {
    // 1. Workload score (35%)
    int totalMins = 0;
    for (final t in todayTasks) {
      if (!t.isCompleted) {
        totalMins += t.estimatedDurationMinutes;
      }
    }
    final workloadHours = totalMins / 60.0;
    double workloadScore = 1.0;
    if (workloadHours > capacityHours) {
      final excess = workloadHours - capacityHours;
      workloadScore = (1.0 - (excess / capacityHours)).clamp(0.2, 1.0);
    }

    // 2. Habit score (35%)
    final completedCount = todayCompletions.where((c) => c.isCompleted).length;
    final habitScore = scheduledHabits.isEmpty
        ? 0.85
        : (completedCount / scheduledHabits.length).clamp(0.0, 1.0);

    // 3. Routine compliance score (30%)
    double routineScore = 0.5;
    if (isMorningDone) routineScore += 0.3;
    if (isEveningDone) routineScore += 0.2;

    final overall =
        ((workloadScore * 35) + (habitScore * 35) + (routineScore * 30))
            .round()
            .clamp(10, 100);

    String grade = 'OPTIMAL';
    if (overall < 70) {
      grade = 'FRICTION OBSERVED';
    } else if (overall < 88) {
      grade = 'CALIBRATED';
    }

    final focusSummary = FocusAnalyticsEngine.summarize(
      sessions: focusSessions,
    );
    final top3 = todayTasks
        .where((t) => t.isTopPriority && !t.isCompleted)
        .toList();
    final topTitles = top3.map((t) => t.title).join(', ');

    final spoken = StringBuffer();
    spoken.write(
      'Systems online, $userName. Readiness index is standing at $overall percent, rated as $grade. ',
    );
    spoken.write(
      'Current planned workload is ${workloadHours.toStringAsFixed(1)} hours against your ${capacityHours}h baseline. ',
    );
    if (focusSummary.today.totalMinutes > 0 ||
        focusSummary.thisWeek.totalMinutes > 0) {
      spoken.write(
        'Focus telemetry shows ${focusSummary.today.spokenDuration} today, ${focusSummary.thisWeek.spokenDuration} this week, and ${focusSummary.thisMonth.spokenDuration} this month. ',
      );
    }
    if (top3.isNotEmpty) {
      spoken.write('Your three primary focus anchors are locked: $topTitles. ');
    }
    if (workloadHours > capacityHours * 1.3) {
      spoken.write(
        'Telemetry advises triaging lower priority tasks to preserve cognitive endurance. ',
      );
    } else {
      spoken.write(
        'All diagnostic indicators are green. Flight path is clear.',
      );
    }

    final cards = [
      'Readiness Index: $overall% ($grade)',
      'Workload Telemetry: ${workloadHours.toStringAsFixed(1)}h / ${capacityHours}h capacity',
      if (focusSessions.isNotEmpty)
        'Focus Centre: Today ${focusSummary.today.formattedDuration} • Week ${focusSummary.thisWeek.formattedDuration} • Month ${focusSummary.thisMonth.formattedDuration}',
      'Habit Execution: $completedCount of ${scheduledHabits.length} checked',
      'Morning Startup: ${isMorningDone ? "Completed" : "Pending execution"}',
    ];

    return JarvisReadinessReport(
      overallScore: overall,
      statusGrade: grade,
      workloadHours: workloadHours,
      capacityHours: capacityHours,
      activeHabitCount: scheduledHabits.length,
      completedHabitCount: completedCount,
      isMorningComplete: isMorningDone,
      isEveningComplete: isEveningDone,
      spokenTelemetry: spoken.toString(),
      telemetryCards: cards,
    );
  }

  /// Proactive Collision Interceptor: Warns before user overcommits or dilutes priorities
  static JarvisCollisionResult checkWorkloadCollision({
    required List<TaskItem> currentTasks,
    required int additionalMinutes,
    required bool isProposedTopPriority,
    double capacityHours = 4.5,
  }) {
    int currentMinutes = 0;
    int currentTopPriorities = 0;

    for (final t in currentTasks) {
      if (!t.isCompleted) {
        currentMinutes += t.estimatedDurationMinutes;
        if (t.isTopPriority) currentTopPriorities++;
      }
    }

    final proposedTotalHours = (currentMinutes + additionalMinutes) / 60.0;

    // Check Priority dilution
    if (isProposedTopPriority && currentTopPriorities >= 3) {
      return const JarvisCollisionResult(
        hasCollision: true,
        collisionType: 'PRIORITY_CAP_REACHED',
        spokenAdvice:
            'Attention. Your primary focus bandwidth is capped at three anchors to prevent dilution. Adding another priority will compromise execution quality. Relegate an existing priority or schedule this as secondary.',
        alternativeSuggestion:
            'Demote an existing priority or schedule as regular task',
      );
    }

    // Check Overload
    if (proposedTotalHours > (capacityHours * 1.35)) {
      final excess = (proposedTotalHours - capacityHours).toStringAsFixed(1);
      TaskItem? longestNonPriority;
      for (final t in currentTasks) {
        if (!t.isCompleted &&
            !t.isTopPriority &&
            t.priority != Priority.urgent) {
          if (longestNonPriority == null ||
              t.estimatedDurationMinutes >
                  longestNonPriority.estimatedDurationMinutes) {
            longestNonPriority = t;
          }
        }
      }
      final deferAdvice = longestNonPriority != null
          ? ' Suggest deferring "${longestNonPriority.title}" (${(longestNonPriority.estimatedDurationMinutes / 60.0).toStringAsFixed(1)}h) to tomorrow to restore safe flight corridor.'
          : ' Suggest routing new task to tomorrow\'s flight path.';

      return JarvisCollisionResult(
        hasCollision: true,
        collisionType: 'CAPACITY_EXCEEDED',
        spokenAdvice:
            'Collision warning: this will elevate your daily workload to ${proposedTotalHours.toStringAsFixed(1)} hours, exceeding baseline by $excess hours.$deferAdvice',
        alternativeSuggestion: 'Route task to tomorrow\'s flight path',
        taskToDeferTitle: longestNonPriority?.title,
      );
    }

    return const JarvisCollisionResult(
      hasCollision: false,
      spokenAdvice:
          'Flight path clear. Workload remains within focus tolerances.',
    );
  }

  /// "Clear the Decks" Autonomous Sweep
  static JarvisDecksClearedResult executeClearTheDecks({
    required List<TaskItem> tasks,
    String userName = 'Commander',
  }) {
    int rescheduledCount = 0;
    int preservedCount = 0;

    for (final t in tasks) {
      if (!t.isCompleted) {
        if (!t.isTopPriority && t.priority != Priority.urgent) {
          rescheduledCount++;
        } else {
          preservedCount++;
        }
      }
    }

    final spoken = StringBuffer();
    spoken.write('Executing Protocol: Clear the Decks. ');
    spoken.write(
      'Decks swept. Relegated $rescheduledCount non-critical items to tomorrow\'s queue, protecting your $preservedCount key focus anchors. Workspace is clean, $userName.',
    );

    return JarvisDecksClearedResult(
      tasksRescheduledToTomorrow: rescheduledCount,
      topPrioritiesPreserved: preservedCount,
      spokenSummary: spoken.toString(),
    );
  }

  /// Second Brain Knowledge Retrieval
  static JarvisSecondBrainRecallResult querySecondBrain({
    required String query,
    required List<Note> notes,
    String userName = 'Commander',
  }) {
    final cleanQuery = query
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-zA-Z0-9\s]'), ' ')
        .replaceAll(
          RegExp(r'\b(jarvis|what|did|i|note|down|about|recall|search|find)\b'),
          '',
        )
        .trim();
    if (cleanQuery.isEmpty) {
      return JarvisSecondBrainRecallResult(
        found: false,
        spokenRecall:
            'Specify a topic or keyword to query your Second Brain, $userName.',
      );
    }

    for (final note in notes) {
      if (note.title.toLowerCase().contains(cleanQuery) ||
          note.content.toLowerCase().contains(cleanQuery)) {
        final lines = note.content
            .split('\n')
            .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
            .toList();
        final snippet = lines.isNotEmpty ? lines.first : note.content;
        final cleanSnippet = snippet.length > 120
            ? '${snippet.substring(0, 120)}...'
            : snippet;

        final spoken = 'Retrieved from note "${note.title}": $cleanSnippet';
        return JarvisSecondBrainRecallResult(
          found: true,
          noteTitle: note.title,
          excerpt: cleanSnippet,
          spokenRecall: spoken,
        );
      }
    }

    return JarvisSecondBrainRecallResult(
      found: false,
      spokenRecall:
          'No direct records found in Knowledge Base matching "$cleanQuery".',
    );
  }

  /// Conversational Habit Check-in with Milestone Distance and Habit Stacking
  static JarvisHabitLogResult processHabitVoiceLog({
    required String transcript,
    required List<Habit> habits,
    required Map<String, int> streaks,
    int recordHistoricalStreak = 21,
    List<HabitCompletion> todayCompletions = const [],
  }) {
    final lower = transcript.toLowerCase();
    final completedIds = todayCompletions
        .where((c) => c.isCompleted)
        .map((c) => c.habitId)
        .toSet();

    for (int i = 0; i < habits.length; i++) {
      final h = habits[i];
      if (lower.contains(h.title.toLowerCase()) ||
          (h.title.toLowerCase().contains('meditation') &&
              lower.contains('meditat')) ||
          (h.title.toLowerCase().contains('yoga') && lower.contains('yoga')) ||
          (h.title.toLowerCase().contains('reading') &&
              lower.contains('read'))) {
        final current = (streaks[h.id] ?? 0) + 1;
        final diff = recordHistoricalStreak - current;

        String recordSpeech = '';
        if (diff > 0) {
          recordSpeech =
              '$diff days away from matching your historical record of $recordHistoricalStreak.';
        } else if (diff == 0) {
          recordSpeech =
              'You have matched your all-time record of $recordHistoricalStreak days!';
        } else {
          recordSpeech =
              'You are in uncharted territory, setting a new all-time personal best!';
        }

        // Habit Stacking: Suggest next uncompleted habit anchor
        String stackSpeech = '';
        String? nextHabit;
        for (int j = i + 1; j < habits.length; j++) {
          final candidate = habits[j];
          if (!completedIds.contains(candidate.id)) {
            nextHabit = candidate.title;
            break;
          }
        }
        if (nextHabit == null) {
          for (int j = 0; j < i; j++) {
            final candidate = habits[j];
            if (!completedIds.contains(candidate.id)) {
              nextHabit = candidate.title;
              break;
            }
          }
        }

        if (nextHabit != null) {
          stackSpeech =
              ' Habit Stack triggered: Next recommended anchor is "$nextHabit" while focus momentum is elevated.';
        }

        final spoken =
            'Acknowledged. "${h.title}" logged for today. Streak advanced to $current days. $recordSpeech$stackSpeech';

        return JarvisHabitLogResult(
          success: true,
          habitTitle: h.title,
          currentStreak: current,
          recordStreak: recordHistoricalStreak,
          spokenFeedback: spoken,
          stackedHabitSuggestion: nextHabit,
        );
      }
    }

    return const JarvisHabitLogResult(
      success: false,
      habitTitle: '',
      currentStreak: 0,
      recordStreak: 0,
      spokenFeedback:
          'Could not resolve the matching habit title. Please clarify.',
    );
  }

  /// Holistic Schedule Query: What am I remaining with today?
  static String queryRemainingWork({
    required String userName,
    required List<TaskItem> tasks,
    required List<Habit> habits,
    required List<HabitCompletion> completions,
    DateTime? referenceTime,
  }) {
    final now = referenceTime ?? DateTime.now();
    final pendingTasks = tasks.where((t) => !t.isCompleted).toList();
    final topPending = pendingTasks.where((t) => t.isTopPriority).toList();

    int remainingMinutes = 0;
    for (final t in pendingTasks) {
      remainingMinutes += t.estimatedDurationMinutes;
    }
    final remainingHours = (remainingMinutes / 60.0).toStringAsFixed(1);

    final completedHabitIds = completions
        .where((c) => c.isCompleted)
        .map((c) => c.habitId)
        .toSet();
    final pendingHabits = habits
        .where((h) => !completedHabitIds.contains(h.id))
        .toList();

    final projectedFinish = now.add(Duration(minutes: remainingMinutes));
    final finishStr = DateFormat('h:mm a').format(projectedFinish);

    final sb = StringBuffer();
    sb.write('$userName, here is your remaining flight path for today: ');
    if (pendingTasks.isEmpty) {
      sb.write(
        'All scheduled tasks for today are completed! Zero pending task backlog. ',
      );
    } else {
      sb.write(
        'You have ${pendingTasks.length} pending tasks totaling $remainingHours hours. ',
      );
      if (topPending.isNotEmpty) {
        sb.write(
          '${topPending.length} are top priorities: ${topPending.map((t) => t.title).join(", ")}. ',
        );
        final others = pendingTasks.where((t) => !t.isTopPriority).toList();
        if (others.isNotEmpty) {
          sb.write(
            'Also in flight: ${others.take(2).map((t) => t.title).join(", ")}. ',
          );
        }
      } else {
        sb.write(
          'Key tasks: ${pendingTasks.take(3).map((t) => t.title).join(", ")}. ',
        );
      }
    }

    if (pendingHabits.isEmpty) {
      sb.write('All daily habits have been checked off. Perfect execution.');
    } else {
      sb.write(
        '${pendingHabits.length} habits remain unlogged: ${pendingHabits.map((h) => h.title).join(", ")}. ',
      );
    }

    if (pendingTasks.isNotEmpty) {
      sb.write(
        'At sustained focus, your projected conclusion time is $finishStr.',
      );
    }

    return sb.toString();
  }

  /// Strategic Goals Diagnostic: Weekly and Monthly status
  static String queryGoalsStatus({
    required String userName,
    required List<Goal> allGoals,
  }) {
    final weekly = allGoals
        .where((g) => g.timeframe == GoalTimeframe.weekly)
        .toList();
    final custom = allGoals
        .where((g) => g.timeframe == GoalTimeframe.custom)
        .toList();
    final monthly = allGoals
        .where((g) => g.timeframe == GoalTimeframe.monthly)
        .toList();

    final sb = StringBuffer();
    sb.write('Strategic goals diagnostic for $userName: ');

    if (weekly.isNotEmpty) {
      sb.write('This week you have ${weekly.length} active objectives: ');
      final summaries = weekly
          .map((g) {
            final incomplete = g.milestones
                .where((m) => !m.isCompleted)
                .toList();
            final milestoneText = incomplete.isNotEmpty
                ? 'next milestone: "${incomplete.first.title}"'
                : 'all milestones verified';
            return '${g.title} (${g.progressPercentage}% progress, $milestoneText)';
          })
          .join('; ');
      sb.write('$summaries. ');
    } else {
      sb.write('No weekly goals are currently locked in. ');
    }

    if (custom.isNotEmpty) {
      final cSummaries = custom
          .take(2)
          .map((g) {
            final due = DateFormat('MMM d').format(g.targetDate);
            return '${g.title} (${g.totalSpanDays}-day goal due $due at ${g.progressPercentage}%)';
          })
          .join(', ');
      sb.write('Custom sprint goals: $cSummaries. ');
    }

    if (monthly.isNotEmpty) {
      final mSummaries = monthly
          .take(2)
          .map((g) {
            final due = DateFormat('MMM d').format(g.targetDate);
            return '${g.title} targeted for $due at ${g.progressPercentage}% completion';
          })
          .join(', ');
      sb.write('Monthly trajectory: $mSummaries.');
    }

    return sb.toString();
  }

  /// Day Completion Time Predictor: Can I finish on time?
  static String predictDayCompletionTime({
    required String userName,
    required List<TaskItem> tasks,
    DateTime? referenceTime,
  }) {
    final now = referenceTime ?? DateTime.now();
    final pending = tasks.where((t) => !t.isCompleted).toList();

    int remainingMinutes = 0;
    for (final t in pending) {
      remainingMinutes += t.estimatedDurationMinutes;
    }

    final finishTime = now.add(Duration(minutes: remainingMinutes));
    final finishStr = DateFormat('h:mm a').format(finishTime);
    final hours = (remainingMinutes / 60.0).toStringAsFixed(1);

    if (remainingMinutes == 0) {
      return 'All tasks completed for today, $userName. Systems are standing down.';
    }

    if (finishTime.hour >= 19) {
      return 'Caution, $userName. With $hours hours remaining, your estimated finish is $finishStr, which extends past 7:00 PM. Telemetry recommends triaging lower priority tasks to preserve evening recovery.';
    }

    return 'Affirmative, $userName. With $hours hours of remaining work, your projected finish time is $finishStr. You have a comfortable buffer before evening shutdown.';
  }

  /// Autonomous Evening Debrief & Tomorrow Staging Protocol
  static JarvisEveningDebriefResult executeEveningDebriefAndStaging({
    required String userName,
    required List<TaskItem> todayTasks,
    List<TaskItem> tomorrowExistingTasks = const [],
    required List<Habit> habits,
    required List<HabitCompletion> completions,
    List<FocusSession> focusSessions = const [],
    DateTime? referenceTime,
  }) {
    final completedCount = todayTasks.where((t) => t.isCompleted).length;
    final incompleteNonUrgent = todayTasks
        .where(
          (t) =>
              !t.isCompleted &&
              !t.isTopPriority &&
              t.priority != Priority.urgent,
        )
        .toList();
    final sweptCount = incompleteNonUrgent.length;

    // Combine swept tasks + tomorrow's existing tasks to stage tomorrow's top 3 priorities
    final tomorrowCandidates = [
      ...incompleteNonUrgent,
      ...tomorrowExistingTasks.where((t) => !t.isCompleted),
    ];

    // Priority ordering: top priority first, then urgent, then high
    tomorrowCandidates.sort((a, b) {
      if (a.isTopPriority && !b.isTopPriority) return -1;
      if (!a.isTopPriority && b.isTopPriority) return 1;
      return b.priority.index.compareTo(a.priority.index);
    });

    final stagedAnchors = tomorrowCandidates
        .take(3)
        .map((t) => t.title)
        .toList();
    final anchorString = stagedAnchors.isNotEmpty
        ? stagedAnchors.join(', ')
        : 'Rest and strategic planning';

    final completedHabitIds = completions
        .where((c) => c.isCompleted)
        .map((c) => c.habitId)
        .toSet();
    final habitCount = habits
        .where((h) => completedHabitIds.contains(h.id))
        .length;

    final focusSummary = FocusAnalyticsEngine.summarize(
      sessions: focusSessions,
      referenceTime: referenceTime,
    );

    final sb = StringBuffer();
    sb.write('Evening debrief initialized for $userName. ');
    sb.write(
      '$completedCount objectives secured today, with $habitCount of ${habits.length} daily habits logged. ',
    );
    if (focusSummary.today.sessionCount > 0 ||
        focusSummary.thisWeek.sessionCount > 0 ||
        focusSummary.thisMonth.sessionCount > 0) {
      sb.write(
        'Deep focus ledger: today you focused for ${focusSummary.today.spokenDuration} '
        '(${focusSummary.today.sessionCount} session${focusSummary.today.sessionCount == 1 ? "" : "s"}), ',
      );
      if (focusSummary.today.earnedTags.isNotEmpty) {
        sb.write('achieving ${focusSummary.today.earnedTags.join(", ")}. ');
      }
      sb.write(
        'Your cumulative weekly focus stands at ${focusSummary.thisWeek.spokenDuration}, '
        'and monthly focus totals ${focusSummary.thisMonth.spokenDuration}. ',
      );
    }
    if (sweptCount > 0) {
      sb.write(
        '$sweptCount incomplete non-critical items have been safely swept to tomorrow\'s backlog. ',
      );
    }
    sb.write('Tomorrow\'s top 3 focus anchors are staged: $anchorString. ');
    sb.write(
      'All systems secured. Stand down confirmed. Rest well, $userName.',
    );

    return JarvisEveningDebriefResult(
      completedTasks: completedCount,
      sweptTasksCount: sweptCount,
      stagedTomorrowAnchors: stagedAnchors,
      focusMinutesToday: focusSummary.today.totalMinutes,
      focusMinutesWeek: focusSummary.thisWeek.totalMinutes,
      focusMinutesMonth: focusSummary.thisMonth.totalMinutes,
      earnedFocusTagsToday: focusSummary.today.earnedTags,
      spokenDebrief: sb.toString(),
    );
  }

  /// Second Brain Cross-Entity Knowledge Synthesizer ("Connect the Dots")
  static JarvisCrossEntitySynthesisResult synthesizeSecondBrain({
    required String query,
    required List<Note> notes,
    required List<Goal> goals,
    required List<TaskItem> tasks,
    String userName = 'Commander',
  }) {
    final cleanTopic = query
        .toLowerCase()
        .replaceAll(
          RegExp(
            r'\b(jarvis|connect|what|did|i|note|noted|down|about|synthesize|cross|reference|relate|dots|notes|on|with|my|goals|goal|to)\b',
          ),
          '',
        )
        .replaceAll(RegExp(r'[^a-zA-Z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleanTopic.isEmpty) {
      return JarvisCrossEntitySynthesisResult(
        found: false,
        topic: '',
        spokenSynthesis:
            'Specify a topic or entity to synthesize across your Second Brain, $userName.',
      );
    }

    // 1. Find matching note
    Note? matchedNote;
    for (final note in notes) {
      if (note.title.toLowerCase().contains(cleanTopic) ||
          note.tags.any((t) => t.toLowerCase().contains(cleanTopic)) ||
          note.content.toLowerCase().contains(cleanTopic)) {
        matchedNote = note;
        break;
      }
    }

    if (matchedNote == null) {
      return JarvisCrossEntitySynthesisResult(
        found: false,
        topic: cleanTopic,
        spokenSynthesis:
            'No intelligence records found in your Knowledge Base matching "$cleanTopic".',
      );
    }

    final lines = matchedNote.content
        .split('\n')
        .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
        .toList();
    final snippet = lines.isNotEmpty ? lines.first : matchedNote.content;
    final cleanSnippet = snippet.length > 110
        ? '${snippet.substring(0, 110)}...'
        : snippet;

    // 2. Find matching goal (either linked via note or keyword)
    Goal? matchedGoal;
    if (matchedNote.connectedGoalIds.isNotEmpty) {
      for (final g in goals) {
        if (matchedNote.connectedGoalIds.contains(g.id)) {
          matchedGoal = g;
          break;
        }
      }
    }
    if (matchedGoal == null) {
      for (final g in goals) {
        if (g.title.toLowerCase().contains(cleanTopic) ||
            matchedNote.tags.any(
              (t) => g.title.toLowerCase().contains(t.toLowerCase()),
            )) {
          matchedGoal = g;
          break;
        }
      }
    }

    // 3. Find matching tasks
    final connectedTasks = <String>[];
    for (final t in tasks) {
      if (matchedNote.connectedTaskIds.contains(t.id) ||
          t.title.toLowerCase().contains(cleanTopic)) {
        connectedTasks.add(t.title);
      }
    }

    final sb = StringBuffer();
    sb.write('Cross-referencing intelligence on "$cleanTopic". ');
    sb.write('From note "${matchedNote.title}": $cleanSnippet. ');
    if (matchedGoal != null) {
      sb.write(
        'This directly advances your strategic goal "${matchedGoal.title}" (${matchedGoal.progressPercentage}% progress). ',
      );
    }
    if (connectedTasks.isNotEmpty) {
      sb.write(
        'You have ${connectedTasks.length} connected action items: ${connectedTasks.take(2).join(", ")}. ',
      );
    }
    sb.write('Knowledge network synthesized, $userName.');

    return JarvisCrossEntitySynthesisResult(
      found: true,
      topic: cleanTopic,
      noteTitle: matchedNote.title,
      excerpt: cleanSnippet,
      connectedGoalTitle: matchedGoal?.title,
      goalProgress: matchedGoal?.progressPercentage,
      connectedActionTasks: connectedTasks,
      spokenSynthesis: sb.toString(),
    );
  }

  /// Cognitive Debt Audit & Ghost Task Bounty Hunter
  static JarvisCognitiveDebtResult auditCognitiveDebt({
    required String userName,
    required List<TaskItem> tasks,
    bool shouldPurge = false,
  }) {
    final ghostTasks = tasks
        .where((t) => !t.isCompleted && t.postponedCount >= 3)
        .toList();
    if (ghostTasks.isEmpty) {
      return JarvisCognitiveDebtResult(
        ghostTaskCount: 0,
        totalDebtHours: 0.0,
        ghostTaskTitles: const [],
        isPurged: shouldPurge,
        spokenAudit:
            'Cognitive debt diagnostic clear, $userName. Zero ghost tasks lingering in your queue. Conscious runway is pristine.',
      );
    }

    int totalMinutes = 0;
    TaskItem? oldestGhost;
    for (final t in ghostTasks) {
      totalMinutes += t.estimatedDurationMinutes;
      if (oldestGhost == null ||
          t.postponedCount > oldestGhost.postponedCount) {
        oldestGhost = t;
      }
    }

    final hours = totalMinutes / 60.0;
    final titles = ghostTasks.map((t) => t.title).toList();

    final sb = StringBuffer();
    if (shouldPurge) {
      sb.write('Cognitive debt purge protocol executed, $userName. ');
      sb.write(
        'Relegated ${ghostTasks.length} ghost tasks (${hours.toStringAsFixed(1)} hours of psychic drag) into your Someday incubator. ',
      );
      sb.write('Active runway is purged and cleared.');
    } else {
      sb.write('Cognitive debt audit for $userName: ');
      sb.write(
        'You are carrying ${hours.toStringAsFixed(1)} hours of unacknowledged psychic drag across ${ghostTasks.length} ghost tasks postponed 3 or more times. ',
      );
      if (oldestGhost != null) {
        sb.write(
          'Heaviest resistance point is "${oldestGhost.title}", deferred ${oldestGhost.postponedCount} times. ',
        );
      }
      sb.write(
        'Say "Jarvis, purge cognitive debt" to relegate them to the Someday backlog and clear your conscious buffer.',
      );
    }

    return JarvisCognitiveDebtResult(
      ghostTaskCount: ghostTasks.length,
      totalDebtHours: hours,
      oldestGhostTaskTitle: oldestGhost?.title,
      highestPostponedCount: oldestGhost?.postponedCount ?? 0,
      ghostTaskTitles: titles,
      isPurged: shouldPurge,
      spokenAudit: sb.toString(),
    );
  }

  /// Someday Incubator Resurfacer (Forgotten Idea Radar)
  static JarvisIncubatorResurfacerResult resurfaceVaultIdea({
    required String userName,
    required List<Note> notes,
    required List<Goal> activeGoals,
    DateTime? referenceTime,
  }) {
    if (notes.isEmpty) {
      return JarvisIncubatorResurfacerResult(
        found: false,
        spokenPitch:
            'Idea vault is currently empty, $userName. Capture raw thoughts in your Knowledge Base to begin accumulating incubator seeds.',
      );
    }

    final now = referenceTime ?? DateTime.now();

    Note? candidateNote;
    Goal? matchingGoal;

    for (final note in notes) {
      final isIdeaTagged = note.tags.any((t) {
        final lower = t.toLowerCase();
        return lower.contains('idea') ||
            lower.contains('incubator') ||
            lower.contains('someday') ||
            lower.contains('vault') ||
            lower.contains('future') ||
            lower.contains('concept');
      });

      for (final goal in activeGoals) {
        final goalWords = goal.title.toLowerCase().split(' ');
        final noteText = '${note.title} ${note.content} ${note.tags.join(" ")}'
            .toLowerCase();
        final hasKeywordOverlap = goalWords.any(
          (w) => w.length > 4 && noteText.contains(w),
        );
        final isConnected = note.connectedGoalIds.contains(goal.id);

        if (isConnected || hasKeywordOverlap) {
          candidateNote = note;
          matchingGoal = goal;
          break;
        }
      }

      if (candidateNote != null) break;
      if (isIdeaTagged && candidateNote == null) {
        candidateNote = note;
      }
    }

    candidateNote ??= notes.first;

    final daysInVault = now
        .difference(candidateNote.createdAt)
        .inDays
        .clamp(1, 999);
    final lines = candidateNote.content
        .split('\n')
        .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
        .toList();
    final firstLine = lines.isNotEmpty ? lines.first : candidateNote.content;
    final cleanExcerpt = firstLine.length > 100
        ? '${firstLine.substring(0, 100)}...'
        : firstLine;

    final sb = StringBuffer();
    sb.write('Idea incubator radar online, $userName. ');
    sb.write(
      '$daysInVault days ago you banked a concept titled "${candidateNote.title}". ',
    );
    sb.write('Excerpt: "$cleanExcerpt". ');
    if (matchingGoal != null) {
      sb.write(
        'This directly accelerates your active goal "${matchingGoal.title}" (${matchingGoal.progressPercentage}% progress). ',
      );
    }
    sb.write('Would you like to promote this into next week\'s focus anchors?');

    return JarvisIncubatorResurfacerResult(
      found: true,
      ideaTitle: candidateNote.title,
      ideaExcerpt: cleanExcerpt,
      daysInVault: daysInVault,
      alignedGoalTitle: matchingGoal?.title,
      goalProgress: matchingGoal?.progressPercentage,
      spokenPitch: sb.toString(),
    );
  }

  /// Unified Natural Language Command Dispatcher
  static JarvisResponse processCommand({
    required String input,
    required String userName,
    required List<TaskItem> tasks,
    required List<Habit> habits,
    required List<HabitCompletion> completions,
    required List<Note> notes,
    required Map<String, int> streaks,
    required bool isMorningDone,
    required bool isEveningDone,
    List<Goal> goals = const [],
    List<FocusSession> focusSessions = const [],
    DateTime? referenceTime,
  }) {
    final lower = input.toLowerCase().trim();

    // -1. Undo Last Voice / Console Action
    if (lower == 'undo' ||
        lower.contains('undo last') ||
        lower.contains('undo action') ||
        lower.contains('revert that')) {
      return JarvisResponse(
        actionType: JarvisActionType.undoLastAction,
        spokenDialogue: 'Checking recent action history to revert cleanly, $userName.',
      );
    }

    // -0.5 Direct Quick Note Creation
    final notePrefixes = ['note down ', 'take a note on ', 'take a note ', 'save note ', 'write note '];
    for (final p in notePrefixes) {
      if (lower.startsWith(p)) {
        final content = input.trim().substring(p.length).trim();
        if (content.isNotEmpty) {
          final words = content.split(RegExp(r'\s+'));
          final title = words.take(6).join(' ');
          return JarvisResponse(
            actionType: JarvisActionType.createQuickNote,
            spokenDialogue: 'Captured note "$title" in your Knowledge Base, $userName.',
            metadata: {'title': title, 'content': content},
          );
        }
      }
    }

    // -0.4 Direct Voice Task Creation ("Add task review PR tomorrow 4pm high priority")
    final taskPrefixes = ['add task ', 'create task ', 'new task ', 'schedule task ', 'remind me to '];
    for (final p in taskPrefixes) {
      if (lower.startsWith(p)) {
        final rawTask = input.trim().substring(p.length).trim();
        if (rawTask.isNotEmpty) {
          return JarvisResponse(
            actionType: JarvisActionType.createTask,
            spokenDialogue: 'Task queued: "$rawTask", $userName.',
            metadata: {'rawInput': rawTask},
          );
        }
      }
    }

    // 0a. Focus Centre Telemetry (Day / Week / Month Focus Summary & Tags)
    if (lower.contains('how much did i focus') ||
        lower.contains('how long did i focus') ||
        lower.contains('focus report') ||
        lower.contains('focus summary') ||
        lower.contains('focus stats') ||
        lower.contains('focus time') ||
        lower.contains('focus tag') ||
        lower.contains('weekly focus') ||
        lower.contains('monthly focus') ||
        lower.contains('focused today') ||
        lower.contains('focused this week') ||
        lower.contains('focused this month')) {
      final summary = FocusAnalyticsEngine.summarize(
        sessions: focusSessions,
        referenceTime: referenceTime,
      );
      String period = 'all';
      if (lower.contains('month') &&
          !lower.contains('week') &&
          !lower.contains('today')) {
        period = 'month';
      } else if (lower.contains('week') &&
          !lower.contains('month') &&
          !lower.contains('today')) {
        period = 'week';
      } else if ((lower.contains('today') || lower.contains('end of day')) &&
          !lower.contains('week') &&
          !lower.contains('month')) {
        period = 'today';
      }

      final speech = FocusAnalyticsEngine.buildJarvisFocusSummary(
        userName: userName,
        summary: summary,
        periodQuery: period,
      );

      return JarvisResponse(
        actionType: JarvisActionType.focusTelemetry,
        spokenDialogue: speech,
        metadata: {
          'todayMinutes': summary.today.totalMinutes,
          'weekMinutes': summary.thisWeek.totalMinutes,
          'monthMinutes': summary.thisMonth.totalMinutes,
          'rankTitle': summary.rankProfile.rankTitle,
          'level': summary.rankProfile.level,
          'totalXp': summary.rankProfile.totalXp,
          'todayTags': summary.today.earnedTags,
        },
      );
    }

    // 0b. Direct Focus Timer Launch ("Start 25 minute pomodoro on backend", "Start open flow")
    final durationMatch = RegExp(r'(\d+)\s*(?:min|mins|minute|minutes)').firstMatch(lower);
    final wantsDirectTimer =
        (lower.contains('start') || lower.contains('begin') || lower.contains('run') || lower.contains('launch')) &&
        (durationMatch != null ||
            lower.contains('open flow') ||
            lower.contains('stopwatch') ||
            ((lower.contains('pomodoro') || lower.contains('focus on my own') || lower.contains('solo focus')) &&
                (lower.contains(' on ') || lower.contains(' for '))));

    if (wantsDirectTimer && !lower.contains('focus protocol')) {
      final isCustomOwn = lower.contains('on my own') ||
          lower.contains('solo') ||
          lower.contains('custom') ||
          lower.contains('open flow') ||
          lower.contains('stopwatch');
      final isStopwatch = lower.contains('open flow') || lower.contains('stopwatch');
      final minutes = int.tryParse(durationMatch?.group(1) ?? '')?.clamp(1, 240) ??
          (isCustomOwn ? 45 : 25);

      String? topic;
      final topicMatch = RegExp(r'\b(?:on|for)\s+(.+)$', caseSensitive: false).firstMatch(input.trim());
      if (topicMatch != null) {
        final rawTopic = topicMatch.group(1)?.trim() ?? '';
        if (rawTopic.isNotEmpty && !RegExp(r'^\d+\s*min').hasMatch(rawTopic.toLowerCase())) {
          topic = rawTopic;
        }
      }
      final effectiveTitle = topic ?? (isStopwatch ? 'Open Flow Session' : (isCustomOwn ? 'Solo Deep Work' : 'Pomodoro Sprint'));

      return JarvisResponse(
        actionType: JarvisActionType.startFocusDirect,
        spokenDialogue: isStopwatch
            ? 'Starting Open Flow stopwatch on "$effectiveTitle" right now, $userName.'
            : 'Starting a $minutes-minute ${isCustomOwn ? "Solo Focus" : "Pomodoro"} on "$effectiveTitle", $userName.',
        metadata: {
          'mode': isCustomOwn ? 'customOwn' : 'pomodoro',
          'subMode': isStopwatch
              ? 'openFlowStopwatch'
              : (isCustomOwn ? 'customCountdown' : 'pomodoroCycle'),
          'minutes': minutes,
          'taskTitle': effectiveTitle,
        },
      );
    }

    // 0c. Launch Focus Centre UI (Pomodoro / Focus On My Own)
    if (lower.contains('pomodoro') ||
        lower.contains('focus on my own') ||
        lower.contains('solo focus') ||
        lower.contains('custom focus') ||
        lower.contains('focus centre') ||
        lower.contains('focus center')) {
      final isCustomOwn =
          lower.contains('on my own') ||
          lower.contains('solo') ||
          lower.contains('custom') ||
          lower.contains('free');
      final isPomodoro = lower.contains('pomodoro');
      final launchMode = isPomodoro
          ? 'pomodoro'
          : (isCustomOwn ? 'customOwn' : 'centre');
      final spoken = isPomodoro
          ? 'Opening Focus Centre calibrated to Pomodoro cycles. Ready to lock in and earn your tag, $userName.'
          : isCustomOwn
          ? 'Opening Focus Centre in self-paced solo mode. Choose your duration or enter Open Flow, $userName.'
          : 'Launching Orbito Focus Centre, $userName. Select Pomodoro or Focus On My Own to begin.';

      return JarvisResponse(
        actionType: JarvisActionType.launchFocusCentre,
        spokenDialogue: spoken,
        metadata: {'mode': launchMode},
      );
    }

    // 1. Schedule Awareness: "What am I remaining with?" / "What's left?"
    if (lower.contains('remaining') ||
        lower.contains('what is left') ||
        lower.contains("what's left") ||
        lower.contains('left today') ||
        lower.contains('what remains') ||
        lower.contains('on my plate')) {
      final speech = queryRemainingWork(
        userName: userName,
        tasks: tasks,
        habits: habits,
        completions: completions,
        referenceTime: referenceTime,
      );
      return JarvisResponse(
        actionType: JarvisActionType.remainingSchedule,
        spokenDialogue: speech,
        metadata: {
          'pendingTaskCount': tasks.where((t) => !t.isCompleted).length,
        },
      );
    }

    // 2. Second Brain Cross-Entity Synthesis ("Connect the Dots"): Evaluated before generic goals check
    if (lower.contains('connect what i noted') ||
        lower.contains('synthesize') ||
        lower.contains('connect the dots') ||
        lower.contains('cross reference') ||
        lower.contains('relate to my goals') ||
        lower.contains('synthesize notes')) {
      final synthesis = synthesizeSecondBrain(
        query: input,
        notes: notes,
        goals: goals,
        tasks: tasks,
        userName: userName,
      );
      return JarvisResponse(
        actionType: JarvisActionType.crossEntitySynthesis,
        spokenDialogue: synthesis.spokenSynthesis,
        metadata: {
          'found': synthesis.found,
          'topic': synthesis.topic,
          'goal': synthesis.connectedGoalTitle,
        },
      );
    }

    // 3. Goals Awareness: "What are my weekly goals?" / "How am I tracking on goals?"
    if (lower.contains('weekly goal') ||
        lower.contains('monthly goal') ||
        lower.contains('tracking on goal') ||
        lower.contains('my goals') ||
        lower.contains('what are my goals')) {
      final speech = queryGoalsStatus(userName: userName, allGoals: goals);
      return JarvisResponse(
        actionType: JarvisActionType.goalsStatus,
        spokenDialogue: speech,
        metadata: {'goalCount': goals.length},
      );
    }

    // 3. Time Predictor: "Can I finish on time?" / "When will I finish today?"
    if (lower.contains('finish on time') ||
        lower.contains('when will i finish') ||
        lower.contains('can i finish') ||
        lower.contains('done before') ||
        lower.contains('what time will i be done')) {
      final speech = predictDayCompletionTime(
        userName: userName,
        tasks: tasks,
        referenceTime: referenceTime,
      );
      return JarvisResponse(
        actionType: JarvisActionType.timePrediction,
        spokenDialogue: speech,
      );
    }

    // 4. Telemetry / Readiness
    if (lower.contains('readiness') ||
        lower.contains('telemetry') ||
        lower.contains('status') ||
        lower.contains('diagnostic') ||
        lower.contains('brief me')) {
      final report = computeReadinessIndex(
        userName: userName,
        todayTasks: tasks,
        scheduledHabits: habits,
        todayCompletions: completions,
        isMorningDone: isMorningDone,
        isEveningDone: isEveningDone,
        focusSessions: focusSessions,
      );
      return JarvisResponse(
        actionType: JarvisActionType.telemetryReport,
        spokenDialogue: report.spokenTelemetry,
        metadata: {
          'score': report.overallScore,
          'grade': report.statusGrade,
          'cards': report.telemetryCards,
        },
      );
    }

    // 5. Clear the Decks
    if (lower.contains('clear the deck') ||
        lower.contains('clear decks') ||
        lower.contains('sweep backlog')) {
      final sweep = executeClearTheDecks(tasks: tasks, userName: userName);
      return JarvisResponse(
        actionType: JarvisActionType.clearTheDecks,
        spokenDialogue: sweep.spokenSummary,
        metadata: {
          'rescheduled': sweep.tasksRescheduledToTomorrow,
          'preserved': sweep.topPrioritiesPreserved,
        },
      );
    }

    // 6. Initiate Focus Protocol
    if (lower.contains('focus protocol') ||
        lower.contains('initiate focus') ||
        lower.contains('start focus sprint')) {
      final target = tasks.firstWhere(
        (t) => t.isTopPriority && !t.isCompleted,
        orElse: () => tasks.isNotEmpty
            ? tasks.first
            : TaskItem(
                id: 'default',
                title: 'Deep Work Sprint',
                plannedDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                createdAt: DateTime.now(),
              ),
      );
      return JarvisResponse(
        actionType: JarvisActionType.initiateFocus,
        spokenDialogue:
            'Focus protocol activated for "${target.title}". Timer calibrated for 45 minutes of undisturbed execution. All external noise silenced, $userName.',
        metadata: {
          'taskId': target.id,
          'taskTitle': target.title,
          'durationMinutes': 45,
        },
      );
    }

    // 7. Evening Debrief & Tomorrow Staging Protocol
    if (lower.contains('wrap up the day') ||
        lower.contains('stage tomorrow') ||
        lower.contains('evening debrief') ||
        lower.contains('shut down for tonight') ||
        lower.contains('close out the day') ||
        lower.contains('prepare tomorrow')) {
      final debrief = executeEveningDebriefAndStaging(
        userName: userName,
        todayTasks: tasks,
        habits: habits,
        completions: completions,
        focusSessions: focusSessions,
        referenceTime: referenceTime,
      );
      return JarvisResponse(
        actionType: JarvisActionType.eveningDebriefAndStaging,
        spokenDialogue: debrief.spokenDebrief,
        metadata: {
          'completed': debrief.completedTasks,
          'swept': debrief.sweptTasksCount,
          'staged': debrief.stagedTomorrowAnchors,
          'focusMinutesToday': debrief.focusMinutesToday,
          'focusMinutesWeek': debrief.focusMinutesWeek,
          'focusMinutesMonth': debrief.focusMinutesMonth,
        },
      );
    }

    // 8. Stand Down / Evening Closure
    if (lower.contains('stand down') ||
        lower.contains('close out') ||
        lower.contains('end of day') ||
        lower.contains('shutdown')) {
      final completed = tasks.where((t) => t.isCompleted).length;
      final focusSummary = FocusAnalyticsEngine.summarize(
        sessions: focusSessions,
        referenceTime: referenceTime,
      );
      final focusPart =
          focusSummary.today.sessionCount > 0 ||
              focusSummary.thisWeek.sessionCount > 0
          ? ' Today you focused for ${focusSummary.today.spokenDuration} (this week: ${focusSummary.thisWeek.spokenDuration}, this month: ${focusSummary.thisMonth.spokenDuration}).'
          : '';
      return JarvisResponse(
        actionType: JarvisActionType.standDown,
        spokenDialogue:
            'Mission report: $completed objectives secured today.$focusPart Telemetry indicates successful day closure. Systems entering low-power standby mode. Stand down confirmed, $userName.',
        metadata: {
          'completedTasks': completed,
          'focusMinutesToday': focusSummary.today.totalMinutes,
          'focusMinutesWeek': focusSummary.thisWeek.totalMinutes,
          'focusMinutesMonth': focusSummary.thisMonth.totalMinutes,
        },
      );
    }

    // 9. Second Brain Query
    if (lower.contains('what did i note') ||
        lower.contains('recall note') ||
        lower.contains('search note') ||
        lower.contains('remember about')) {
      final recall = querySecondBrain(query: input, notes: notes, userName: userName);
      return JarvisResponse(
        actionType: JarvisActionType.secondBrainRecall,
        spokenDialogue: recall.spokenRecall,
        metadata: {'found': recall.found, 'title': recall.noteTitle},
      );
    }

    // 11. Collision Interceptor Diagnostics
    if (lower.contains('check collision') ||
        lower.contains('flight collision') ||
        lower.contains('flight path collision') ||
        lower.contains('diagnose collision') ||
        lower.contains('resolve collision')) {
      final collision = checkWorkloadCollision(
        currentTasks: tasks,
        additionalMinutes: 0,
        isProposedTopPriority: false,
      );
      return JarvisResponse(
        actionType: JarvisActionType.collisionWarning,
        spokenDialogue: collision.spokenAdvice,
        metadata: {
          'hasCollision': collision.hasCollision,
          'taskToDefer': collision.taskToDeferTitle,
        },
      );
    }

    // 12. Cognitive Debt Audit & Purge
    if (lower.contains('cognitive debt') ||
        lower.contains('ghost task') ||
        lower.contains('debt audit') ||
        lower.contains('purge debt') ||
        lower.contains('purge ghost')) {
      final shouldPurge =
          lower.contains('purge') || lower.contains('clear debt');
      final audit = auditCognitiveDebt(
        userName: userName,
        tasks: tasks,
        shouldPurge: shouldPurge,
      );
      return JarvisResponse(
        actionType: JarvisActionType.cognitiveDebtAudit,
        spokenDialogue: audit.spokenAudit,
        metadata: {
          'ghostCount': audit.ghostTaskCount,
          'debtHours': audit.totalDebtHours,
          'isPurged': audit.isPurged,
          'taskTitles': audit.ghostTaskTitles,
        },
      );
    }

    // 13. Someday Incubator Resurfacer (Forgotten Idea Radar)
    if (lower.contains('incubator') ||
        lower.contains('resurface idea') ||
        lower.contains('vault idea') ||
        lower.contains('resurface from the vault') ||
        lower.contains('idea vault') ||
        lower.contains('from the vault') ||
        lower.contains('resurface note') ||
        lower.contains('vault resurfacer')) {
      final pitch = resurfaceVaultIdea(
        userName: userName,
        notes: notes,
        activeGoals: goals,
        referenceTime: referenceTime,
      );
      return JarvisResponse(
        actionType: JarvisActionType.incubatorVaultResurfacer,
        spokenDialogue: pitch.spokenPitch,
        metadata: {
          'found': pitch.found,
          'title': pitch.ideaTitle,
          'alignedGoal': pitch.alignedGoalTitle,
        },
      );
    }

    // 14. Complete Task OR Log Habit cleanly
    if (lower.contains('finished') ||
        lower.contains('completed') ||
        lower.contains('complete ') ||
        lower.contains('finish ') ||
        lower.contains('done with') ||
        lower.contains('check off')) {
      final cleanedTarget = lower
          .replaceAll(
            RegExp(r'\b(jarvis|please|complete|completed|finish|finished|mark|done with|check off|task|as|done)\b'),
            ' ',
          )
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      if (cleanedTarget.isNotEmpty) {
        for (final t in tasks) {
          if (!t.isCompleted &&
              (t.title.toLowerCase().contains(cleanedTarget) ||
                  cleanedTarget.contains(t.title.toLowerCase()))) {
            return JarvisResponse(
              actionType: JarvisActionType.completeTask,
              spokenDialogue: 'Marked task "${t.title}" completed, $userName. Strong execution.',
              metadata: {'taskId': t.id, 'taskTitle': t.title},
            );
          }
        }
      }

      final habitResult = processHabitVoiceLog(
        transcript: input,
        habits: habits,
        streaks: streaks,
        todayCompletions: completions,
      );
      if (habitResult.success) {
        return JarvisResponse(
          actionType: JarvisActionType.habitCheckin,
          spokenDialogue: habitResult.spokenFeedback,
          metadata: {
            'habit': habitResult.habitTitle,
            'streak': habitResult.currentStreak,
            'stacked': habitResult.stackedHabitSuggestion,
          },
        );
      }
    }

    // Default conversational response
    return JarvisResponse(
      actionType: JarvisActionType.generalDialogue,
      spokenDialogue:
          'Protocol acknowledged, $userName. You can say "add task ...", "complete ...", "start 25 min pomodoro on ...", "note down ...", "undo", or ask about your focus stats and goals.',
      metadata: {'rawInput': input},
    );
  }
}
