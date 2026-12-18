import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/day_part_kanban_board.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../cubit/habits_state.dart';

/// Jira-style horizontal lane board allowing drag-and-drop or 1-tap movement of
/// Habit tickets across Morning, Afternoon, Evening, Night, and Anytime buckets plus in-lane reordering.
class HabitsDayBoardView extends StatelessWidget {
  final List<HabitWithStats> habits;
  final void Function(HabitWithStats item, DayPart targetPart) onMoveHabitToDayPart;
  final void Function(HabitWithStats dragged, HabitWithStats target, {bool insertAfter})?
      onReorderHabitInLane;
  final String? selectedHabitId;
  final void Function(HabitWithStats item)? onSelectHabit;
  final void Function(HabitWithStats item) onToggleHabit;
  final void Function(HabitWithStats item) onFocusHabit;
  final void Function(HabitWithStats item)? onTapHabit;
  final void Function(DayPart part) onAddHabitInDayPart;

  const HabitsDayBoardView({
    super.key,
    required this.habits,
    required this.onMoveHabitToDayPart,
    this.onReorderHabitInLane,
    this.selectedHabitId,
    this.onSelectHabit,
    required this.onToggleHabit,
    required this.onFocusHabit,
    this.onTapHabit,
    required this.onAddHabitInDayPart,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return DayPartKanbanBoard<HabitWithStats>(
      headerTitle:
          'HABIT TICKET BOARD — DRAG WITHIN OR ACROSS MORNING, AFTERNOON, EVENING, NIGHT & ANYTIME',
      items: habits,
      dayPartOf: (item) => item.habit.dayPart,
      dragTitleOf: (item) => item.habit.title,
      idOf: (item) => item.habit.id,
      selectedItemId: selectedHabitId,
      onSelectItem: onSelectHabit,
      onReorderInLane: onReorderHabitInLane,
      comparator: HabitsLoaded.compareStats,
      onMoveToDayPart: onMoveHabitToDayPart,
      onAddInDayPart: onAddHabitInDayPart,
      laneSubtitleBuilder: (part, laneItems) {
        final doneCount = laneItems.where((h) => h.isCompletedToday).length;
        return '${part.timeRangeLabel} • $doneCount/${laneItems.length} done';
      },
      cardBuilder: (_, item, accent) => _HabitBoardTicketCard(
        item: item,
        accent: accent,
        primaryColor: primaryColor,
        onToggle: () => onToggleHabit(item),
        onFocus: () => onFocusHabit(item),
        onTap: onTapHabit != null ? () => onTapHabit!(item) : null,
        onMoveToPart: (target) => onMoveHabitToDayPart(item, target),
      ),
    );
  }
}

class _HabitBoardTicketCard extends StatelessWidget {
  final HabitWithStats item;
  final Color accent;
  final Color primaryColor;
  final VoidCallback onToggle;
  final VoidCallback onFocus;
  final VoidCallback? onTap;
  final ValueChanged<DayPart> onMoveToPart;

  const _HabitBoardTicketCard({
    required this.item,
    required this.accent,
    required this.primaryColor,
    required this.onToggle,
    required this.onFocus,
    this.onTap,
    required this.onMoveToPart,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final habit = item.habit;
    final isDone = item.isCompletedToday;
    final isUrgentOrHigh =
        habit.priority == Priority.urgent || habit.priority == Priority.high;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isUrgentOrHigh
                ? CalmColors.priorityHigh.withValues(alpha: 0.45)
                : accent.withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: onToggle,
                  child: Icon(
                    isDone ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                    size: 17,
                    color: isDone ? primaryColor : Colors.grey,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    habit.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      decoration: isDone ? TextDecoration.lineThrough : null,
                      color: isDone ? Colors.grey : null,
                    ),
                  ),
                ),
                DayPartTicketControls<HabitWithStats>(
                  item: item,
                  currentPart: habit.dayPart,
                  accent: accent,
                  dragTitle: habit.title,
                  onMoveToPart: onMoveToPart,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (habit.priority != Priority.medium) ...[
                  PriorityChip(priority: habit.priority),
                  const SizedBox(width: 6),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD97706).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '🔥 ${item.currentStreak}d',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFD97706),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${item.completionRate.toStringAsFixed(0)}%',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Colors.grey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Spacer(),
                if (!isDone)
                  InkWell(
                    onTap: onFocus,
                    child: Icon(Icons.play_circle_outline_rounded, size: 17, color: primaryColor),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
