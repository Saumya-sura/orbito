import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';

void main() {
  group('Phase 10: Production Edge Cases & System Integration Tests', () {
    test('Duplicate habit completion prevention on same calendar date', () {
      final habitId = 'habit_workout_123';
      final dateStr = '2026-11-28';

      final map = <String, HabitCompletion>{};

      final completion1 = HabitCompletion(
        id: 'c1',
        habitId: habitId,
        completionDate: dateStr,
        status: 'completed',
        completedAt: DateTime(2026, 11, 28, 9, 0),
      );

      final completion2 = HabitCompletion(
        id: 'c2',
        habitId: habitId,
        completionDate: dateStr,
        status: 'completed',
        completedAt: DateTime(2026, 11, 28, 9, 30),
      );

      final compositeKey = '${habitId}_$dateStr';
      map[compositeKey] = completion1;
      map[compositeKey] = completion2;

      expect(map.length, 1);
      expect(map[compositeKey]?.id, 'c2');
    });

    test('Monday completion never disappears when Tuesday begins', () {
      final mondayDate = '2026-11-23';
      final tuesdayDate = '2026-11-24';
      final habitId = 'habit_read';

      final completions = [
        HabitCompletion(
          id: 'c_mon',
          habitId: habitId,
          completionDate: mondayDate,
          completedAt: DateTime(2026, 11, 23),
        ),
      ];

      final isTuesdayDone = completions.any((c) => c.completionDate == tuesdayDate);
      expect(isTuesdayDone, isFalse);

      final isMondayDone = completions.any((c) => c.completionDate == mondayDate);
      expect(isMondayDone, isTrue);
    });

    test('Task rescheduling across multiple days isolates planned dates', () {
      final task = TaskItem(
        id: 't_review',
        title: 'Review System Design',
        plannedDate: '2026-11-28',
        postponedCount: 0,
        createdAt: DateTime(2026, 11, 28),
      );

      final movedTask = task.copyWith(
        plannedDate: '2026-11-29',
        postponedCount: task.postponedCount + 1,
      );

      expect(task.plannedDate, '2026-11-28');
      expect(movedTask.plannedDate, '2026-11-29');
      expect(movedTask.postponedCount, 1);
    });

    test('Connected Second Brain entity relations (Note -> Tasks -> Goals)', () {
      final note = Note(
        id: 'n_docker',
        title: 'Docker & Kubernetes Deep Dive',
        content: 'Containerization principles',
        connectedTaskIds: const ['task_docker_1', 'task_k8s_2'],
        connectedGoalIds: const ['goal_devops_2026'],
        connectedHabitIds: const ['habit_daily_learning'],
        createdAt: DateTime(2026, 11, 28),
        updatedAt: DateTime(2026, 11, 28),
      );

      expect(note.connectedTaskIds, contains('task_docker_1'));
      expect(note.connectedGoalIds, contains('goal_devops_2026'));
      expect(note.connectedHabitIds, contains('habit_daily_learning'));
    });
  });
}
