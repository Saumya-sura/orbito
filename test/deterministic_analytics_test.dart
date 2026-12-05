import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/planner/domain/models/routine_models.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/insights/domain/services/deterministic_analytics_engine.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  group('Deterministic Analytics Engine Tests', () {
    test('Identifies frequently postponed tasks accurately', () {
      final tasks = [
        TaskItem(
          id: 't1',
          title: 'DSA Graph practice',
          plannedDate: '2026-11-28',
          postponedCount: 3,
          createdAt: DateTime(2026, 11, 20),
        ),
        TaskItem(
          id: 't2',
          title: 'Quick email reply',
          plannedDate: '2026-11-28',
          postponedCount: 0,
          createdAt: DateTime(2026, 11, 28),
        ),
      ];

      final metrics = DeterministicAnalyticsEngine.analyze(
        habits: [],
        completions: [],
        tasks: tasks,
        morningRoutines: [],
        eveningRoutines: [],
        lookbackDays: 7,
      );

      expect(metrics.frequentlyPostponedTasks.length, 1);
      expect(metrics.frequentlyPostponedTasks.first.title, 'DSA Graph practice');
    });

    test('Computes planning correlation between morning routine days and task completion', () {
      final morningRoutines = [
        const MorningStartup(
          id: 'm1',
          routineDate: '2026-11-27',
          isCompleted: true,
        ),
      ];

      final tasks = [
        TaskItem(
          id: 't1',
          title: 'Task on planned day',
          plannedDate: '2026-11-27',
          status: TaskStatus.completed,
          createdAt: DateTime(2026, 11, 27),
        ),
        TaskItem(
          id: 't2',
          title: 'Task on unplanned day',
          plannedDate: '2026-11-26',
          status: TaskStatus.notStarted,
          createdAt: DateTime(2026, 11, 26),
        ),
      ];

      final metrics = DeterministicAnalyticsEngine.analyze(
        habits: [],
        completions: [],
        tasks: tasks,
        morningRoutines: morningRoutines,
        eveningRoutines: [],
        lookbackDays: 7,
      );

      expect(metrics.taskCompletionOnPlannedDays, 100.0);
      expect(metrics.taskCompletionOnUnplannedDays, 0.0);
    });
  });
}
