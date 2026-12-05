import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../data/repositories/habit_repository.dart';
import '../../domain/models/habit.dart';
import '../../domain/services/streak_calculator.dart';
import 'habits_state.dart';

class HabitsCubit extends Cubit<HabitsState> {
  final HabitRepository _repository;

  HabitsCubit(this._repository) : super(HabitsInitial());

  void loadHabits() {
    emit(HabitsLoading());
    try {
      final now = DateTime.now();
      final todayStr = DateFormat('yyyy-MM-dd').format(now);
      final habits = _repository.getHabits();

      final list = habits.map((habit) {
        final completions = _repository.getCompletionsForHabit(habit.id);
        final isCompletedToday = completions.any((c) => c.completionDate == todayStr && c.isCompleted);
        final currentStreak = StreakCalculator.calculateCurrentStreak(habit: habit, completions: completions);
        final longestStreak = StreakCalculator.calculateLongestStreak(habit: habit, completions: completions);
        final completionRate = StreakCalculator.calculateCompletionRate(habit: habit, completions: completions);

        return HabitWithStats(
          habit: habit,
          isCompletedToday: isCompletedToday,
          currentStreak: currentStreak,
          longestStreak: longestStreak,
          completionRate: completionRate,
          completions: completions,
        );
      }).toList();

      final currentCategory = state is HabitsLoaded ? (state as HabitsLoaded).selectedCategory : 'All';
      emit(HabitsLoaded(habitsWithStats: list, selectedCategory: currentCategory));
    } catch (e) {
      emit(HabitsError(e.toString()));
    }
  }

  void selectCategory(String category) {
    if (state is HabitsLoaded) {
      final current = state as HabitsLoaded;
      emit(HabitsLoaded(habitsWithStats: current.habitsWithStats, selectedCategory: category));
    }
  }

  Future<void> toggleHabitForDate(String habitId, String dateStr) async {
    await _repository.toggleCompletion(habitId: habitId, dateStr: dateStr);
    loadHabits();
  }

  Future<void> saveHabit(Habit habit) async {
    await _repository.saveHabit(habit);
    loadHabits();
  }

  Future<void> deleteHabit(String habitId) async {
    await _repository.deleteHabit(habitId);
    loadHabits();
  }
}
