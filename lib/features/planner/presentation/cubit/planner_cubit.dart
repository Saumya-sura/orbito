import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/global_undo_service.dart';
import '../../../goals/domain/services/goal_progress_linker.dart';
import '../../data/repositories/planner_repository.dart';
import '../../domain/models/task_item.dart';
import '../../domain/models/routine_models.dart';
import '../../../../shared/models/common_enums.dart';
import 'planner_state.dart';

class PlannerCubit extends Cubit<PlannerState> {
  final PlannerRepository _repository;

  PlannerCubit(this._repository) : super(PlannerInitial());

  void loadDate(DateTime date) {
    if (state is! PlannerLoaded) {
      emit(PlannerLoading());
    }
    try {
      final dateStr = DateFormat('yyyy-MM-dd').format(date);
      final tasks = _repository.getTasksForDate(dateStr);
      final unfinishedYesterday = _repository.getUnfinishedTasksPriorTo(dateStr);
      final morning = _repository.getMorningStartup(dateStr);
      final evening = _repository.getEveningShutdown(dateStr);

      emit(PlannerLoaded(
        selectedDate: date,
        tasksForDate: tasks,
        unfinishedYesterdayTasks: unfinishedYesterday,
        morningStartup: morning,
        eveningShutdown: evening,
      ));
    } catch (e) {
      emit(PlannerError(e.toString()));
    }
  }

  Future<void> toggleTaskStatus(TaskItem task) async {
    final newStatus = task.isCompleted ? TaskStatus.notStarted : TaskStatus.completed;
    final updated = task.copyWith(
      status: newStatus,
      completedAt: newStatus == TaskStatus.completed ? DateTime.now() : null,
      clearCompletedAt: newStatus != TaskStatus.completed,
    );
    await _repository.saveTask(updated);
    if (newStatus == TaskStatus.completed) {
      await _repository.scheduleNextRecurrenceIfNeeded(updated);
      await GoalProgressLinker.advanceGoalForCompletedTask(updated);
    }
    if (state is PlannerLoaded) {
      loadDate((state as PlannerLoaded).selectedDate);
    }
  }

  Future<void> toggleSubtask(TaskItem task, String subtaskId) async {
    final updatedSubtasks = task.subtasks.map((s) {
      if (s.id == subtaskId) {
        return s.copyWith(isCompleted: !s.isCompleted);
      }
      return s;
    }).toList();

    final updated = task.copyWith(subtasks: updatedSubtasks);
    await _repository.saveTask(updated);
    if (state is PlannerLoaded) {
      loadDate((state as PlannerLoaded).selectedDate);
    }
  }

