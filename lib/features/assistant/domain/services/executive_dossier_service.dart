import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';

class ExecutiveDossier {
  final String taskId;
  final String taskTitle;
  final String progressBullet;
  final String secondBrainBullet;
  final String strategicAlignmentBullet;
  final String spokenBriefing;
  final int totalSubtasks;
  final int completedSubtasks;
  final String? nextSubtaskTitle;

  const ExecutiveDossier({
    required this.taskId,
    required this.taskTitle,
    required this.progressBullet,
    required this.secondBrainBullet,
    required this.strategicAlignmentBullet,
    required this.spokenBriefing,
    required this.totalSubtasks,
    required this.completedSubtasks,
    this.nextSubtaskTitle,
  });
}

class ExecutiveDossierService {
  /// Compiles a zero-ramp-up 3-bullet dossier for any task
  static ExecutiveDossier compileDossier({
    required TaskItem task,
    required List<Note> allNotes,
    required List<Goal> allGoals,
  }) {
    // 1. Progress & Subtasks
    final totalSubs = task.subtasks.length;
    final completedSubs = task.subtasks.where((s) => s.isCompleted).length;
    final nextSub = task.subtasks.where((s) => !s.isCompleted).isNotEmpty
        ? task.subtasks.firstWhere((s) => !s.isCompleted).title
        : null;

    String progressBullet = 'No subtasks specified. Ready for fresh execution.';
    if (totalSubs > 0) {
      if (nextSub != null) {
        progressBullet = 'Completed $completedSubs of $totalSubs subtasks. Immediate next step: "$nextSub".';
      } else {
        progressBullet = 'All $totalSubs subtasks completed. Ready for final review.';
      }
    }

    // 2. Second Brain Context
    String secondBrainBullet = 'No linked Second Brain workspace note.';
    Note? matchedNote;
    for (final note in allNotes) {
      if (note.connectedTaskIds.contains(task.id) ||
          note.title.toLowerCase().contains(task.title.toLowerCase()) ||
          task.title.toLowerCase().contains(note.title.toLowerCase())) {
        matchedNote = note;
        break;
      }
    }

    if (matchedNote != null) {
      final lines = matchedNote.content.split('\n').where((l) => l.trim().isNotEmpty && !l.startsWith('#')).toList();
      final snippet = lines.isNotEmpty ? lines.first : matchedNote.title;
      final clean = snippet.length > 90 ? '${snippet.substring(0, 90)}...' : snippet;
      secondBrainBullet = 'Second Brain note "${matchedNote.title}": $clean';
    }

    // 3. Strategic Alignment
    String strategicBullet = 'Stand-alone tactical task (no direct goal link).';
    if (task.connectedGoalId != null) {
      for (final g in allGoals) {
        if (g.id == task.connectedGoalId) {
          final incompleteMilestone = g.milestones.where((m) => !m.isCompleted).isNotEmpty
              ? g.milestones.firstWhere((m) => !m.isCompleted).title
              : null;

          if (incompleteMilestone != null) {
            strategicBullet = 'Advances ${g.timeframe.name} Goal "${g.title}" (Unlocks milestone: "$incompleteMilestone").';
          } else {
            strategicBullet = 'Advances ${g.timeframe.name} Goal "${g.title}" (Currently at ${g.progressPercentage}%).';
          }
          break;
        }
      }
    }

    // Spoken Briefing
    final spoken = StringBuffer();
    spoken.write('Context dossier for "${task.title}". ');
    if (nextSub != null) {
      spoken.write('Immediate next action is to $nextSub. ');
    }
    if (matchedNote != null) {
      spoken.write('Relevant notes available from your Second Brain. ');
    }
    if (task.connectedGoalId != null) {
      spoken.write('Directly advances your strategic goal. ');
    }
    spoken.write('Zero ramp-up friction. Ready for deep focus.');

    return ExecutiveDossier(
      taskId: task.id,
      taskTitle: task.title,
      progressBullet: progressBullet,
      secondBrainBullet: secondBrainBullet,
      strategicAlignmentBullet: strategicBullet,
      spokenBriefing: spoken.toString(),
      totalSubtasks: totalSubs,
      completedSubtasks: completedSubs,
      nextSubtaskTitle: nextSub,
    );
  }
}
