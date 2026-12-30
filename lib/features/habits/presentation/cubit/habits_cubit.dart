import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/global_undo_service.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../goals/domain/services/goal_progress_linker.dart';
import '../../data/repositories/habit_repository.dart';
import '../../domain/models/habit.dart';
import '../../domain/services/streak_calculator.dart';
import 'habits_state.dart';

class HabitsCubit extends Cubit<HabitsState> {
  final HabitRepository _repository;

  HabitsCubit(this._repository) : super(HabitsInitial());

  void loadHabits() {
    if (state is! HabitsLoaded) {
      emit(HabitsLoading());
    }
    try {
      final now = DateTime.now();
      final todayStr = DateFormat('yyyy-MM-dd').format(now);
      final monthPrefix = DateFormat('yyyy-MM-').format(now);
      final habits = _repository.getHabits();

      final list = habits.map((habit) {
        final completions = _repository.getCompletionsForHabit(habit.id);
        final todayComp =
            completions.where((c) => c.completionDate == todayStr).firstOrNull;
        final isCompletedToday = todayComp?.isCompleted ?? false;
        final isFrozenToday = todayComp?.isFrozen ?? false;
        final frozenThisMonth = completions
            .where((c) => c.isFrozen && c.completionDate.startsWith(monthPrefix))
            .length;
        final currentStreak = StreakCalculator.calculateCurrentStreak(habit: habit, completions: completions);
        final longestStreak = StreakCalculator.calculateLongestStreak(habit: habit, completions: completions);
        final completionRate = StreakCalculator.calculateCompletionRate(habit: habit, completions: completions);

        return HabitWithStats(
          habit: habit,
          isCompletedToday: isCompletedToday,
          isFrozenToday: isFrozenToday,
          shieldsRemaining: (2 - frozenThisMonth).clamp(0, 2),
          todayJournalNote: todayComp?.notes,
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
    final completedNow = await _repository.toggleCompletion(habitId: habitId, dateStr: dateStr);
    if (completedNow) {
      await GoalProgressLinker.advanceGoalsForCompletedHabit(habitId);
    }
    loadHabits();
  }

  Future<void> freezeHabitForDate(
    String habitId,
    String dateStr, {
    String? reason,
  }) async {
    await _repository.freezeDay(habitId: habitId, dateStr: dateStr, reason: reason);
    loadHabits();
  }

  Future<void> logMicroJournal(Habit habit, String dateStr, String entry) async {
    await _repository.logMicroJournal(habit: habit, dateStr: dateStr, entry: entry);
    await GoalProgressLinker.advanceGoalsForCompletedHabit(habit.id);
    loadHabits();
  }

  Future<void> saveHabit(Habit habit) async {
    await _repository.saveHabit(habit);
    loadHabits();
  }

  Future<void> cycleHabitWorkflowStatus(Habit habit) async {
    await _repository.saveHabit(habit.copyWith(status: habit.status.nextWorkflowState));
    loadHabits();
  }

  Future<void> moveHabitToTopOfStack(Habit habit) async {
    final all = _repository.getHabits();
    int minOrder = 0;
    for (final h in all) {
      if (h.stackOrder < minOrder) minOrder = h.stackOrder;
    }
    await _repository.saveHabit(habit.copyWith(stackOrder: minOrder - 1));
    loadHabits();
  }

  Future<void> moveHabitToDayPart(Habit habit, DayPart targetPart) async {
    if (habit.dayPart == targetPart) return;
    await _repository.saveHabit(habit.copyWith(dayPart: targetPart));
    loadHabits();
  }

  /// Persists explicit 1-2-3 vertical sequence (`stackOrder = 1..N`) when dragging
  /// [draggedHabit] above/below [targetHabit] (also updating DayPart if moved across stacks).
  Future<void> reorderHabitInLane(
    Habit draggedHabit,
    Habit targetHabit, {
    bool insertAfter = false,
  }) async {
    if (state is! HabitsLoaded || draggedHabit.id == targetHabit.id) return;
    final loaded = state as HabitsLoaded;
    final targetPart = targetHabit.dayPart;
    final updatedDragged = draggedHabit.dayPart == targetPart
        ? draggedHabit
        : draggedHabit.copyWith(dayPart: targetPart);

    final laneStats = loaded.filteredHabits
        .where((h) => h.habit.dayPart == targetPart)
        .toList();
    final laneHabits = [for (final s in laneStats) s.habit];

    final reordered = ItemStackSorter.reorderAroundTarget<Habit>(
      laneItems: laneHabits,
      dragged: updatedDragged,
      target: targetHabit,
      idOf: (h) => h.id,
      insertAfter: insertAfter,
    );

    final updates = <Habit>[];
    for (int i = 0; i < reordered.length; i++) {
      final item = reordered[i];
      final desiredOrder = i + 1;
      if (item.id == updatedDragged.id || item.stackOrder != desiredOrder) {
        updates.add(item.copyWith(stackOrder: desiredOrder));
      }
    }
    if (updates.isNotEmpty) {
      final byId = {for (final u in updates) u.id: u};
      final nextStats = [
        for (final s in loaded.habitsWithStats)
          byId.containsKey(s.habit.id)
              ? HabitWithStats(
                  habit: byId[s.habit.id]!,
                  isCompletedToday: s.isCompletedToday,
                  isFrozenToday: s.isFrozenToday,
                  shieldsRemaining: s.shieldsRemaining,
                  todayJournalNote: s.todayJournalNote,
                  currentStreak: s.currentStreak,
                  longestStreak: s.longestStreak,
                  completionRate: s.completionRate,
                  completions: s.completions,
                )
              : s,
      ];
      emit(HabitsLoaded(
        habitsWithStats: nextStats,
        selectedCategory: loaded.selectedCategory,
      ));
      await _repository.saveHabitsBatch(updates);
    }
    if (!isClosed) {
      loadHabits();
    }
  }

  /// Shifts [habit] up (`delta = -1`) or down (`delta = +1`) one 1-2-3 slot in its DayPart lane.
  Future<void> stepHabitOrderInLane(Habit habit, int delta) async {
    if (state is! HabitsLoaded) return;
    final loaded = state as HabitsLoaded;
    final targetStats =
        loaded.filteredHabits.where((h) => h.habit.id == habit.id).firstOrNull;
    final isDone = targetStats?.isCompletedToday ?? false;
    final laneHabits = [
      for (final h in loaded.filteredHabits)
        if (h.habit.dayPart == habit.dayPart && h.isCompletedToday == isDone)
          h.habit,
    ];
    final move = ItemStackSorter.stepOrderTarget<Habit>(
      laneItems: laneHabits,
      current: habit,
      idOf: (h) => h.id,
      delta: delta,
    );
    if (move == null) return;
    await reorderHabitInLane(habit, move.target, insertAfter: move.insertAfter);
  }

  Future<void> deleteHabit(String habitId) async {
    final existing = _repository.getHabits().where((h) => h.id == habitId).firstOrNull;
    await _repository.deleteHabit(habitId);
    if (existing != null) {
      GlobalUndoService().record(
        label: 'Deleted habit "${existing.title}"',
        undoAction: () async {
          await _repository.saveHabit(existing);
          if (!isClosed) loadHabits();
        },
      );
    }
    loadHabits();
  }
}
