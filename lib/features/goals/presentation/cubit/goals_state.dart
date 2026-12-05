import 'package:equatable/equatable.dart';
import '../../../../shared/models/common_enums.dart';
import '../../domain/models/goal.dart';

abstract class GoalsState extends Equatable {
  const GoalsState();

  @override
  List<Object?> get props => [];
}

class GoalsInitial extends GoalsState {}

class GoalsLoading extends GoalsState {}

class GoalsLoaded extends GoalsState {
  final List<Goal> weeklyGoals;
  final List<Goal> monthlyGoals;
  final List<Goal> customGoals;
  final GoalTimeframe activeTimeframe;

  const GoalsLoaded({
    required this.weeklyGoals,
    required this.monthlyGoals,
    this.customGoals = const [],
    this.activeTimeframe = GoalTimeframe.weekly,
  });

  List<Goal> get currentGoals {
    switch (activeTimeframe) {
      case GoalTimeframe.weekly:
        return weeklyGoals;
      case GoalTimeframe.monthly:
        return monthlyGoals;
      case GoalTimeframe.custom:
        return customGoals;
    }
  }

  int get totalGoalsCount => currentGoals.length;
  int get completedGoalsCount =>
      currentGoals.where((g) => g.status == GoalStatus.completed || g.calculateEffectiveProgress() >= 100).length;

  @override
  List<Object?> get props => [weeklyGoals, monthlyGoals, customGoals, activeTimeframe];
}

class GoalsError extends GoalsState {
  final String message;

  const GoalsError(this.message);

  @override
  List<Object?> get props => [message];
}
