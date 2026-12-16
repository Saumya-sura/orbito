import 'package:equatable/equatable.dart';
import '../../../../shared/models/common_enums.dart';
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

  List<TaskItem> get orderedTasks {
    final copy = List<TaskItem>.from(tasksForDate);
    copy.sort(
      (a, b) => ItemStackSorter.compare(
        aDone: a.isCompleted,
        bDone: b.isCompleted,
        aTop: a.isTopPriority,
        bTop: b.isTopPriority,
        aStatus: a.status,
        bStatus: b.status,
        aPriority: a.priority,
        bPriority: b.priority,
        aStackOrder: a.stackOrder,
        bStackOrder: b.stackOrder,
        aCreatedAt: a.createdAt,
        bCreatedAt: b.createdAt,
      ),
    );
    return copy;
  }

  List<TaskItem> get topPriorities =>
      orderedTasks.where((t) => t.isTopPriority).toList();
  List<TaskItem> get regularTasks =>
      orderedTasks.where((t) => !t.isTopPriority).toList();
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
