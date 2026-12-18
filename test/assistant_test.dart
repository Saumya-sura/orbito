import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/assistant/domain/services/assistant_intelligence_engine.dart';
import 'package:orbito/features/assistant/domain/services/natural_language_parser.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/models/goal_milestone.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  group('Smart Assistant Suite - NaturalLanguageParser', () {
    test('extracts date, time, priority, link, and goal title accurately', () {
      final refDate = DateTime(2026, 11, 28); // Saturday
      const input = 'Remind me tomorrow at 3pm to review Kubernetes https://kubernetes.io/docs, high priority, link to DevOps';

      final intent = NaturalLanguageParser.parse(input, referenceDate: refDate);

      expect(intent.plannedDate, DateTime(2026, 11, 29));
      expect(intent.dueTime, '3pm');
      expect(intent.priority, Priority.high);
      expect(intent.urlLink, 'https://kubernetes.io/docs');
      expect(intent.targetGoalTitle, 'DevOps');
      expect(intent.title.contains('review Kubernetes'), isTrue);
    });

    test('extracts urgent priority and relative day counts', () {
      final refDate = DateTime(2026, 11, 28);
      const input = 'Submit tax report in 3 days urgent';

      final intent = NaturalLanguageParser.parse(input, referenceDate: refDate);

      expect(intent.plannedDate, DateTime(2026, 12, 1));
      expect(intent.priority, Priority.urgent);
      expect(intent.title.contains('Submit tax report'), isTrue);
    });

    test('extracts next weekday properly', () {
      final refDate = DateTime(2026, 11, 28); // Saturday
      const input = 'Team retrospective next monday at 10am';

      final intent = NaturalLanguageParser.parse(input, referenceDate: refDate);

      // Next Monday from Sat Nov 28 is Nov 30
      expect(intent.plannedDate.weekday, DateTime.monday);
      expect(intent.dueTime, '10am');
    });

    test('uses defaultPlannedDate when no date word is present, and preserves explicit words relative to today', () {
      final refToday = DateTime(2026, 11, 28);
      final viewingTomorrow = DateTime(2026, 11, 29);

      final implicit = NaturalLanguageParser.parse(
        'Prepare demo slides high',
        referenceDate: refToday,
        defaultPlannedDate: viewingTomorrow,
      );
      expect(implicit.plannedDate, viewingTomorrow);

      final explicitToday = NaturalLanguageParser.parse(
        'Pay electricity bill today',
        referenceDate: refToday,
        defaultPlannedDate: viewingTomorrow,
      );
      expect(explicitToday.plannedDate, refToday);

      final explicitTomorrow = NaturalLanguageParser.parse(
        'Call Alex tomorrow at 4pm',
        referenceDate: refToday,
        defaultPlannedDate: viewingTomorrow,
      );
      expect(explicitTomorrow.plannedDate, viewingTomorrow);
    });
  });

  group('Smart Assistant Suite - WorkloadRealityEvaluation', () {
    test('marks day as balanced when planned hours are within capacity', () {
      final tasks = [
        TaskItem(
          id: 't1',
          title: 'Review PRs',
          plannedDate: '2026-11-28',
          estimatedDurationMinutes: 60,
          createdAt: DateTime(2026, 11, 28),
        ),
        TaskItem(
          id: 't2',
          title: 'Write unit tests',
          plannedDate: '2026-11-28',
          estimatedDurationMinutes: 90,
          createdAt: DateTime(2026, 11, 28),
        ),
      ];

      final evaluation = AssistantIntelligenceEngine.evaluateMorningWorkload(
        todayTasks: tasks,
        historicalCapacityHours: 4.5,
      );

      expect(evaluation.isOverloaded, isFalse);
      expect(evaluation.totalEstimatedHours, 2.5);
    });

    test('flags overloaded day when planned hours exceed 135% of capacity', () {
      final tasks = [
        TaskItem(
          id: 't1',
          title: 'Architecture refactor',
          plannedDate: '2026-11-28',
          estimatedDurationMinutes: 240, // 4 hrs
          createdAt: DateTime(2026, 11, 28),
        ),
        TaskItem(
          id: 't2',
          title: 'Client migration call',
          plannedDate: '2026-11-28',
          estimatedDurationMinutes: 180, // 3 hrs
          createdAt: DateTime(2026, 11, 28),
        ),
      ];

      final evaluation = AssistantIntelligenceEngine.evaluateMorningWorkload(
        todayTasks: tasks,
        historicalCapacityHours: 4.5,
      );

      expect(evaluation.isOverloaded, isTrue);
      expect(evaluation.totalEstimatedHours, 7.0);
      expect(evaluation.recommendation.contains('exceeds your typical daily focus capacity'), isTrue);
    });
  });

  group('Smart Assistant Suite - ReadLaterResurfacer', () {
    test('identifies stale read-later notes older than 7 days with web links', () {
      final oldDate = DateTime.now().subtract(const Duration(days: 12));
      final recentDate = DateTime.now().subtract(const Duration(days: 2));

      final notes = [
        Note(
          id: 'n1',
          title: 'Distributed Systems Paper',
          content: 'Important paper at https://arxiv.org/abs/12345 to read.',
          createdAt: oldDate,
          updatedAt: oldDate,
        ),
        Note(
          id: 'n2',
          title: 'Fresh note',
          content: 'Just saved https://flutter.dev',
          createdAt: recentDate,
          updatedAt: recentDate,
        ),
        Note(
          id: 'n3',
          title: 'Archived stale link',
          content: 'https://example.com',
          isArchived: true,
          createdAt: oldDate,
          updatedAt: oldDate,
        ),
      ];

      final stale = AssistantIntelligenceEngine.findStaleReadLaterItems(
        notes: notes,
        staleThresholdDays: 7,
      );

      expect(stale.length, 1);
      expect(stale.first.note.id, 'n1');
      expect(stale.first.daysStale, 12);
    });
  });

  group('Smart Assistant Suite - HabitFrictionDetective', () {
    test('diagnoses habits skipped >= 3 times in 14 days without shame', () {
      final habit = Habit(
        id: 'h1',
        title: 'Morning Yoga',
        startDate: DateTime(2026, 11, 1),
        frequencyType: FrequencyType.daily,
        createdAt: DateTime(2026, 11, 1),
      );

      // Only 8 completions out of 14 days -> 6 skips
      final completions = <HabitCompletion>[];
      for (int i = 0; i < 8; i++) {
        final d = DateTime.now().subtract(Duration(days: i));
        final dStr = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        completions.add(HabitCompletion(
          id: 'c_$i',
          habitId: 'h1',
          completionDate: dStr,
          status: 'completed',
          completedAt: d,
        ));
      }

      final diagnostics = AssistantIntelligenceEngine.diagnoseHabitFriction(
        habits: [habit],
        completions: completions,
        lookbackDays: 14,
      );

      expect(diagnostics.length, 1);
      expect(diagnostics.first.skipCountPast14Days >= 3, isTrue);
      expect(diagnostics.first.adjustmentSuggestion.isNotEmpty, isTrue);
    });
  });

  group('Smart Assistant Suite - WeeklyFocusContract', () {
    test('drafts 3 non-negotiable strategic anchors for the upcoming week', () {
      final goals = [
        Goal(
          id: 'g1',
          title: 'Launch Orbito v1',
          timeframe: GoalTimeframe.monthly,
          targetDate: DateTime(2026, 11, 30),
          milestones: const [
            GoalMilestone(id: 'm1', goalId: 'g1', title: 'Complete Supabase schema', isCompleted: true),
            GoalMilestone(id: 'm2', goalId: 'g1', title: 'Polish Quiet Luxury UI', isCompleted: false),
          ],
          createdAt: DateTime(2026, 11, 1),
          updatedAt: DateTime(2026, 11, 1),
        ),
        Goal(
          id: 'g2',
          title: 'Master Dart Macros',
          timeframe: GoalTimeframe.monthly,
          targetDate: DateTime(2026, 11, 30),
          createdAt: DateTime(2026, 11, 1),
          updatedAt: DateTime(2026, 11, 1),
        ),
      ];

      final contract = AssistantIntelligenceEngine.draftWeeklyFocusContract(
        activeGoals: goals,
        pendingTasks: [],
      );

      expect(contract.strategicOutcomes.length, 3);
      expect(contract.strategicOutcomes.first.contains('Polish Quiet Luxury UI'), isTrue);
      expect(contract.isApproved, isFalse);
    });
  });
}
