import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/repositories/goal_repository.dart';
import '../../domain/models/goal.dart';
import '../../../../shared/models/common_enums.dart';
import 'goals_state.dart';

class GoalsCubit extends Cubit<GoalsState> {
  final GoalRepository _repository;

  GoalsCubit(this._repository) : super(GoalsInitial());

  void loadGoals() {
    emit(GoalsLoading());
    try {
      final weekly = _repository.getGoalsByTimeframe(GoalTimeframe.weekly);
      final monthly = _repository.getGoalsByTimeframe(GoalTimeframe.monthly);
      final custom = _repository.getGoalsByTimeframe(GoalTimeframe.custom);
      final currentTf = state is GoalsLoaded ? (state as GoalsLoaded).activeTimeframe : GoalTimeframe.weekly;

      emit(GoalsLoaded(
        weeklyGoals: weekly,
        monthlyGoals: monthly,
        customGoals: custom,
        activeTimeframe: currentTf,
      ));
    } catch (e) {
      emit(GoalsError(e.toString()));
    }
  }

  void switchTimeframe(GoalTimeframe tf) {
    if (state is GoalsLoaded) {
      final cur = state as GoalsLoaded;
      emit(GoalsLoaded(
        weeklyGoals: cur.weeklyGoals,
        monthlyGoals: cur.monthlyGoals,
        customGoals: cur.customGoals,
        activeTimeframe: tf,
      ));
    }
  }

  Future<void> saveGoal(Goal goal) async {
    await _repository.saveGoal(goal);
    loadGoals();
  }

  Future<void> deleteGoal(String goalId) async {
    await _repository.deleteGoal(goalId);
    loadGoals();
  }

  Future<void> toggleMilestone(String goalId, String milestoneId) async {
    await _repository.toggleMilestone(goalId, milestoneId);
    loadGoals();
  }
}
