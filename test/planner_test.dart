import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/planner/domain/models/routine_models.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  group('Planner and Routine Tests', () {
    test('TaskItem subtasks and status transitions work correctly', () {
      final task = TaskItem(
        id: 't1',
        title: 'Learn Kubernetes Deployment',
        plannedDate: '2026-11-28',
        priority: Priority.high,
        status: TaskStatus.notStarted,
        subtasks: const [
          TaskSubtask(id: 's1', title: 'Read Pod spec', isCompleted: false),
          TaskSubtask(id: 's2', title: 'Write deployment YAML', isCompleted: false),
        ],
        createdAt: DateTime(2026, 11, 28),
      );

      expect(task.isCompleted, isFalse);
      expect(task.subtasks.length, 2);

      // Complete 1 subtask
      final updatedSubtasks = task.subtasks.map((s) => s.id == 's1' ? s.copyWith(isCompleted: true) : s).toList();
      final updatedTask = task.copyWith(subtasks: updatedSubtasks);

      expect(updatedTask.subtasks.first.isCompleted, isTrue);
      expect(updatedTask.subtasks.last.isCompleted, isFalse);
    });

    test('Tomorrow task rescheduling isolates planned date and increments postponedCount', () {
      final todayTask = TaskItem(
        id: 't2',
        title: 'Refactor Auth Bloc',
        plannedDate: '2026-11-28',
        postponedCount: 0,
        isTopPriority: true,
        createdAt: DateTime(2026, 11, 28),
      );

      // Reschedule to tomorrow
      final tomorrowTask = todayTask.copyWith(
        plannedDate: '2026-11-29',
        postponedCount: todayTask.postponedCount + 1,
        isTopPriority: false,
      );

      expect(todayTask.plannedDate, '2026-11-28');
      expect(tomorrowTask.plannedDate, '2026-11-29');
      expect(tomorrowTask.postponedCount, 1);
      expect(tomorrowTask.isTopPriority, isFalse);
    });

    test('MorningStartup and EveningShutdown record completion accurately', () {
      final morning = MorningStartup(
        id: 'm1',
        routineDate: '2026-11-28',
        intention: 'Focus deeply without distraction.',
        topPriorityTaskIds: const ['t1', 't2'],
        isCompleted: true,
        completedAt: DateTime(2026, 11, 28, 8, 30),
      );

      expect(morning.isCompleted, isTrue);
      expect(morning.topPriorityTaskIds.length, 2);

      final evening = EveningShutdown(
        id: 'e1',
        routineDate: '2026-11-28',
        biggestAchievement: 'Shipped foundational planning architecture.',
        gratitude: 'Peaceful deep work state.',
        isCompleted: true,
        completedAt: DateTime(2026, 11, 28, 21, 45),
      );

      expect(evening.isCompleted, isTrue);
      expect(evening.biggestAchievement, isNotNull);
    });
  });
}
