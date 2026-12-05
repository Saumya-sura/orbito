import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../../domain/models/task_item.dart';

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

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CalmCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                      Row(
                        children: [
                          if (task.isTopPriority) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: CalmColors.priorityHigh.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('Top 3', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: CalmColors.priorityHigh)),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              task.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                decoration: isDone ? TextDecoration.lineThrough : null,
                                color: isDone ? Colors.grey : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('${task.estimatedDurationMinutes}m', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          if (task.dayPart != DayPart.anytime)
                            DayPartBadge(dayPart: task.dayPart, compact: true),
                          if (task.hasClockTime)
                            Text('• ${task.dueTime}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          if (task.postponedCount > 0)
                            Text('• Moved ${task.postponedCount}x', style: const TextStyle(fontSize: 10, color: Colors.amber)),
                          if (task.urlLink != null)
                            const Icon(Icons.link, size: 12, color: Colors.blueGrey),
                        ],
                      ),
                    ],
                  ),
                ),

                // 1-Tap Focus Launcher for Pending Tasks
                if (!isDone && widget.onFocusTask != null) ...[
                  IconButton(
                    icon: Icon(Icons.play_circle_outline, size: 20, color: primaryColor),
                    tooltip: 'Focus on this task',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: widget.onFocusTask,
                  ),
                ],

                // Priority Chip
                PriorityChip(priority: task.priority),

                // Menu
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 18),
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
                    if (!isDone && widget.onFocusTask != null)
                      const PopupMenuItem(value: 'focus', child: Text('Focus on This Task', style: TextStyle(fontSize: 12))),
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
    );
  }
}
