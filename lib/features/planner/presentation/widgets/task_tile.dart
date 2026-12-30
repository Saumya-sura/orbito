import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/attachment_research_section.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../../../../shared/widgets/ticket_keyboard_navigator.dart';
import '../../domain/models/task_item.dart';
import 'planner_power_sheets.dart';

class TaskTile extends StatefulWidget {
  final TaskItem task;
  final VoidCallback onToggle;
  final Function(String subtaskId) onToggleSubtask;
  final VoidCallback onMoveToTomorrow;
  final VoidCallback onDelete;
  final VoidCallback? onOpenDossier;
  final VoidCallback? onFocusTask;
  final VoidCallback? onScheduleTime;
  final ValueChanged<DayPart>? onAssignDayPart;
  final VoidCallback? onParkSomeday;
  final VoidCallback? onCycleStatus;
  final VoidCallback? onEditDetails;
  final VoidCallback? onMoveUpStack;
  final VoidCallback? onScheduleReminder;
  final bool enableDayPartDrag;
  final bool isSelected;
  final VoidCallback? onSelect;

  const TaskTile({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onToggleSubtask,
    required this.onMoveToTomorrow,
    required this.onDelete,
    this.onOpenDossier,
    this.onFocusTask,
    this.onScheduleTime,
    this.onAssignDayPart,
    this.onParkSomeday,
    this.onCycleStatus,
    this.onEditDetails,
    this.onMoveUpStack,
    this.onScheduleReminder,
    this.enableDayPartDrag = false,
    this.isSelected = false,
    this.onSelect,
  });

  @override
  State<TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<TaskTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final isDone = task.isCompleted;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final isCompact = AppPreferencesController().isCompactDensity;
    final staleDays = StaleBacklogHelper.staleAgeDaysForTask(task);
    final staleBadge = StaleBacklogHelper.badgeLabelForAgeDays(staleDays);

