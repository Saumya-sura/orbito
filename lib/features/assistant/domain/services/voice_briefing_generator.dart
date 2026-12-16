import 'package:intl/intl.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/domain/services/focus_gamification_engine.dart';
import 'package:orbito/features/assistant/domain/services/assistant_intelligence_engine.dart';
import 'package:orbito/shared/models/common_enums.dart';

class VoiceBriefingScript {
  final String title;
  final String formattedDate;
  final String fullSpeechText;
  final int estimatedSeconds;
  final List<String> bulletPoints;

  const VoiceBriefingScript({
    required this.title,
    required this.formattedDate,
    required this.fullSpeechText,
    required this.estimatedSeconds,
    required this.bulletPoints,
  });
}

class VoiceBriefingGenerator {
  /// Generates the morning executive audio briefing
  static VoiceBriefingScript generateMorningBriefing({
    required String userName,
    required DateTime date,
    required List<TaskItem> todayTasks,
    required List<Habit> scheduledHabits,
    required List<HabitCompletion> todayCompletions,
    List<FocusSession> focusSessions = const [],
    List<Goal> activeGoals = const [],
    double capacityHours = 4.5,
  }) {
    final dateStr = DateFormat('EEEE, MMMM d').format(date);
    final top3 = todayTasks.where((t) => t.isTopPriority && !t.isCompleted).take(3).toList();
    final remainingTasks = todayTasks.where((t) => !t.isCompleted).toList();
    final workload = AssistantIntelligenceEngine.evaluateMorningWorkload(
      todayTasks: todayTasks,
      historicalCapacityHours: capacityHours,
    );

    final sb = StringBuffer();
    sb.write('Good morning, $userName. Today is $dateStr. ');

    final bullets = <String>[];

    // 1. Priorities
    if (top3.isNotEmpty) {
      final taskTitles = top3.map((t) => t.title).join(', and ');
      sb.write('Your three primary focus anchors for today are: $taskTitles. ');
      bullets.add('Top Priorities: ${top3.map((t) => t.title).join(", ")}');
    } else if (remainingTasks.isNotEmpty) {
      sb.write('You have ${remainingTasks.length} tasks scheduled for today. ');
      bullets.add('${remainingTasks.length} tasks scheduled');
    } else {
      sb.write('Your schedule is wide open today. Take a moment to set 3 intentional priorities. ');
      bullets.add('No top priorities locked in yet');
    }

    // 1b. Morning / Afternoon / Evening / Night stack breakdown
    final blockSummaries = <String>[];
    for (final part in DayPart.timeWindows) {
      final partTasks = remainingTasks.where((t) => t.dayPart == part).toList();
      if (partTasks.isNotEmpty) {
        blockSummaries.add('${partTasks.length} in the ${part.displayName}');
        bullets.add('${part.displayName} Block: ${partTasks.map((t) => t.title).take(2).join(", ")}${partTasks.length > 2 ? ' (+${partTasks.length - 2} more)' : ''}');
      }
    }
    if (blockSummaries.isNotEmpty) {
      sb.write('Your day blocks are mapped out: ${blockSummaries.join(', ')}. ');
    }

    // 2. Habits
    final completedCount = todayCompletions.where((c) => c.isCompleted).length;
    sb.write('You have ${scheduledHabits.length} habits on your checklist. ');
    if (completedCount > 0) {
      sb.write('$completedCount are already checked off. ');
    }
    bullets.add('${scheduledHabits.length} daily habits scheduled');

    // 3. Workload reality check
    if (workload.isOverloaded) {
      sb.write('Caution: your planned workload stands at ${workload.totalEstimatedHours.toStringAsFixed(1)} hours, which exceeds your typical daily focus capacity. Consider postponing non-essential tasks during Morning Startup. ');
      bullets.add('Workload Alert: ${workload.totalEstimatedHours.toStringAsFixed(1)}h planned (over capacity)');
    } else {
      sb.write('Your workload is well balanced at ${workload.totalEstimatedHours.toStringAsFixed(1)} hours. ');
      bullets.add('Workload: ${workload.totalEstimatedHours.toStringAsFixed(1)}h (balanced)');
    }

    // 4. Focus Centre Momentum
    final focusSummary = FocusAnalyticsEngine.summarize(
      sessions: focusSessions,
      referenceTime: date,
    );
    if (focusSummary.thisWeek.totalMinutes > 0) {
      sb.write('This week you have already logged ${focusSummary.thisWeek.spokenDuration} of deep focus at rank Level ${focusSummary.rankProfile.level} ${focusSummary.rankProfile.rankTitle}. ');
      bullets.add('Focus Centre: ${focusSummary.thisWeek.formattedDuration} this week • ${focusSummary.rankProfile.rankTitle}');
    }

    // 5. Goals Pace Watch
    if (activeGoals.isNotEmpty) {
      final behindGoals = activeGoals
          .where((g) =>
              g.status == GoalStatus.active &&
              (g.computePaceForecast(referenceDate: date).status == GoalPaceStatus.behind ||
                  g.computePaceForecast(referenceDate: date).status == GoalPaceStatus.overdue))
          .toList();
      if (behindGoals.isNotEmpty) {
        final names = behindGoals.take(2).map((g) => g.title).join(' and ');
        sb.write('Goals behind pace to prioritize today: $names. ');
        bullets.add('Goals Behind Pace: ${behindGoals.map((g) => g.title).take(3).join(", ")}');
      } else {
        sb.write('All ${activeGoals.length} active goals are tracking cleanly on pace. ');
        bullets.add('${activeGoals.length} active goals on pace');
      }
    }

    sb.write('Begin intentionally, protect your attention, and have a fulfilling day.');

    final speech = sb.toString();
    final wordCount = speech.split(' ').length;
    final estimatedSeconds = (wordCount / 2.5).round(); // ~150 words per minute

    return VoiceBriefingScript(
      title: 'Morning Executive Briefing',
      formattedDate: dateStr,
      fullSpeechText: speech,
      estimatedSeconds: estimatedSeconds,
      bulletPoints: bullets,
    );
  }

