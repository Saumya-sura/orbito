import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/models/goal_milestone.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  group('Goals and Milestones Tests', () {
    test('calculateEffectiveProgress computes milestone percentages accurately', () {
      final goal = Goal(
        id: 'g1',
        title: 'Master Supabase Architecture',
        timeframe: GoalTimeframe.monthly,
        targetDate: DateTime(2026, 12, 31),
        milestones: const [
          GoalMilestone(id: 'm1', goalId: 'g1', title: 'Complete RLS policies', isCompleted: true),
          GoalMilestone(id: 'm2', goalId: 'g1', title: 'Write Edge Functions', isCompleted: true),
          GoalMilestone(id: 'm3', goalId: 'g1', title: 'Test Gemini integration', isCompleted: false),
          GoalMilestone(id: 'm4', goalId: 'g1', title: 'Setup database triggers', isCompleted: false),
        ],
        createdAt: DateTime(2026, 11, 28),
        updatedAt: DateTime(2026, 11, 28),
      );

      // 2 of 4 milestones completed => exactly 50%
      expect(goal.calculateEffectiveProgress(), 50);
    });

    test('Goal without milestones preserves explicit progress percentage', () {
      final goal = Goal(
        id: 'g2',
        title: 'Read 2 Books',
        timeframe: GoalTimeframe.weekly,
        targetDate: DateTime(2026, 12, 5),
        progressPercentage: 75,
        milestones: const [],
        createdAt: DateTime(2026, 11, 28),
        updatedAt: DateTime(2026, 11, 28),
      );

      expect(goal.calculateEffectiveProgress(), 75);
    });

    test('computePaceForecast classifies ahead, behind, overdue, and completed goals', () {
      final ref = DateTime(2026, 12, 10);

      final ahead = Goal(
        id: 'g_ahead',
        title: 'Launch MVP',
        timeframe: GoalTimeframe.monthly,
        targetDate: DateTime(2026, 12, 30),
        milestones: const [
          GoalMilestone(id: '1', goalId: 'g_ahead', title: 'M1', isCompleted: true),
          GoalMilestone(id: '2', goalId: 'g_ahead', title: 'M2', isCompleted: true),
          GoalMilestone(id: '3', goalId: 'g_ahead', title: 'M3', isCompleted: true),
          GoalMilestone(id: '4', goalId: 'g_ahead', title: 'M4', isCompleted: false),
        ],
        createdAt: DateTime(2026, 12, 1),
        updatedAt: ref,
      ).computePaceForecast(referenceDate: ref);
      expect(ahead.status, GoalPaceStatus.ahead);
      expect(ahead.badgeLabel, startsWith('Ahead +'));

      final behind = Goal(
        id: 'g_behind',
        title: 'Finish Course',
        timeframe: GoalTimeframe.monthly,
        targetDate: DateTime(2026, 12, 17),
        milestones: const [
          GoalMilestone(id: '1', goalId: 'g_behind', title: 'M1', isCompleted: false),
          GoalMilestone(id: '2', goalId: 'g_behind', title: 'M2', isCompleted: false),
          GoalMilestone(id: '3', goalId: 'g_behind', title: 'M3', isCompleted: false),
        ],
        createdAt: DateTime(2026, 12, 1),
        updatedAt: ref,
      ).computePaceForecast(referenceDate: ref);
      expect(behind.status, GoalPaceStatus.behind);
      expect(behind.milestonesPerWeekNeeded, closeTo(3.0, 0.05));
      expect(behind.badgeLabel, 'Needs 3.0/wk');

      final overdue = Goal(
        id: 'g_overdue',
        title: 'Old Deadline',
        timeframe: GoalTimeframe.weekly,
        targetDate: DateTime(2026, 12, 7),
        progressPercentage: 40,
        createdAt: DateTime(2026, 12, 1),
        updatedAt: ref,
      ).computePaceForecast(referenceDate: ref);
      expect(overdue.status, GoalPaceStatus.overdue);
      expect(overdue.badgeLabel, 'Overdue 3d');

      final done = Goal(
        id: 'g_done',
        title: 'Shipped',
        timeframe: GoalTimeframe.weekly,
        targetDate: DateTime(2026, 12, 15),
        progressPercentage: 100,
        status: GoalStatus.completed,
        createdAt: DateTime(2026, 12, 1),
        updatedAt: ref,
      ).computePaceForecast(referenceDate: ref);
      expect(done.status, GoalPaceStatus.completed);
      expect(done.badgeLabel, 'Completed');
    });

    test('GoalTimeframe.custom supports arbitrary N-day goals and serializes cleanly', () {
      final created = DateTime(2026, 12, 1);
      final sprintGoal = Goal(
        id: 'g_sprint_15',
        title: '15-Day Algo Sprint',
        timeframe: GoalTimeframe.custom,
        targetDate: DateTime(2026, 12, 16),
        milestones: const [
          GoalMilestone(id: 'm1', goalId: 'g_sprint_15', title: 'Graphs', isCompleted: true),
          GoalMilestone(id: 'm2', goalId: 'g_sprint_15', title: 'DP', isCompleted: false),
          GoalMilestone(id: 'm3', goalId: 'g_sprint_15', title: 'Trees', isCompleted: false),
        ],
        createdAt: created,
        updatedAt: created,
      );

      expect(sprintGoal.totalSpanDays, 15);
      final serialized = sprintGoal.toMap();
      expect(serialized['timeframe'], 'custom');

      final restored = Goal.fromMap(serialized);
      expect(restored.timeframe, GoalTimeframe.custom);
      expect(restored.totalSpanDays, 15);

      final forecast = restored.computePaceForecast(referenceDate: DateTime(2026, 12, 6));
      expect(forecast.daysRemaining, 10);
      expect(forecast.status, GoalPaceStatus.onTrack);
    });
  });
}
