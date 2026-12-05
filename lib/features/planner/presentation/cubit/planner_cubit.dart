import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../data/repositories/planner_repository.dart';
import '../../domain/models/task_item.dart';
import '../../domain/models/routine_models.dart';
import '../../../../shared/models/common_enums.dart';
import 'planner_state.dart';

class PlannerCubit extends Cubit<PlannerState> {
  final PlannerRepository _repository;

  PlannerCubit(this._repository) : super(PlannerInitial());

  void loadDate(DateTime date) {
    emit(PlannerLoading());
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
    );
    await _repository.saveTask(updated);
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

  Future<void> deleteTask(String taskId) async {
    await _repository.deleteTask(taskId);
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
