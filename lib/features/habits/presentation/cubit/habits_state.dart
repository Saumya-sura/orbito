import 'package:equatable/equatable.dart';
import '../../domain/models/habit.dart';
import '../../domain/models/habit_completion.dart';

class HabitWithStats extends Equatable {
  final Habit habit;
  final bool isCompletedToday;
  final int currentStreak;
  final int longestStreak;
  final double completionRate;
  final List<HabitCompletion> completions;

  const HabitWithStats({
    required this.habit,
    required this.isCompletedToday,
    required this.currentStreak,
    required this.longestStreak,
    required this.completionRate,
    required this.completions,
  });

  @override
  List<Object?> get props => [
        habit,
        isCompletedToday,
        currentStreak,
        longestStreak,
        completionRate,
        completions,
      ];
}

abstract class HabitsState extends Equatable {
  const HabitsState();

  @override
  List<Object?> get props => [];
}

class HabitsInitial extends HabitsState {}

class HabitsLoading extends HabitsState {}

class HabitsLoaded extends HabitsState {
  final List<HabitWithStats> habitsWithStats;
  final String selectedCategory;

  const HabitsLoaded({
    required this.habitsWithStats,
    this.selectedCategory = 'All',
  });

  List<String> get categories {
    final set = {'All'};
    for (final h in habitsWithStats) {
      set.add(h.habit.category);
    }
    return set.toList();
  }

  List<HabitWithStats> get filteredHabits {
    if (selectedCategory == 'All') return habitsWithStats;
    return habitsWithStats.where((h) => h.habit.category == selectedCategory).toList();
  }

  int get totalCompletedToday => habitsWithStats.where((h) => h.isCompletedToday).length;
  int get totalScheduledToday => habitsWithStats.where((h) => h.habit.isScheduledOn(DateTime.now())).length;

  @override
  List<Object?> get props => [habitsWithStats, selectedCategory];
}

class HabitsError extends HabitsState {
  final String message;

  const HabitsError(this.message);

  @override
  List<Object?> get props => [message];
}
