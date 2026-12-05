import 'package:equatable/equatable.dart';
import '../../domain/models/task_item.dart';
import '../../domain/models/routine_models.dart';

abstract class PlannerState extends Equatable {
  const PlannerState();

  @override
  List<Object?> get props => [];
}

class PlannerInitial extends PlannerState {}

class PlannerLoading extends PlannerState {}

class PlannerLoaded extends PlannerState {
  final DateTime selectedDate;
  final List<TaskItem> tasksForDate;
  final List<TaskItem> unfinishedYesterdayTasks;
  final MorningStartup? morningStartup;
  final EveningShutdown? eveningShutdown;

  const PlannerLoaded({
    required this.selectedDate,
    required this.tasksForDate,
    required this.unfinishedYesterdayTasks,
    this.morningStartup,
    this.eveningShutdown,
  });

  List<TaskItem> get topPriorities => tasksForDate.where((t) => t.isTopPriority).take(3).toList();
  List<TaskItem> get regularTasks => tasksForDate.where((t) => !t.isTopPriority).toList();
  int get completedCount => tasksForDate.where((t) => t.isCompleted).length;
  int get totalCount => tasksForDate.length;
  double get progress => totalCount > 0 ? (completedCount / totalCount) : 0.0;

  @override
  List<Object?> get props => [
        selectedDate,
        tasksForDate,
        unfinishedYesterdayTasks,
        morningStartup,
        eveningShutdown,
      ];
}

class PlannerError extends PlannerState {
  final String message;

  const PlannerError(this.message);

  @override
  List<Object?> get props => [message];
}