  Future<void> rescheduleToTomorrow(String taskId) async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final tomorrowStr = DateFormat('yyyy-MM-dd').format(tomorrow);
    await rescheduleTask(taskId, tomorrowStr);
  }

  Future<void> rescheduleTask(String taskId, String newDateStr) async {
    await _repository.rescheduleTask(taskId, newDateStr);
    if (state is PlannerLoaded) {
      loadDate((state as PlannerLoaded).selectedDate);
    }
  }

  Future<void> saveTask(TaskItem task) async {
    await _repository.saveTask(task);
    if (state is PlannerLoaded) {
      loadDate((state as PlannerLoaded).selectedDate);
    }
  }

  Future<void> cycleTaskWorkflowStatus(TaskItem task) async {
    final next = task.status.nextWorkflowState;
    await _repository.saveTask(task.copyWith(status: next));
    if (state is PlannerLoaded) {
      loadDate((state as PlannerLoaded).selectedDate);
    }
  }

  Future<void> moveTaskToTopOfStack(TaskItem task) async {
    if (state is! PlannerLoaded) return;
    final loaded = state as PlannerLoaded;
    int minOrder = 0;
    for (final t in loaded.tasksForDate) {
      if (t.stackOrder < minOrder) minOrder = t.stackOrder;
    }
    await _repository.saveTask(task.copyWith(stackOrder: minOrder - 1));
    loadDate(loaded.selectedDate);
  }

  /// Persists explicit 1-2-3 vertical sequence (`stackOrder = 1..N`) when dragging
  /// [draggedTask] above/below [targetTask] (also updating DayPart if moved across buckets).
  Future<void> reorderTaskInLane(
    TaskItem draggedTask,
    TaskItem targetTask, {
    bool insertAfter = false,
  }) async {
    if (state is! PlannerLoaded || draggedTask.id == targetTask.id) return;
    final loaded = state as PlannerLoaded;
    final targetPart = targetTask.dayPart;
    final moved = draggedTask.dayPart == targetPart
        ? draggedTask
        : draggedTask.copyWith(
            dayPart: targetPart,
            clearDueTime: targetPart == DayPart.anytime,
          );

    final laneItems = loaded.orderedTasks
        .where((t) =>
            t.dayPart == targetPart &&
            t.isCompleted == targetTask.isCompleted)
        .toList();

    final reordered = ItemStackSorter.reorderAroundTarget<TaskItem>(
      laneItems: laneItems,
      dragged: moved,
      target: targetTask,
      idOf: (t) => t.id,
      insertAfter: insertAfter,
    );

    final updates = <TaskItem>[];
    for (int i = 0; i < reordered.length; i++) {
      final item = reordered[i];
      final desiredOrder = i + 1;
      if (item.id == moved.id || item.stackOrder != desiredOrder) {
        updates.add(item.copyWith(stackOrder: desiredOrder));
      }
    }
    if (updates.isNotEmpty) {
      final byId = {for (final u in updates) u.id: u};
      final nextTasks = [
        for (final t in loaded.tasksForDate) byId[t.id] ?? t,
      ];
      emit(PlannerLoaded(
        selectedDate: loaded.selectedDate,
        tasksForDate: nextTasks,
        unfinishedYesterdayTasks: loaded.unfinishedYesterdayTasks,
        morningStartup: loaded.morningStartup,
        eveningShutdown: loaded.eveningShutdown,
      ));
      await _repository.saveTasksBatch(updates);
    }
    if (!isClosed) {
      loadDate(loaded.selectedDate);
    }
  }

  /// Shifts [task] up (`delta = -1`) or down (`delta = +1`) one 1-2-3 slot in its lane.
  Future<void> stepTaskOrderInLane(
    TaskItem task,
    int delta, {
    bool separateTopPriority = false,
  }) async {
    if (state is! PlannerLoaded) return;
    final loaded = state as PlannerLoaded;
    final laneItems = loaded.orderedTasks
        .where((t) =>
            t.dayPart == task.dayPart &&
            t.isCompleted == task.isCompleted &&
            (!separateTopPriority || t.isTopPriority == task.isTopPriority))
        .toList();
    final move = ItemStackSorter.stepOrderTarget<TaskItem>(
      laneItems: laneItems,
      current: task,
      idOf: (t) => t.id,
      delta: delta,
    );
    if (move == null) return;
    await reorderTaskInLane(task, move.target, insertAfter: move.insertAfter);
  }

  Future<void> deleteTask(String taskId) async {
    final existing = _repository.getAllTasks().where((t) => t.id == taskId).firstOrNull;
    final rec = _repository.getTaskRecurrence(taskId);
    await _repository.deleteTask(taskId);
    if (existing != null) {
      GlobalUndoService().record(
        label: 'Deleted task "${existing.title}"',
        undoAction: () async {
          await _repository.saveTask(existing);
          if (rec != null) await _repository.setTaskRecurrence(existing.id, rec);
          if (!isClosed && state is PlannerLoaded) {
            loadDate((state as PlannerLoaded).selectedDate);
          }
        },
      );
    }
    if (state is PlannerLoaded) {
      loadDate((state as PlannerLoaded).selectedDate);
    }
  }

  Future<void> completeMorningStartup(MorningStartup startup) async {
    await _repository.saveMorningStartup(startup);
    // Mark chosen top priority tasks
    for (final taskId in startup.topPriorityTaskIds) {
      final task = _repository.getAllTasks().firstWhere((t) => t.id == taskId, orElse: () => TaskItem(id: '', title: '', plannedDate: '', createdAt: DateTime.now()));
      if (task.id.isNotEmpty) {
        await _repository.saveTask(task.copyWith(isTopPriority: true));
      }
    }
    if (state is PlannerLoaded) {
      loadDate((state as PlannerLoaded).selectedDate);
    }
  }

  Future<void> completeEveningShutdown(EveningShutdown shutdown) async {
    await _repository.saveEveningShutdown(shutdown);
    if (state is PlannerLoaded) {
      loadDate((state as PlannerLoaded).selectedDate);
    }
  }
}
