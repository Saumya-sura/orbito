import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/assistant/domain/models/smart_reminder.dart';
import 'package:orbito/features/assistant/domain/models/weekly_focus_contract.dart';
import 'package:orbito/features/assistant/domain/services/natural_language_parser.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/models/goal_milestone.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/insights/domain/models/ai_report.dart';
import 'package:orbito/features/knowledge_base/domain/models/folder.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/planner/domain/models/routine_models.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  group('NaturalLanguageParser regressions', () {
    test('strips bare am/pm times and priority modifiers from task titles', () {
      final ref = DateTime(2026, 12, 2, 9, 0);
      final qaIntent = NaturalLanguageParser.parse(
        'Finish QA verification tomorrow 5pm high',
        referenceDate: ref,
      );
      expect(qaIntent.title, 'Finish QA verification');
      expect(qaIntent.dueTime, '5pm');
      expect(qaIntent.priority, Priority.high);
      expect(qaIntent.plannedDate.day, 3);

      final telemetryIntent = NaturalLanguageParser.parse(
        'Add task review browser telemetry tomorrow 10am high',
        referenceDate: ref,
      );
      expect(telemetryIntent.title, 'review browser telemetry');
      expect(telemetryIntent.dueTime, '10am');
      expect(telemetryIntent.priority, Priority.high);
      expect(telemetryIntent.plannedDate.day, 3);
    });
  });

  group('Hardened Hive dynamic Map.fromMap deserialization', () {
    test('HabitCompletion.fromMap backfills deterministic id when missing', () {
      final raw = <String, dynamic>{
        'habit_id': 'habit_123',
        'completion_date': '2026-12-02',
        'status': 'completed',
        'completed_at': '2026-12-02T08:00:00Z',
      };

      final completion = HabitCompletion.fromMap(raw);
      expect(completion.id, 'habit_123_2026-12-02');
      expect(completion.habitId, 'habit_123');
      expect(completion.completionDate, '2026-12-02');
      expect(completion.status, 'completed');
    });

    test('all core domain models tolerate null/missing Hive map fields', () {
      final emptyMap = <String, dynamic>{};

      final habit = Habit.fromMap(<String, dynamic>{
        'id': null,
        'title': null,
        'scheduled_days': <dynamic>[1, '3', 5],
      });
      expect(habit.scheduledDays, [1, 3, 5]);

      final report = AiReport.fromMap(emptyMap);
      expect(report.rawSummary, isA<String>());

      final subtask = TaskSubtask.fromMap(emptyMap);
      expect(subtask.isCompleted, isFalse);

      final task = TaskItem.fromMap(emptyMap);
      expect(task.subtasks, isEmpty);

      final completedTask = task.copyWith(
        completedAt: DateTime(2026, 12, 2, 12, 0),
      );
      expect(completedTask.completedAt, isNotNull);
      final reopenedTask = completedTask.copyWith(clearCompletedAt: true);
      expect(reopenedTask.completedAt, isNull);

      final milestone = GoalMilestone.fromMap(emptyMap);
      expect(milestone.isCompleted, isFalse);

      final goal = Goal.fromMap(emptyMap);
      expect(goal.milestones, isEmpty);

      final note = Note.fromMap(emptyMap);
      expect(note.tags, isEmpty);

      final folder = NoteFolder.fromMap(emptyMap);
      expect(folder.id, isA<String>());

      final morning = MorningStartup.fromMap(emptyMap);
      expect(morning.topPriorityTaskIds, isEmpty);

      final evening = EveningShutdown.fromMap(emptyMap);
      expect(evening.tomorrowPriorityTaskIds, isEmpty);

      final reminder = SmartReminder.fromMap(emptyMap);
      expect(reminder.id, isA<String>());

      final contract = WeeklyFocusContract.fromMap(emptyMap);
      expect(contract.strategicOutcomes, isEmpty);
    });
  });
}
