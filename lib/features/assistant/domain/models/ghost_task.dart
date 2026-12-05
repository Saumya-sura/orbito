import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/shared/models/common_enums.dart';

class GhostTaskItem {
  final TaskItem originalTask;
  final int postponedCount;
  final String frictionDiagnosis;
  final String microStarterAction;

  const GhostTaskItem({
    required this.originalTask,
    required this.postponedCount,
    required this.frictionDiagnosis,
    required this.microStarterAction,
  });

  /// 1. Slices task into a 10-minute micro-starter
  TaskItem createMicroStarter() {
    return originalTask.copyWith(
      title: '10m Starter: ${originalTask.title}',
      estimatedDurationMinutes: 10,
      postponedCount: 0,
      description: 'Micro-starter to break procrastination inertia.\nOriginal: ${originalTask.description ?? ""}',
    );
  }

  /// 2. Relegates to Someday/Maybe Backlog
  TaskItem relegateToSomeday(String futureDateStr) {
    return originalTask.copyWith(
      plannedDate: futureDateStr,
      isTopPriority: false,
      priority: Priority.low,
      postponedCount: 0,
    );
  }
}

class GhostTaskDetector {
  /// Scans tasks and isolates those postponed 3 or more times
  static List<GhostTaskItem> detectGhostTasks(List<TaskItem> tasks, {int threshold = 3}) {
    final List<GhostTaskItem> results = [];

    for (final t in tasks) {
      if (!t.isCompleted && t.postponedCount >= threshold) {
        String diagnosis = 'Repeatedly deferred ${t.postponedCount} times. Probable scope ambiguity or resistance.';
        if (t.estimatedDurationMinutes > 120) {
          diagnosis = 'High duration (${t.estimatedDurationMinutes}m) creates psychological resistance. Needs slicing.';
        } else if (t.priority == Priority.low) {
          diagnosis = 'Low urgency task competing against high priorities. Candidates for Someday backlog.';
        }

        results.add(GhostTaskItem(
          originalTask: t,
          postponedCount: t.postponedCount,
          frictionDiagnosis: diagnosis,
          microStarterAction: 'Spend 10 minutes drafting first step of "${t.title}"',
        ));
      }
    }

    results.sort((a, b) => b.postponedCount.compareTo(a.postponedCount));
    return results;
  }
}
