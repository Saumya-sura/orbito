import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/shared/models/common_enums.dart';

class NextBestActionRecommendation {
  final TaskItem recommendedTask;
  final String headline;
  final String rationale;
  final int targetSprintMinutes;
  final String impactBadge; // 'HIGHEST STRATEGIC LEVERAGE', 'QUICK WIN', 'FOCUS ANCHOR'

  const NextBestActionRecommendation({
    required this.recommendedTask,
    required this.headline,
    required this.rationale,
    required this.targetSprintMinutes,
    required this.impactBadge,
  });
}

class NextBestActionEngine {
  /// Evaluates pending tasks and recommends the single best next action right now
  static NextBestActionRecommendation? computeNextBestAction({
    required List<TaskItem> todayTasks,
    int? currentAvailableWindowMinutes,
    int currentHour = 14,
  }) {
    final pending = todayTasks.where((t) => !t.isCompleted).toList();
    if (pending.isEmpty) return null;

    final window = currentAvailableWindowMinutes ?? 45;

    // Score each candidate task
    TaskItem? bestTask;
    double highestScore = -1.0;
    String badge = 'FOCUS ANCHOR';
    String rationale = '';

    for (final task in pending) {
      double score = 0.0;

      // 1. Priority scoring
      if (task.isTopPriority) score += 40.0;
      if (task.priority == Priority.urgent) score += 35.0;
      if (task.priority == Priority.high) score += 25.0;
      if (task.priority == Priority.medium) score += 15.0;

      // 2. Goal alignment bonus
      if (task.connectedGoalId != null) {
        score += 20.0;
      }

      // 3. Time-window fit
      final dur = task.estimatedDurationMinutes;
      if (dur <= window) {
        score += 25.0; // Perfect fit in open window
      } else if (dur <= window * 1.5) {
        score += 10.0;
      }

      // 4. Circadian fit (morning vs afternoon)
      if (currentHour < 13 && (task.isTopPriority || task.priority == Priority.urgent)) {
        score += 15.0; // Peak morning energy match
      } else if (currentHour >= 14 && dur <= 30) {
        score += 15.0; // Afternoon quick win
      }

      if (score > highestScore) {
        highestScore = score;
        bestTask = task;

        if (task.isTopPriority) {
          badge = 'HIGHEST STRATEGIC LEVERAGE';
          rationale = 'Top priority anchor aligned with strategic goals. Recommended for immediate deep focus sprint.';
        } else if (dur <= 25) {
          badge = 'QUICK MOMENTUM WIN';
          rationale = 'Short estimated duration ($dur mins) perfect for generating momentum in your current open window.';
        } else {
          badge = 'OPTIMAL FOCUS FIT';
          rationale = 'Balanced priority and duration that matches your available focus capacity.';
        }
      }
    }

    if (bestTask == null) return null;

    return NextBestActionRecommendation(
      recommendedTask: bestTask,
      headline: bestTask.title,
      rationale: rationale,
      targetSprintMinutes: bestTask.estimatedDurationMinutes.clamp(15, 60),
      impactBadge: badge,
    );
  }
}