  /// Generates the evening shutdown audio debrief
  static VoiceBriefingScript generateEveningDebrief({
    required String userName,
    required DateTime date,
    required List<TaskItem> todayTasks,
    required List<Habit> scheduledHabits,
    required List<HabitCompletion> todayCompletions,
    required int notesCreatedToday,
    List<FocusSession> focusSessions = const [],
  }) {
    final dateStr = DateFormat('EEEE, MMMM d').format(date);
    final completedTasks = todayTasks.where((t) => t.isCompleted).length;
    final totalTasks = todayTasks.length;
    final completedHabits = todayCompletions.where((c) => c.isCompleted).length;
    final focusSummary = FocusAnalyticsEngine.summarize(
      sessions: focusSessions,
      referenceTime: date,
    );

    final sb = StringBuffer();
    sb.write('Good evening, $userName. Closing out $dateStr. ');

    final bullets = <String>[];

    // Tasks summary + remaining late blocks
    sb.write('You completed $completedTasks of $totalTasks tasks today. ');
    bullets.add('$completedTasks of $totalTasks tasks completed');
    final nightPending = todayTasks
        .where((t) => !t.isCompleted && (t.dayPart == DayPart.evening || t.dayPart == DayPart.night))
        .toList();
    if (nightPending.isNotEmpty) {
      sb.write('${nightPending.length} evening or night task${nightPending.length == 1 ? '' : 's'} remain if you want a quick wrap-up. ');
    }

    // Focus summary (Day / Week / Month)
    if (focusSummary.today.sessionCount > 0 ||
        focusSummary.thisWeek.sessionCount > 0 ||
        focusSummary.thisMonth.sessionCount > 0) {
      sb.write(
        'Your Focus Centre logged ${focusSummary.today.spokenDuration} today across ${focusSummary.today.sessionCount} sessions',
      );
      if (focusSummary.today.earnedTags.isNotEmpty) {
        sb.write(', earning ${focusSummary.today.earnedTags.join(", ")}');
      }
      sb.write(
        '. Weekly focus stands at ${focusSummary.thisWeek.spokenDuration}, and monthly focus totals ${focusSummary.thisMonth.spokenDuration}. ',
      );
      bullets.add(
        'Deep Focus: ${focusSummary.today.formattedDuration} today • ${focusSummary.thisWeek.formattedDuration} week • ${focusSummary.thisMonth.formattedDuration} month',
      );
    }

    // Habits summary
    sb.write('Habit consistency stands at $completedHabits of ${scheduledHabits.length} checked off. ');
    bullets.add('$completedHabits of ${scheduledHabits.length} habits completed');

    if (notesCreatedToday > 0) {
      sb.write('Your Second Brain captured $notesCreatedToday new notes. ');
      bullets.add('$notesCreatedToday knowledge notes captured');
    }

    sb.write('Unfinished tasks can safely rest until tomorrow. Close your workspace with pride and enjoy a restful evening.');

    final speech = sb.toString();
    final wordCount = speech.split(' ').length;
    final estimatedSeconds = (wordCount / 2.5).round();

    return VoiceBriefingScript(
      title: 'Evening Shutdown Debrief',
      formattedDate: dateStr,
      fullSpeechText: speech,
      estimatedSeconds: estimatedSeconds,
      bulletPoints: bullets,
    );
  }
}