    final cardContent = SelectableTicketScrollAnchor(
      isSelected: widget.isSelected,
      child: Padding(
        padding: EdgeInsets.only(bottom: isCompact ? 5 : 8),
        child: CalmCard(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 11 : 14,
            vertical: isCompact ? 8 : 12,
          ),
          borderColor: widget.isSelected
              ? Theme.of(context).colorScheme.primary
              : null,
          elevatedGlow: widget.isSelected,
          onTap: widget.onSelect,
          child: Column(
            children: [
              Row(
              children: [
                // Custom check toggle
                GestureDetector(
                  onTap: widget.onToggle,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: isDone ? primaryColor : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isDone ? primaryColor : (isDark ? CalmColors.darkBorder : CalmColors.lightBorder),
                        width: 1.5,
                      ),
                    ),
                    child: isDone
                        ? Icon(Icons.check, size: 15, color: isDark ? Colors.black : Colors.white)
                        : null,
                  ),
                ),
                const SizedBox(width: 12),

                // Title & Duration
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          decoration: isDone ? TextDecoration.lineThrough : null,
                          color: isDone ? Colors.grey : null,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (task.isTopPriority)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: CalmColors.priorityHigh.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('Top 3', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: CalmColors.priorityHigh)),
                            ),
                          if (staleBadge != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: (staleDays >= 30 ? CalmColors.error : CalmColors.warning)
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                staleBadge,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color: staleDays >= 30 ? CalmColors.error : CalmColors.warning,
                                ),
                              ),
                            ),
                          PriorityChip(priority: task.priority),
                          Text('${task.estimatedDurationMinutes}m', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          if (task.actualDurationMinutes != null && task.actualDurationMinutes! > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: primaryColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${task.actualDurationMinutes}m logged',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: primaryColor),
                              ),
                            ),
                          if (!isDone || task.status == TaskStatus.completed)
                            ItemStatusChip(
                              status: task.status,
                              compact: true,
                              onTap: !isDone ? widget.onCycleStatus : null,
                            ),
                          if (task.dayPart != DayPart.anytime)
                            DayPartBadge(dayPart: task.dayPart, compact: true),
                          if (task.hasClockTime)
                            Text('• ${task.dueTime}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          if (task.postponedCount > 0)
                            Text('• Moved ${task.postponedCount}x', style: const TextStyle(fontSize: 10, color: Colors.amber)),
                          if (!isDone && widget.onFocusTask != null)
                            Tooltip(
                              message: 'Start ${task.effectivePomodoroMinutes}m Pomodoro',
                              child: InkWell(
                                onTap: widget.onFocusTask,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: primaryColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.timer_outlined, size: 12, color: primaryColor),
                                      const SizedBox(width: 2),
                                      Text(
                                        '${task.effectivePomodoroMinutes}m',
                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: primaryColor),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (task.urlLink != null ||
                          task.attachments.isNotEmpty ||
                          task.connectedNoteIds.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        EmbeddedAttachmentsStrip(
                          attachments: task.attachments,
                          connectedNoteIds: task.connectedNoteIds,
                          urlLink: task.urlLink,
                          compact: true,
                        ),
                      ],
                    ],
                  ),
                ),

                if (widget.enableDayPartDrag && widget.onAssignDayPart != null)
                  Draggable<TaskItem>(
                    data: task,
                    feedback: IgnorePointer(
                      child: Material(
                        elevation: 8,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 224,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: primaryColor, width: 1.5),
                          ),
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                      child: Tooltip(
                        message: 'Drag to Morning / Afternoon / Evening / Night / Anytime',
                        child: Icon(Icons.drag_indicator_rounded, size: 17, color: Colors.grey),
                      ),
                    ),
                  ),

                // Menu
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onSelected: (val) {
                    if (val == 'tomorrow') {
                      widget.onMoveToTomorrow();
                    } else if (val == 'delete') {
                      widget.onDelete();
                    } else if (val == 'expand') {
                      setState(() => _expanded = !_expanded);
                    } else if (val == 'dossier') {
                      widget.onOpenDossier?.call();
                    } else if (val == 'schedule') {
                      widget.onScheduleTime?.call();
                    } else if (val == 'focus') {
                      widget.onFocusTask?.call();
                    } else if (val == 'stopwatch') {
                      GoRouter.maybeOf(context)?.go(
                        '/focus?mode=stopwatch&taskId=${Uri.encodeComponent(task.id)}&title=${Uri.encodeComponent(task.title)}',
                      );
                    } else if (val == 'remind') {
                      widget.onScheduleReminder?.call();
                    } else if (val == 'someday') {
                      widget.onParkSomeday?.call();
                    } else if (val == 'edit') {
                      widget.onEditDetails?.call();
                    } else if (val == 'stack_top') {
                      widget.onMoveUpStack?.call();
                    } else if (val.startsWith('slot_')) {
                      final key = val.substring(5);
                      final part = DayPart.values.firstWhere(
                        (e) => e.name == key,
                        orElse: () => DayPart.anytime,
                      );
                      widget.onAssignDayPart?.call(part);
                    }
                  },
                  itemBuilder: (ctx) => [
                    if (widget.onEditDetails != null)
                      const PopupMenuItem(value: 'edit', child: Text('Edit Details, Attachments & Research', style: TextStyle(fontSize: 12))),
                    if (!isDone && widget.onMoveUpStack != null)
                      const PopupMenuItem(value: 'stack_top', child: Text('Stack at Top of Queue', style: TextStyle(fontSize: 12))),
                    if (!isDone && widget.onFocusTask != null)
                      PopupMenuItem(value: 'focus', child: Text('Start ${task.effectivePomodoroMinutes}m Pomodoro', style: const TextStyle(fontSize: 12))),
                    if (!isDone)
                      const PopupMenuItem(value: 'stopwatch', child: Text('Track Elapsed Time (Stopwatch)', style: TextStyle(fontSize: 12))),
                    if (widget.onScheduleReminder != null && !isDone)
                      const PopupMenuItem(value: 'remind', child: Text('Set Android Reminder', style: TextStyle(fontSize: 12))),
                    if (widget.onScheduleTime != null)
                      const PopupMenuItem(value: 'schedule', child: Text('Schedule Time Block', style: TextStyle(fontSize: 12))),
                    if (widget.onAssignDayPart != null) ...[
                      for (final part in DayPart.ordered)
                        if (part != task.dayPart)
                          PopupMenuItem(
                            value: 'slot_${part.name}',
                            child: Text('Move to ${part.displayName}', style: const TextStyle(fontSize: 12)),
                          ),
                    ],
                    if (widget.onOpenDossier != null)
                      const PopupMenuItem(value: 'dossier', child: Text('Executive Dossier', style: TextStyle(fontSize: 12))),
                    const PopupMenuItem(value: 'tomorrow', child: Text('Move to Tomorrow', style: TextStyle(fontSize: 12))),
                    if (widget.onParkSomeday != null)
                      const PopupMenuItem(value: 'someday', child: Text('Park in Someday / Waiting', style: TextStyle(fontSize: 12))),
                    if (task.subtasks.isNotEmpty)
                      PopupMenuItem(value: 'expand', child: Text(_expanded ? 'Hide Subtasks' : 'View Subtasks', style: const TextStyle(fontSize: 12))),
                    const PopupMenuItem(value: 'delete', child: Text('Delete Task', style: TextStyle(fontSize: 12, color: Colors.red))),
                  ],
                ),
              ],
            ),

            // Subtasks accordion
            if (_expanded && task.subtasks.isNotEmpty) ...[
              const Divider(height: 16),
              ...task.subtasks.map((sub) {
                return Padding(
                  padding: const EdgeInsets.only(left: 34, bottom: 4),
                  child: Row(
                    children: [
                      Checkbox(
                        value: sub.isCompleted,
                        activeColor: primaryColor,
                        onChanged: (_) => widget.onToggleSubtask(sub.id),
                      ),
                      Expanded(
                        child: Text(
                          sub.title,
                          style: TextStyle(
                            fontSize: 12,
                            decoration: sub.isCompleted ? TextDecoration.lineThrough : null,
                            color: sub.isCompleted ? Colors.grey : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
      ),
    );

    if (!widget.enableDayPartDrag || widget.onAssignDayPart == null) {
      return RepaintBoundary(child: cardContent);
    }

    return RepaintBoundary(
      child: LongPressDraggable<TaskItem>(
        delay: const Duration(milliseconds: 160),
        data: task,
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
                border: Border.all(color: primaryColor, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(task.dayPart.icon, size: 15, color: primaryColor),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      task.title,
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
