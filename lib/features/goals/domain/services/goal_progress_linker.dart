import '../../../../core/di/service_locator.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../planner/domain/models/task_item.dart';
import '../../data/repositories/goal_repository.dart';
import '../models/goal.dart';

/// Connects Planner Tasks (`connectedGoalId`) and Habits (`goal_habit_links_v1`) to
/// active Goals so real-world execution automatically advances Goal progress.
class GoalProgressLinker {
  static const String _prefKey = 'goal_habit_links_v1';

  static Map<String, List<String>> _readLinks() {
    if (!sl.isRegistered<LocalStorageService>()) return {};
    final raw = sl<LocalStorageService>().getPreference(_prefKey);
    if (raw is Map) {
      return raw.map(
        (k, v) => MapEntry(
          k.toString(),
          v is List ? v.map((e) => e.toString()).toList() : <String>[],
        ),
      );
    }
    return {};
  }

  static List<String> getLinkedHabitIds(String goalId) {
    return _readLinks()[goalId] ?? const [];
  }

  static Future<void> setLinkedHabitIds(String goalId, List<String> habitIds) async {
    if (!sl.isRegistered<LocalStorageService>()) return;
    final map = _readLinks();
    if (habitIds.isEmpty) {
      map.remove(goalId);
    } else {
      map[goalId] = habitIds.toSet().toList();
    }
    await sl<LocalStorageService>().setPreference(_prefKey, map);
  }

  /// Advances a single [goal] cleanly: completes its next pending milestone if any,
  /// otherwise adds [percentStep] to `progressPercentage`.
  static Goal advanceGoalByStep(Goal goal, {int percentStep = 15}) {
    if (goal.status == GoalStatus.completed) return goal;
    final nextPendingIdx = goal.milestones.indexWhere((m) => !m.isCompleted);
    if (nextPendingIdx >= 0) {
      final updatedMilestones = List.of(goal.milestones);
      updatedMilestones[nextPendingIdx] =
          updatedMilestones[nextPendingIdx].copyWith(isCompleted: true);
      final done = updatedMilestones.where((m) => m.isCompleted).length;
      final pct = ((done / updatedMilestones.length) * 100).round().clamp(0, 100);
      return goal.copyWith(
        milestones: updatedMilestones,
        progressPercentage: pct,
        status: pct >= 100 ? GoalStatus.completed : goal.status,
        updatedAt: DateTime.now(),
      );
    }

    final nextPct = (goal.progressPercentage + percentStep).clamp(0, 100);
    return goal.copyWith(
      progressPercentage: nextPct,
      status: nextPct >= 100 ? GoalStatus.completed : goal.status,
      updatedAt: DateTime.now(),
    );
  }

  static Future<Goal?> advanceGoalForCompletedTask(TaskItem task) async {
    final goalId = task.connectedGoalId;
    if (!task.isCompleted || goalId == null || goalId.isEmpty) return null;
    if (!sl.isRegistered<GoalRepository>()) return null;

    final repo = sl<GoalRepository>();
    final goal = repo.getAllGoals().where((g) => g.id == goalId).firstOrNull;
    if (goal == null || goal.status == GoalStatus.completed) return null;

    final updated = advanceGoalByStep(goal, percentStep: 15);
    await repo.saveGoal(updated);
    return updated;
  }

  static Future<List<Goal>> advanceGoalsForCompletedHabit(String habitId) async {
    if (!sl.isRegistered<GoalRepository>()) return const [];
    final links = _readLinks();
    final repo = sl<GoalRepository>();
    final goals = repo.getAllGoals();
    final updatedGoals = <Goal>[];

    for (final g in goals) {
      if (g.status != GoalStatus.active) continue;
      final linkedHabits = links[g.id] ?? const [];
      if (!linkedHabits.contains(habitId)) continue;
      final updated = advanceGoalByStep(g, percentStep: 10);
      await repo.saveGoal(updated);
      updatedGoals.add(updated);
    }
    return updatedGoals;
  }
}
