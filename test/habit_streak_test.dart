import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/habits/domain/services/streak_calculator.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  group('StreakCalculator and Habit Schedule Tests', () {
    final testHabit = Habit(
      id: 'test_habit_1',
      title: 'Daily Exercise',
      frequencyType: FrequencyType.daily,
      startDate: DateTime(2026, 11, 1),
      createdAt: DateTime(2026, 11, 1),
    );

    test('Habit is scheduled correctly on daily vs weekdays', () {
      final weekdayHabit = Habit(
        id: 'test_habit_2',
        title: 'Work Coding',
        frequencyType: FrequencyType.weekdays,
        startDate: DateTime(2026, 11, 1),
        createdAt: DateTime(2026, 11, 1),
      );

      // Friday Nov 27, 2026 (weekday = 5)
      expect(weekdayHabit.isScheduledOn(DateTime(2026, 11, 27)), isTrue);
      // Saturday Nov 28, 2026 (weekday = 6)
      expect(weekdayHabit.isScheduledOn(DateTime(2026, 11, 28)), isFalse);
    });

    test('Streak calculation counts consecutive days properly', () {
      final completions = [
        HabitCompletion(
          id: 'c1',
          habitId: 'test_habit_1',
          completionDate: '2026-11-26',
          completedAt: DateTime(2026, 11, 26),
        ),
        HabitCompletion(
          id: 'c2',
          habitId: 'test_habit_1',
          completionDate: '2026-11-27',
          completedAt: DateTime(2026, 11, 27),
        ),
        HabitCompletion(
          id: 'c3',
          habitId: 'test_habit_1',
          completionDate: '2026-11-28',
          completedAt: DateTime(2026, 11, 28),
        ),
      ];

      final streak = StreakCalculator.calculateCurrentStreak(
        habit: testHabit,
        completions: completions,
        referenceDate: DateTime(2026, 11, 28),
      );

      expect(streak, 3);
    });

    test('Streak breaks if a scheduled day is skipped', () {
      final completions = [
        HabitCompletion(
          id: 'c1',
          habitId: 'test_habit_1',
          completionDate: '2026-11-25',
          completedAt: DateTime(2026, 11, 25),
        ),
        // 2026-11-26 was skipped!
        HabitCompletion(
          id: 'c2',
          habitId: 'test_habit_1',
          completionDate: '2026-11-27',
          completedAt: DateTime(2026, 11, 27),
        ),
        HabitCompletion(
          id: 'c3',
          habitId: 'test_habit_1',
          completionDate: '2026-11-28',
          completedAt: DateTime(2026, 11, 28),
        ),
      ];

      final currentStreak = StreakCalculator.calculateCurrentStreak(
        habit: testHabit,
        completions: completions,
        referenceDate: DateTime(2026, 11, 28),
      );
      expect(currentStreak, 2);

      final longestStreak = StreakCalculator.calculateLongestStreak(
        habit: testHabit,
        completions: completions,
      );
      expect(longestStreak, 2);
    });

    test('Heatmap maps completed, missed, and rest days accurately', () {
      final completions = [
        HabitCompletion(
          id: 'c1',
          habitId: 'test_habit_1',
          completionDate: '2026-11-28',
          completedAt: DateTime(2026, 11, 28),
        ),
      ];

      final heatmap = StreakCalculator.getHeatmapData(
        habit: testHabit,
        completions: completions,
        days: 7,
        referenceDate: DateTime(2026, 11, 30),
      );

      expect(heatmap.length, 7);
      expect(heatmap['2026-11-28'], 2); // Completed
    });

    test('computePeriodSummary ranks top streak habits accurately for week and month', () {
      final h1 = Habit(
        id: 'h_meditate',
        title: 'Meditate',
        startDate: DateTime(2026, 11, 1),
        createdAt: DateTime(2026, 11, 1),
      );
      final h2 = Habit(
        id: 'h_read',
        title: 'Read 20 Pages',
        startDate: DateTime(2026, 11, 1),
        createdAt: DateTime(2026, 11, 1),
      );

      final ref = DateTime(2026, 12, 3); // Thursday, Dec 3, 2026 (Week starts Mon Nov 30)
      final completions = [
        // Meditate completed all 4 days Mon..Thu -> peak 4d streak
        for (final d in ['2026-11-30', '2026-12-01', '2026-12-02', '2026-12-03'])
          HabitCompletion(id: 'm_$d', habitId: 'h_meditate', completionDate: d, completedAt: ref),
        // Read completed only Mon & Thu -> peak 1d streak
        for (final d in ['2026-11-30', '2026-12-03'])
          HabitCompletion(id: 'r_$d', habitId: 'h_read', completionDate: d, completedAt: ref),
      ];

      final weekly = StreakCalculator.computePeriodSummary(
        habits: [h2, h1],
        allCompletions: completions,
        isMonthly: false,
        referenceDate: ref,
      );

      expect(weekly.topStreakHabit?.habit.id, 'h_meditate');
      expect(weekly.leaderboard.first.longestStreakInPeriod, 4);
      expect(weekly.leaderboard.last.longestStreakInPeriod, 1);
      expect(weekly.perfectDaysCount, 2); // Nov 30 & Dec 3 had both done

      final monthly = StreakCalculator.computePeriodSummary(
        habits: [h2, h1],
        allCompletions: completions,
        isMonthly: true,
        referenceDate: ref,
      );
      expect(monthly.periodLabel, 'December 2026');
      expect(monthly.topStreakHabit?.habit.id, 'h_meditate');
      expect(monthly.leaderboard.first.completedDays, 3); // Dec 1, 2, 3
    });

    test('getMonthlyCalendarHeatmap computes daily completion ratios and habit lists', () {
      final h1 = Habit(
        id: 'h_1',
        title: 'Deep Work',
        startDate: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      );
      final h2 = Habit(
        id: 'h_2',
        title: 'Workout',
        startDate: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      );

      final ref = DateTime(2026, 12, 3);
      final completions = [
        HabitCompletion(id: 'c1', habitId: 'h_1', completionDate: '2026-12-01', completedAt: ref),
        HabitCompletion(id: 'c2', habitId: 'h_2', completionDate: '2026-12-01', completedAt: ref),
        HabitCompletion(id: 'c3', habitId: 'h_1', completionDate: '2026-12-02', completedAt: ref),
      ];

      final cal = StreakCalculator.getMonthlyCalendarHeatmap(
        habits: [h1, h2],
        allCompletions: completions,
        year: 2026,
        month: 12,
        referenceDate: ref,
      );

      expect(cal.length, 31);
      expect(cal[1]?.completedCount, 2);
      expect(cal[1]?.ratio, 1.0);
      expect(cal[2]?.completedCount, 1);
      expect(cal[2]?.missedHabitTitles, ['Workout']);
      expect(cal[10]?.isFuture, isTrue);
    });
  });
}
