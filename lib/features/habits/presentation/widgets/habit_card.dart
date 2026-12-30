import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/attachment_research_section.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../../../shared/widgets/day_part_kanban_board.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../../../../shared/widgets/streak_pill.dart';
import '../../../../shared/widgets/ticket_keyboard_navigator.dart';
import '../cubit/habits_state.dart';

class HabitCard extends StatelessWidget {
  static const Set<String> _shieldReasonTags = {
    'Travel',
    'Low Energy',
    'Overbooked',
    'Recovery',
    'Health',
    'Streak Shield active',
  };

  final HabitWithStats item;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback? onUseShield;
  final VoidCallback? onLogJournal;
  final VoidCallback? onFocusHabit;
  final VoidCallback? onCycleStatus;
  final VoidCallback? onMoveUpStack;
  final ValueChanged<DayPart>? onAssignDayPart;
  final bool enableDayPartDrag;
  final bool isSelected;

  const HabitCard({
    super.key,
    required this.item,
    required this.onToggle,
    required this.onTap,
    this.onUseShield,
    this.onLogJournal,
    this.onFocusHabit,
    this.onCycleStatus,
    this.onMoveUpStack,
    this.onAssignDayPart,
    this.enableDayPartDrag = false,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final habit = item.habit;
    final isDone = item.isCompletedToday;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final showJournalBelow = item.todayJournalNote != null &&
        item.todayJournalNote!.trim().isNotEmpty &&
        !(item.isFrozenToday &&
            _shieldReasonTags.contains(item.todayJournalNote!.trim()));
    final showActionsRow =
        (!isDone && onFocusHabit != null) ||
        (!isDone && !item.isFrozenToday && item.shieldsRemaining > 0 && onUseShield != null) ||
        onLogJournal != null ||
        (!isDone && onMoveUpStack != null) ||
        onAssignDayPart != null;

    final cardContent = SelectableTicketScrollAnchor(
      isSelected: isSelected,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: CalmCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          borderColor: isSelected ? Theme.of(context).colorScheme.primary : null,
          elevatedGlow: isSelected,
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Checkbox
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: GestureDetector(
                    onTap: onToggle,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isDone ? primaryColor : Colors.transparent,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: isDone ? primaryColor : (isDark ? CalmColors.darkBorder : CalmColors.lightBorder),
                          width: 1.5,
                        ),
                      ),
                      child: isDone
                          ? Icon(Icons.check, size: 16, color: isDark ? Colors.black : Colors.white)
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),

                // Content
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        habit.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          decoration: isDone ? TextDecoration.lineThrough : null,
                          color: isDone ? Colors.grey : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              habit.category,
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.grey),
                            ),
                          ),
                          if (habit.priority != Priority.medium)
                            PriorityChip(priority: habit.priority),
                          if (habit.status != TaskStatus.notStarted || onCycleStatus != null)
                            ItemStatusChip(
                              status: isDone ? TaskStatus.completed : habit.status,
                              compact: true,
                              onTap: isDone ? null : onCycleStatus,
                            ),
                          if (habit.dayPart != DayPart.anytime)
                            DayPartBadge(dayPart: habit.dayPart, compact: true),
                          if (item.isFrozenToday) ...[
                            () {
                              final noteText = (item.todayJournalNote ?? '').trim();
                              final showInlineReason =
                                  _shieldReasonTags.contains(noteText) &&
                                  noteText != 'Streak Shield active';
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD4A253).withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  showInlineReason ? 'SHIELDED · $noteText' : 'SHIELDED',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFD4A253),
                                  ),
                                ),
                              );
                            }(),
                          ],
                          Text(
                            '${habit.frequencyType.displayName} • ${item.completionRate.toStringAsFixed(0)}% (30d)',
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                      if (showJournalBelow) ...[
                        const SizedBox(height: 4),
                        Text(
                          '"${item.todayJournalNote}"',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                            color: primaryColor,
                          ),
                        ),
                      ],
                      if (habit.attachments.isNotEmpty || habit.connectedNoteIds.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        EmbeddedAttachmentsStrip(
                          attachments: habit.attachments,
                          connectedNoteIds: habit.connectedNoteIds,
                          compact: true,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),

                // Streak Pill prominently on the right without squeezing left text column
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 108),
                  child: StreakPill(
                    streakDays: item.currentStreak,
                    bestStreakDays: item.longestStreak,
                  ),
                ),
              ],
            ),
            if (showActionsRow) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (!isDone && onFocusHabit != null)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      avatar: Icon(Icons.timer_outlined, size: 13, color: primaryColor),
                      label: Text(
                        'Pomodoro ${habit.pomodoroMinutes}m',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: primaryColor),
                      ),
                      onPressed: onFocusHabit,
                    ),
                  if (!isDone && onMoveUpStack != null)
                    IconButton(
                      icon: const Icon(Icons.vertical_align_top_rounded, size: 17),
                      tooltip: 'Stack at top of priority queue',
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      onPressed: onMoveUpStack,
                    ),
                  if (!isDone && !item.isFrozenToday && item.shieldsRemaining > 0 && onUseShield != null)
                    IconButton(
                      icon: const Icon(Icons.shield_outlined, size: 18, color: Color(0xFFD4A253)),
                      tooltip: 'Use Streak Freeze Shield (${item.shieldsRemaining} left this month)',
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      onPressed: onUseShield,
                    ),
                  if (onLogJournal != null)
                    IconButton(
                      icon: Icon(Icons.edit_note_rounded, size: 19, color: primaryColor),
                      tooltip: 'Log Habit Micro-Journal',
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      onPressed: onLogJournal,
                    ),
                  if (onAssignDayPart != null)
                    DayPartTicketControls<HabitWithStats>(
                      item: item,
                      currentPart: habit.dayPart,
                      accent: habit.dayPart.accentColor(isDark),
                      dragTitle: habit.title,
                      onMoveToPart: onAssignDayPart!,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      ),
    );

    if (!enableDayPartDrag || onAssignDayPart == null) {
      return RepaintBoundary(child: cardContent);
    }

    final dragAccent = habit.dayPart.accentColor(isDark);
    return RepaintBoundary(
      child: LongPressDraggable<HabitWithStats>(
        delay: const Duration(milliseconds: 160),
        data: item,
        feedback: IgnorePointer(
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 236,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: dragAccent, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(habit.dayPart.icon, size: 15, color: dragAccent),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      habit.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.35, child: cardContent),
        child: cardContent,
      ),
    );
  }
}
