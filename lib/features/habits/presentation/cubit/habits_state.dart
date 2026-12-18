import 'package:equatable/equatable.dart';
import '../../../../shared/models/common_enums.dart';
import '../../domain/models/habit.dart';
import '../../domain/models/habit_completion.dart';

class HabitWithStats extends Equatable {
  final Habit habit;
  final bool isCompletedToday;
  final bool isFrozenToday;
  final int shieldsRemaining;
  final String? todayJournalNote;
  final int currentStreak;
  final int longestStreak;
  final double completionRate;
  final List<HabitCompletion> completions;

  const HabitWithStats({
    required this.habit,
    required this.isCompletedToday,
    this.isFrozenToday = false,
    this.shieldsRemaining = 2,
    this.todayJournalNote,
    required this.currentStreak,
    required this.longestStreak,
    required this.completionRate,
    required this.completions,
  });

  @override
  List<Object?> get props => [
        habit,
        isCompletedToday,
        isFrozenToday,
        shieldsRemaining,
        todayJournalNote,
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

  static int compareStats(HabitWithStats a, HabitWithStats b) {
    final doneCmp = ItemStackSorter.compare(
      aDone: a.isCompletedToday,
      bDone: b.isCompletedToday,
      aTop: !a.isFrozenToday && (a.habit.priority == Priority.urgent || a.habit.priority == Priority.high),
      bTop: !b.isFrozenToday && (b.habit.priority == Priority.urgent || b.habit.priority == Priority.high),
      aStatus: a.habit.status,
      bStatus: b.habit.status,
      aPriority: a.habit.priority,
      bPriority: b.habit.priority,
      aStackOrder: a.habit.stackOrder,
      bStackOrder: b.habit.stackOrder,
      aCreatedAt: a.habit.createdAt,
      bCreatedAt: b.habit.createdAt,
    );
    if (doneCmp != 0) return doneCmp;
    if (a.isFrozenToday != b.isFrozenToday) return a.isFrozenToday ? 1 : -1;
    return 0;
  }

  List<HabitWithStats> get filteredHabits {
    final list = selectedCategory == 'All'
        ? List<HabitWithStats>.from(habitsWithStats)
        : habitsWithStats.where((h) => h.habit.category == selectedCategory).toList();
    list.sort(compareStats);
    return list;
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
