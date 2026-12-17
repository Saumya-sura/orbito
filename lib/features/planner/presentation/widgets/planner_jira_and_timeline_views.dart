import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/attachment_research_section.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../../../habits/presentation/cubit/habits_state.dart';
import '../../domain/models/task_item.dart';
import 'planner_power_sheets.dart';

/// Deterministic auto-scheduler and time parsing helpers for Planner Timeline.
class PlannerScheduleHelper {
  static TimeOfDay? parseDueHourMinute(String? due) {
    if (due == null || due.trim().isEmpty) return null;
    final lower = due.trim().toLowerCase();
    final m = RegExp(r'^(\d{1,2})(?::(\d{2}))?(?:\s*(am|pm))?$').firstMatch(lower);
    if (m != null && (m.group(2) != null || m.group(3) != null)) {
      var h = int.tryParse(m.group(1)!) ?? 9;
      final min = int.tryParse(m.group(2) ?? '0') ?? 0;
      final ampm = m.group(3);
      if (ampm == 'pm' && h < 12) h += 12;
      if (ampm == 'am' && h == 12) h = 0;
      return TimeOfDay(hour: h.clamp(0, 23), minute: min.clamp(0, 59));
    }
    return null;
  }

  /// Auto-places unscheduled pending [tasks] into open hourly slots (`06:00`–`22:00`),
  /// respecting each task's preferred [DayPart] window first before spilling to any free hour.
  static List<TaskItem> autoScheduleTasksIntoFreeHours(List<TaskItem> tasks) {
    final occupiedHours = <int>{};
    for (final t in tasks) {
      final parsed = parseDueHourMinute(t.dueTime);
      if (parsed != null) {
        final spanHours = ((t.estimatedDurationMinutes - 1) ~/ 60) + 1;
        for (int offset = 0; offset < spanHours; offset++) {
          occupiedHours.add((parsed.hour + offset).clamp(6, 22));
        }
      }
    }

    List<int> windowForPart(DayPart part) {
      switch (part) {
        case DayPart.morning:
          return [8, 9, 10, 11, 7, 6];
        case DayPart.afternoon:
          return [12, 13, 14, 15, 16];
        case DayPart.evening:
          return [17, 18, 19, 20];
        case DayPart.night:
          return [21, 22];
        case DayPart.anytime:
          return [9, 10, 11, 14, 15, 16, 17, 18, 19, 8, 12, 13, 20, 21, 22, 6, 7];
      }
    }

    final unscheduled = tasks
        .where((t) => !t.isCompleted && parseDueHourMinute(t.dueTime) == null)
        .toList()
      ..sort((a, b) {
        if (a.isTopPriority != b.isTopPriority) return a.isTopPriority ? -1 : 1;
        return b.priority.index.compareTo(a.priority.index);
      });

    final updates = <TaskItem>[];
    for (final task in unscheduled) {
      final candidates = [
        ...windowForPart(task.dayPart),
        for (int h = 6; h <= 22; h++) h,
      ];
      int? chosenHour;
      for (final h in candidates) {
        if (!occupiedHours.contains(h)) {
          chosenHour = h;
          break;
        }
      }
      if (chosenHour == null) break;
      final spanHours = ((task.estimatedDurationMinutes - 1) ~/ 60) + 1;
      for (int offset = 0; offset < spanHours; offset++) {
        occupiedHours.add((chosenHour + offset).clamp(6, 22));
      }
      final hhmm = '${chosenHour.toString().padLeft(2, '0')}:00';
      updates.add(task.copyWith(dueTime: hhmm));
    }

    return updates;
  }
}

/// Jira-style horizontal lane board allowing drag-and-drop movement of tasks between
/// Anytime, Morning, Afternoon, Evening, and Night buckets.
class PlannerDayBoardView extends StatelessWidget {
  final List<TaskItem> tasks;
  final void Function(TaskItem task, DayPart targetPart) onMoveTaskToDayPart;
  final void Function(TaskItem task) onToggleTask;
  final void Function(TaskItem task) onFocusTask;
  final void Function(DayPart part) onAddTaskInDayPart;

  static List<DayPart> get _boardLanes => DayPart.ordered;

  const PlannerDayBoardView({
    super.key,
    required this.tasks,
    required this.onMoveTaskToDayPart,
    required this.onToggleTask,
    required this.onFocusTask,
    required this.onAddTaskInDayPart,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: Text(
            'JIRA DAY BOARD — DRAG TICKETS ACROSS ANYTIME, MORNING, AFTERNOON, EVENING & NIGHT',
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.85, color: Colors.grey),
          ),
        ),
        // Always-visible 5-slot Quick Drop Bar (lets phone users drop onto off-screen lanes effortlessly)
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _boardLanes.map((part) {
            final accent = part.accentColor(isDark);
            final count = tasks.where((t) => t.dayPart == part).length;
            return DragTarget<TaskItem>(
              onWillAcceptWithDetails: (details) => details.data.dayPart != part,
              onAcceptWithDetails: (details) => onMoveTaskToDayPart(details.data, part),
              builder: (context, candidateData, _) {
                final hovered = candidateData.isNotEmpty;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: hovered
                        ? accent.withValues(alpha: 0.25)
                        : accent.withValues(alpha: isDark ? 0.10 : 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: hovered ? accent : accent.withValues(alpha: 0.35),
                      width: hovered ? 1.8 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(part.icon, size: 13, color: accent),
                      const SizedBox(width: 4),
                      Text(
                        '${part.displayName} ($count)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: hovered ? FontWeight.w800 : FontWeight.w600,
                          color: hovered ? accent : null,
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final fitAllDesktop = constraints.maxWidth >= 1040;
            Widget buildLane(DayPart part, {double? fixedWidth}) {
              final laneTasks = tasks.where((t) => t.dayPart == part).toList()
                ..sort(
                  (a, b) => ItemStackSorter.compare(
                    aDone: a.isCompleted,
                    bDone: b.isCompleted,
                    aTop: a.isTopPriority,
                    bTop: b.isTopPriority,
                    aStatus: a.status,
                    bStatus: b.status,
                    aPriority: a.priority,
                    bPriority: b.priority,
                    aStackOrder: a.stackOrder,
                    bStackOrder: b.stackOrder,
                    aCreatedAt: a.createdAt,
                    bCreatedAt: b.createdAt,
                  ),
                );
              final accent = part.accentColor(isDark);
              final totalMins = laneTasks.fold<int>(0, (s, t) => s + t.estimatedDurationMinutes);

              return DragTarget<TaskItem>(
                onWillAcceptWithDetails: (details) => details.data.dayPart != part,
                onAcceptWithDetails: (details) => onMoveTaskToDayPart(details.data, part),
                builder: (context, candidateData, rejectedData) {
                  final isHovered = candidateData.isNotEmpty;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: fixedWidth,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isHovered
                          ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
                          : (isDark ? CalmColors.darkSurface : CalmColors.lightSurface),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isHovered
                            ? accent
                            : accent.withValues(alpha: 0.28),
                        width: isHovered ? 2.0 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(part.icon, size: 16, color: accent),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                part.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${laneTasks.length}',
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: accent),
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.add_rounded, size: 17, color: accent),
                              tooltip: 'Add task to ${part.displayName}',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                              onPressed: () => onAddTaskInDayPart(part),
                            ),
                          ],
                        ),
                        Text(
                          '${part.timeRangeLabel} • ${totalMins}m',
                          style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                        ),
                        const Divider(height: 14),
                        Expanded(
                          child: laneTasks.isEmpty
                              ? Center(
                                  child: Text(
                                    isHovered ? 'Drop ticket here' : 'Drag ticket here',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isHovered ? accent : Colors.grey,
                                      fontWeight: isHovered ? FontWeight.w700 : FontWeight.normal,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: laneTasks.length,
                                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                                  itemBuilder: (_, idx) {
                                    final task = laneTasks[idx];
                                    final ticket = _BoardTicketCard(
                                      task: task,
                                      accent: accent,
                                      primaryColor: primaryColor,
                                      onToggle: () => onToggleTask(task),
                                      onFocus: () => onFocusTask(task),
                                      onMoveToPart: (target) => onMoveTaskToDayPart(task, target),
                                    );
                                    return LongPressDraggable<TaskItem>(
                                      data: task,
                                      feedback: Material(
                                        elevation: 8,
                                        borderRadius: BorderRadius.circular(12),
                                        child: SizedBox(
                                          width: 224,
                                          child: ticket,
                                        ),
                                      ),
                                      childWhenDragging: Opacity(
                                        opacity: 0.35,
                                        child: ticket,
                                      ),
                                      child: ticket,
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  );
                },
              );
            }

            if (fitAllDesktop) {
              return SizedBox(
                height: 480,
                child: Row(
                  children: [
                    for (int i = 0; i < _boardLanes.length; i++) ...[
                      Expanded(child: buildLane(_boardLanes[i])),
                      if (i < _boardLanes.length - 1) const SizedBox(width: 10),
                    ],
                  ],
                ),
              );
            }

            return SizedBox(
              height: 460,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _boardLanes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => buildLane(_boardLanes[i], fixedWidth: 248),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _BoardTicketCard extends StatelessWidget {
  final TaskItem task;
  final Color accent;
  final Color primaryColor;
  final VoidCallback onToggle;
  final VoidCallback onFocus;
  final ValueChanged<DayPart> onMoveToPart;

  const _BoardTicketCard({
    required this.task,
    required this.accent,
    required this.primaryColor,
    required this.onToggle,
    required this.onFocus,
    required this.onMoveToPart,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: task.isTopPriority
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
                  task.isCompleted ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  size: 17,
                  color: task.isCompleted ? primaryColor : Colors.grey,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              PopupMenuButton<DayPart>(
                tooltip: 'Move to Morning / Afternoon / Evening / Night / Anytime',
                icon: const Icon(Icons.swap_horiz_rounded, size: 15, color: Colors.grey),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                onSelected: onMoveToPart,
                itemBuilder: (ctx) => DayPart.ordered
                    .map(
                      (p) => PopupMenuItem<DayPart>(
                        value: p,
                        child: Row(
                          children: [
                            Icon(p.icon, size: 15, color: p.accentColor(isDark)),
                            const SizedBox(width: 8),
                            Text(
                              p.displayName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: task.dayPart == p ? FontWeight.w800 : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
              Draggable<TaskItem>(
                data: task,
                feedback: Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 210,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: accent, width: 1.5),
                    ),
                    child: Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                child: const Tooltip(
                  message: 'Drag ticket to another DayPart',
                  child: Icon(Icons.drag_indicator_rounded, size: 16, color: Colors.grey),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              PriorityChip(priority: task.priority),
              const SizedBox(width: 6),
              Text(
                '${task.estimatedDurationMinutes}m',
                style: const TextStyle(fontSize: 10.5, color: Colors.grey, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              if (!task.isCompleted)
                InkWell(
                  onTap: onFocus,
                  child: Icon(Icons.play_circle_outline_rounded, size: 17, color: primaryColor),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Interactive Hourly Timeblock Timeline (`06:00 - 22:00`) supporting drag-to-hour
/// and one-tap **Auto-Plan Day** scheduling.
class PlannerHourlyTimelineView extends StatelessWidget {
  final List<TaskItem> tasks;
  final void Function(TaskItem task, int targetHour) onScheduleTaskToHour;
  final VoidCallback onAutoScheduleDay;
  final void Function(TaskItem task) onPickTime;
  final void Function(TaskItem task) onFocusTask;

  const PlannerHourlyTimelineView({
    super.key,
    required this.tasks,
    required this.onScheduleTaskToHour,
    required this.onAutoScheduleDay,
    required this.onPickTime,
    required this.onFocusTask,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final Map<int, List<TaskItem>> byHour = {};
    final List<TaskItem> unscheduled = [];

    for (final t in tasks) {
      final parsed = PlannerScheduleHelper.parseDueHourMinute(t.dueTime);
      if (parsed == null) {
        unscheduled.add(t);
      } else {
        byHour.putIfAbsent(parsed.hour, () => []).add(t);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (unscheduled.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'UNSCHEDULED BACKLOG (DRAG ONTO AN HOUR)',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: Colors.grey),
                ),
              ),
              ElevatedButton.icon(
                onPressed: onAutoScheduleDay,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                ),
                icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
                label: const Text('Auto-Plan Day', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: unscheduled.map((t) {
              final chip = CalmCard(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.drag_indicator_rounded, size: 14, color: Colors.grey),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 165),
                      child: Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          decoration: t.isCompleted ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${t.estimatedDurationMinutes}m',
                      style: TextStyle(fontSize: 10.5, color: primaryColor, fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                      icon: const Icon(Icons.schedule, size: 15),
                      tooltip: 'Assign Time Block',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                      onPressed: () => onPickTime(t),
                    ),
                  ],
                ),
              );
              return Draggable<TaskItem>(
                data: t,
                feedback: Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(12),
                  child: chip,
                ),
                childWhenDragging: Opacity(opacity: 0.35, child: chip),
                child: chip,
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
        ],
        const Text(
          'DAILY TIME BLOCKS (06:00 – 22:00)',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: Colors.grey),
        ),
        const SizedBox(height: 8),
        for (int hour = 6; hour <= 22; hour++)
          DragTarget<TaskItem>(
            onAcceptWithDetails: (details) => onScheduleTaskToHour(details.data, hour),
            builder: (context, candidateData, _) {
              final hasTasks = byHour[hour]?.isNotEmpty ?? false;
              final hovering = candidateData.isNotEmpty;
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: hovering
                      ? primaryColor.withValues(alpha: 0.2)
                      : (hasTasks
                          ? primaryColor.withValues(alpha: 0.08)
                          : (isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset).withValues(alpha: 0.55)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: hovering
                        ? primaryColor
                        : (hasTasks ? primaryColor.withValues(alpha: 0.35) : Colors.transparent),
                    width: hovering ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 52,
                      child: Text(
                        '${hour.toString().padLeft(2, '0')}:00',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: hasTasks || hovering ? primaryColor : Colors.grey,
                        ),
                      ),
                    ),
                    Expanded(
                      child: !hasTasks
                          ? Text(
                              hovering ? 'Drop to block at ${hour.toString().padLeft(2, '0')}:00' : 'Open focus slot',
                              style: TextStyle(
                                fontSize: 11,
                                color: hovering ? primaryColor : Colors.grey,
                                fontWeight: hovering ? FontWeight.w700 : FontWeight.normal,
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: byHour[hour]!.map((t) {
                                final row = Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.drag_indicator_rounded, size: 13, color: Colors.grey),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          '${t.title} (${t.estimatedDurationMinutes}m)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            decoration: t.isCompleted ? TextDecoration.lineThrough : null,
                                          ),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () => onPickTime(t),
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(horizontal: 4),
                                          child: Icon(Icons.schedule, size: 15, color: Colors.grey),
                                        ),
                                      ),
                                      if (!t.isCompleted)
                                        InkWell(
                                          onTap: () => onFocusTask(t),
                                          child: Padding(
                                            padding: const EdgeInsets.only(left: 4),
                                            child: Icon(Icons.play_circle_filled, size: 17, color: primaryColor),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                                return Draggable<TaskItem>(
                                  data: t,
                                  feedback: Material(
                                    elevation: 6,
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                                      child: Text('${t.title} (${t.estimatedDurationMinutes}m)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                    ),
                                  ),
                                  child: row,
                                );
                              }).toList(),
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Sunsama-style 7-Day Weekly Plan (Mon - Sun) with capacity bars, rich subtask/research cards,
/// Priority Habits stack, and a docked Daily Hourly Calendar (6 AM - 10 PM) for direct drag-to-timeblock.
class PlannerWeekMatrixView extends StatefulWidget {
  final DateTime referenceDate;
  final List<TaskItem> allTasks;
  final void Function(TaskItem task, String targetDateStr) onMoveTaskToDate;
  final void Function(TaskItem task) onToggleTask;
  final void Function(TaskItem task) onFocusTask;
  final void Function(DateTime date) onAddTaskOnDate;
  final void Function(TaskItem task, String subtaskId)? onToggleSubtask;
  final void Function(TaskItem task, String targetDateStr, int hour)? onScheduleTaskDateAndHour;
  final void Function(TaskItem task)? onEditTask;
  final double dailyCapacityHours;
  final List<HabitWithStats> habitsWithStats;
  final void Function(String habitId)? onToggleHabit;
  final void Function(HabitWithStats habit)? onFocusHabit;

  const PlannerWeekMatrixView({
    super.key,
    required this.referenceDate,
    required this.allTasks,
    required this.onMoveTaskToDate,
    required this.onToggleTask,
    required this.onFocusTask,
    required this.onAddTaskOnDate,
    this.onToggleSubtask,
    this.onScheduleTaskDateAndHour,
    this.onEditTask,
    this.dailyCapacityHours = 6.0,
    this.habitsWithStats = const [],
    this.onToggleHabit,
    this.onFocusHabit,
  });

  @override
  State<PlannerWeekMatrixView> createState() => _PlannerWeekMatrixViewState();
}

class _PlannerWeekMatrixViewState extends State<PlannerWeekMatrixView> {
  late DateTime _calendarDay;
  bool _mobileShowCalendar = false;

  @override
  void initState() {
    super.initState();
    _calendarDay = DateTime(
      widget.referenceDate.year,
      widget.referenceDate.month,
      widget.referenceDate.day,
    );
  }

  @override
  void didUpdateWidget(covariant PlannerWeekMatrixView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.referenceDate != widget.referenceDate) {
      _calendarDay = DateTime(
        widget.referenceDate.year,
        widget.referenceDate.month,
        widget.referenceDate.day,
      );
    }
  }

  static String _formatClockHours(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return '$h:${m.toString().padLeft(2, '0')}';
  }

  static List<TaskItem> _sortedDayTasks(List<TaskItem> raw) {
    final copy = List<TaskItem>.from(raw);
    copy.sort(
      (a, b) => ItemStackSorter.compare(
        aDone: a.isCompleted,
        bDone: b.isCompleted,
        aTop: a.isTopPriority,
        bTop: b.isTopPriority,
        aStatus: a.status,
        bStatus: b.status,
        aPriority: a.priority,
        bPriority: b.priority,
        aStackOrder: a.stackOrder,
        bStackOrder: b.stackOrder,
        aCreatedAt: a.createdAt,
        bCreatedAt: b.createdAt,
      ),
    );
    return copy;
  }

  Widget _buildWeekColumnsStrip(
    List<DateTime> weekDays,
    String todayStr,
    Color primaryColor,
    bool isDark,
  ) {
    final capacityMins = (widget.dailyCapacityHours * 60).round().clamp(60, 720);
    return SizedBox(
      height: 510,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: weekDays.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (ctx, i) {
          final day = weekDays[i];
          final dateStr = DateFormat('yyyy-MM-dd').format(day);
          final isToday = dateStr == todayStr;
          final isCalendarSelected = dateStr == DateFormat('yyyy-MM-dd').format(_calendarDay);
          final dayTasks = _sortedDayTasks(
            widget.allTasks.where((t) => t.plannedDate == dateStr).toList(),
          );
          final accent = isToday ? primaryColor : const Color(0xFF4C9A9A);
          final totalMins = dayTasks.fold<int>(0, (s, t) => s + t.estimatedDurationMinutes);
          final remainingMins = dayTasks
              .where((t) => !t.isCompleted)
              .fold<int>(0, (s, t) => s + t.estimatedDurationMinutes);
          final capRatio = (totalMins / capacityMins).clamp(0.0, 1.0);
          final overCap = totalMins > capacityMins;
          final dayHabits = widget.habitsWithStats
              .where((h) => h.habit.isScheduledOn(day))
              .toList()
            ..sort(
              (a, b) => ItemStackSorter.compare(
                aDone: isToday ? a.isCompletedToday : false,
                bDone: isToday ? b.isCompletedToday : false,
                aStatus: a.habit.status,
                bStatus: b.habit.status,
                aPriority: a.habit.priority,
                bPriority: b.habit.priority,
                aStackOrder: a.habit.stackOrder,
                bStackOrder: b.habit.stackOrder,
                aCreatedAt: a.habit.createdAt,
                bCreatedAt: b.habit.createdAt,
              ),
            );

          return DragTarget<TaskItem>(
            onWillAcceptWithDetails: (d) => d.data.plannedDate != dateStr,
            onAcceptWithDetails: (d) => widget.onMoveTaskToDate(d.data, dateStr),
            builder: (context, candidates, _) {
              final hovered = candidates.isNotEmpty;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 266,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: hovered
                      ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
                      : (isDark ? CalmColors.darkSurface : CalmColors.lightSurface),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: hovered
                        ? accent
                        : (isCalendarSelected
                            ? primaryColor
                            : accent.withValues(alpha: 0.26)),
                    width: hovered || isCalendarSelected ? 1.8 : 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sunsama Day Header: Monday + Date + Planned Hours
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() => _calendarDay = day),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        DateFormat('EEEE').format(day),
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: isToday ? primaryColor : null,
                                        ),
                                      ),
                                    ),
                                    if (isToday) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: primaryColor,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: const Text(
                                          'TODAY',
                                          style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                Text(
                                  DateFormat('MMMM d').format(day),
                                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _formatClockHours(totalMins),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: overCap ? CalmColors.priorityHigh : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Capacity Gauge Bar directly under Day Header (Sunsama style)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: capRatio,
                        minHeight: 4.5,
                        backgroundColor: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          overCap ? CalmColors.priorityHigh : primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Full-width subtle + Add task button
                    InkWell(
                      onTap: () => widget.onAddTaskOnDate(day),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.add_rounded, size: 15, color: primaryColor),
                                const SizedBox(width: 4),
                                const Text(
                                  'Add task',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.grey),
                                ),
                              ],
                            ),
                            Text(
                              '${_formatClockHours(remainingMins)} left',
                              style: const TextStyle(fontSize: 10, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (dayHabits.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: dayHabits.take(4).map((hws) {
                            final done = isToday && hws.isCompletedToday;
                            return Padding(
                              padding: const EdgeInsets.only(right: 5),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: isToday && widget.onToggleHabit != null
                                    ? () => widget.onToggleHabit!(hws.habit.id)
                                    : null,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: done
                                        ? Colors.grey.withValues(alpha: 0.14)
                                        : primaryColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: done
                                          ? Colors.grey.withValues(alpha: 0.25)
                                          : primaryColor.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        done ? Icons.check_circle : Icons.bolt_rounded,
                                        size: 11,
                                        color: done ? Colors.grey : primaryColor,
                                      ),
                                      const SizedBox(width: 3),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 96),
                                        child: Text(
                                          hws.habit.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            decoration: done ? TextDecoration.lineThrough : null,
                                            color: done ? Colors.grey : null,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),

                    // Sorted Tasks Stack (Remaining Top -> Completed Bottom)
                    Expanded(
                      child: dayTasks.isEmpty
                          ? Center(
                              child: Text(
                                hovered ? 'Drop on ${DateFormat('EEE').format(day)}' : 'Open day — drag tasks here',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: hovered ? accent : Colors.grey,
                                  fontWeight: hovered ? FontWeight.w700 : FontWeight.normal,
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: dayTasks.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 8),
                              itemBuilder: (_, idx) {
                                final task = dayTasks[idx];
                                final card = _WeekSunsamaCard(
                                  task: task,
                                  accent: accent,
                                  primaryColor: primaryColor,
                                  onToggle: () => widget.onToggleTask(task),
                                  onFocus: () => widget.onFocusTask(task),
                                  onEdit: widget.onEditTask != null ? () => widget.onEditTask!(task) : null,
                                  onToggleSubtask: widget.onToggleSubtask != null
                                      ? (subId) => widget.onToggleSubtask!(task, subId)
                                      : null,
                                );
                                return Draggable<TaskItem>(
                                  data: task,
                                  feedback: Material(
                                    elevation: 8,
                                    borderRadius: BorderRadius.circular(12),
                                    child: SizedBox(width: 242, child: card),
                                  ),
                                  childWhenDragging: Opacity(opacity: 0.35, child: card),
                                  child: card,
                                );
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildDockedDayCalendar(Color primaryColor, bool isDark) {
    final calDateStr = DateFormat('yyyy-MM-dd').format(_calendarDay);
    final dayTasks = _sortedDayTasks(
      widget.allTasks.where((t) => t.plannedDate == calDateStr).toList(),
    );
    final byHour = <int, List<TaskItem>>{};
    for (final t in dayTasks) {
      final parsed = PlannerScheduleHelper.parseDueHourMinute(t.dueTime);
      if (parsed != null) {
        byHour.putIfAbsent(parsed.hour, () => []).add(t);
      }
    }

    return Container(
      height: 510,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('EEE').format(_calendarDay).toUpperCase(),
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.grey, letterSpacing: 1.0),
                    ),
                    Text(
                      '${_calendarDay.day} ${DateFormat('MMM').format(_calendarDay)}',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: primaryColor),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_left, size: 18),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _calendarDay = _calendarDay.subtract(const Duration(days: 1))),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, size: 18),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _calendarDay = _calendarDay.add(const Duration(days: 1))),
              ),
            ],
          ),
          const Text(
            'Drop tasks onto an hour to timeblock',
            style: TextStyle(fontSize: 10, color: Colors.grey),
          ),
          const Divider(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: 17, // 6 AM .. 22 PM
              itemBuilder: (_, idx) {
                final hour = 6 + idx;
                final slotTasks = byHour[hour] ?? const <TaskItem>[];
                final label = hour < 12
                    ? '$hour AM'
                    : (hour == 12 ? '12 PM' : '${hour - 12} PM');

                return DragTarget<TaskItem>(
                  onWillAcceptWithDetails: (_) => widget.onScheduleTaskDateAndHour != null,
                  onAcceptWithDetails: (d) =>
                      widget.onScheduleTaskDateAndHour?.call(d.data, calDateStr, hour),
                  builder: (context, candidates, _) {
                    final hovered = candidates.isNotEmpty;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                      decoration: BoxDecoration(
                        color: hovered
                            ? primaryColor.withValues(alpha: 0.14)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border(
                          top: BorderSide(
                            color: (isDark ? CalmColors.darkBorder : CalmColors.lightBorder)
                                .withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 42,
                            child: Text(
                              label,
                              style: const TextStyle(fontSize: 9.5, color: Colors.grey, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Expanded(
                            child: slotTasks.isEmpty
                                ? SizedBox(
                                    height: 18,
                                    child: hovered
                                        ? Text(
                                            'Drop at $label',
                                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: primaryColor),
                                          )
                                        : null,
                                  )
                                : Column(
                                    children: slotTasks.map((t) {
                                      final blockColor = t.isCompleted
                                          ? Colors.grey
                                          : (t.priority == Priority.urgent || t.priority == Priority.high
                                              ? const Color(0xFFD99A4E)
                                              : (t.dayPart == DayPart.morning
                                                  ? const Color(0xFF5FA8D3)
                                                  : const Color(0xFF7D6BBE)));
                                      return InkWell(
                                        onTap: widget.onEditTask != null
                                            ? () => widget.onEditTask!(t)
                                            : () => widget.onFocusTask(t),
                                        child: Container(
                                          width: double.infinity,
                                          margin: const EdgeInsets.only(bottom: 3),
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: blockColor.withValues(alpha: isDark ? 0.28 : 0.22),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: blockColor.withValues(alpha: 0.45)),
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '${t.title} (${t.estimatedDurationMinutes}m)',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    decoration: t.isCompleted ? TextDecoration.lineThrough : null,
                                                  ),
                                                ),
                                              ),
                                              if (!t.isCompleted)
                                                InkWell(
                                                  onTap: () => widget.onFocusTask(t),
                                                  child: Icon(Icons.play_arrow_rounded, size: 14, color: primaryColor),
                                                ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final baseDay = DateTime(widget.referenceDate.year, widget.referenceDate.month, widget.referenceDate.day);
    final monday = baseDay.subtract(Duration(days: baseDay.weekday - 1));
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final weekDays = List.generate(7, (i) => monday.add(Duration(days: i)));
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                '7-DAY WEEK MATRIX • ${DateFormat('MMM d').format(weekDays.first).toUpperCase()} – ${DateFormat('MMM d').format(weekDays.last).toUpperCase()}',
                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.9, color: Colors.grey),
              ),
              if (!isWide)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Week Columns', style: TextStyle(fontSize: 10.5)),
                      visualDensity: VisualDensity.compact,
                      selected: !_mobileShowCalendar,
                      onSelected: (_) => setState(() => _mobileShowCalendar = false),
                    ),
                    ChoiceChip(
                      label: Text('Calendar (${DateFormat('EEE d').format(_calendarDay)})', style: const TextStyle(fontSize: 10.5)),
                      visualDensity: VisualDensity.compact,
                      selected: _mobileShowCalendar,
                      onSelected: (_) => setState(() => _mobileShowCalendar = true),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildWeekColumnsStrip(weekDays, todayStr, primaryColor, isDark)),
              const SizedBox(width: 12),
              SizedBox(width: 266, child: _buildDockedDayCalendar(primaryColor, isDark)),
            ],
          )
        else if (_mobileShowCalendar)
          _buildDockedDayCalendar(primaryColor, isDark)
        else
          _buildWeekColumnsStrip(weekDays, todayStr, primaryColor, isDark),
      ],
    );
  }
}

class _WeekSunsamaCard extends StatelessWidget {
  final TaskItem task;
  final Color accent;
  final Color primaryColor;
  final VoidCallback onToggle;
  final VoidCallback onFocus;
  final VoidCallback? onEdit;
  final ValueChanged<String>? onToggleSubtask;

  const _WeekSunsamaCard({
    required this.task,
    required this.accent,
    required this.primaryColor,
    required this.onToggle,
    required this.onFocus,
    this.onEdit,
    this.onToggleSubtask,
  });

  static String _fmtMin(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    return '$h:${m.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDone = task.isCompleted;
    final researchCount = task.connectedNoteIds.length;
    final attachCount = task.attachments.length + (task.urlLink != null && task.urlLink!.trim().isNotEmpty ? 1 : 0);

    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDone
              ? (isDark ? CalmColors.darkSurfaceInset.withValues(alpha: 0.5) : CalmColors.lightSurfaceInset.withValues(alpha: 0.65))
              : (isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDone
                ? Colors.grey.withValues(alpha: 0.2)
                : (task.isTopPriority
                    ? CalmColors.priorityHigh.withValues(alpha: 0.55)
                    : accent.withValues(alpha: 0.22)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: onToggle,
                  child: Icon(
                    isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    size: 17,
                    color: isDone ? primaryColor : Colors.grey,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    task.title,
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
                const SizedBox(width: 4),
                Text(
                  _fmtMin(task.estimatedDurationMinutes),
                  style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            if (task.hasClockTime || task.status == TaskStatus.inProgress || task.status == TaskStatus.blocked || task.priority == Priority.high || task.priority == Priority.urgent) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 5,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (task.hasClockTime)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD99A4E).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        task.dueTime!,
                        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFFC47B2B)),
                      ),
                    ),
                  if (task.status == TaskStatus.inProgress || task.status == TaskStatus.blocked)
                    ItemStatusChip(status: task.status, compact: true),
                  if (task.priority == Priority.high || task.priority == Priority.urgent)
                    PriorityChip(priority: task.priority),
                ],
              ),
            ],
            if (task.subtasks.isNotEmpty) ...[
              const SizedBox(height: 6),
              ...task.subtasks.take(3).map(
                (sub) => InkWell(
                  onTap: onToggleSubtask != null ? () => onToggleSubtask!(sub.id) : null,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(
                      children: [
                        Icon(
                          sub.isCompleted ? Icons.check_circle : Icons.radio_button_unchecked,
                          size: 12,
                          color: sub.isCompleted ? primaryColor : Colors.grey,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            sub.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              decoration: sub.isCompleted ? TextDecoration.lineThrough : null,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              children: [
                if (!isDone)
                  InkWell(
                    onTap: onFocus,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.timer_outlined, size: 11, color: primaryColor),
                          const SizedBox(width: 2),
                          Text('${task.effectivePomodoroMinutes}m', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: primaryColor)),
                        ],
                      ),
                    ),
                  ),
                if (attachCount > 0) ...[
                  const SizedBox(width: 5),
                  Icon(Icons.attach_file_rounded, size: 11.5, color: Colors.blueGrey.shade400),
                  Text('$attachCount', style: const TextStyle(fontSize: 9.5, color: Colors.grey)),
                ],
                if (researchCount > 0) ...[
                  const SizedBox(width: 5),
                  const Icon(Icons.menu_book_rounded, size: 11.5, color: Color(0xFF9C8CE0)),
                  Text('$researchCount', style: const TextStyle(fontSize: 9.5, color: Color(0xFF9C8CE0))),
                ],
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '#${task.category.toLowerCase().replaceAll(' ', '_')}',
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 9.5, color: Colors.grey, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Calm undated "Someday / Waiting For" Parking Lot shelf keeping ideas off daily rollover.
class PlannerSomedayShelfView extends StatefulWidget {
  final List<TaskItem> somedayTasks;
  final Future<void> Function(String title) onAddSomedayTask;
  final void Function(TaskItem task) onPullToToday;
  final void Function(TaskItem task) onDeleteSomeday;

  const PlannerSomedayShelfView({
    super.key,
    required this.somedayTasks,
    required this.onAddSomedayTask,
    required this.onPullToToday,
    required this.onDeleteSomeday,
  });

  @override
  State<PlannerSomedayShelfView> createState() => _PlannerSomedayShelfViewState();
}

class _PlannerSomedayShelfViewState extends State<PlannerSomedayShelfView> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final clean = _ctrl.text.trim();
    if (clean.isEmpty) return;
    _ctrl.clear();
    await widget.onAddSomedayTask(clean);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SOMEDAY / WAITING FOR SHELF',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Colors.grey),
        ),
        const SizedBox(height: 4),
        const Text(
          'Park undated ideas or delegated follow-ups without cluttering Today or Tomorrow Rollover.',
          style: TextStyle(fontSize: 11.5, color: Colors.grey),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                decoration: InputDecoration(
                  hintText: 'Park an idea or "Waiting on Alex..."',
                  isDense: true,
                  filled: true,
                  fillColor: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Park'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (widget.somedayTasks.isEmpty)
          const CalmCard(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'Someday shelf is empty — park deferred tasks here anytime from their ⋮ menu.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: Colors.grey),
              ),
            ),
          )
        else
          ...widget.somedayTasks.map(
            (t) {
              final staleDays = StaleBacklogHelper.staleAgeDaysForTask(t);
              final staleBadge = StaleBacklogHelper.badgeLabelForAgeDays(staleDays);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CalmCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Icon(Icons.inventory_2_outlined, size: 17, color: primaryColor),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(t.title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                                ),
                                if (staleBadge != null) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: (staleDays >= 30 ? CalmColors.error : CalmColors.warning)
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      staleBadge,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: staleDays >= 30 ? CalmColors.error : CalmColors.warning,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text('${t.estimatedDurationMinutes}m • ${t.priority.displayName}',
                                style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => widget.onPullToToday(t),
                        icon: Icon(Icons.today_rounded, size: 15, color: primaryColor),
                        label: const Text('Today', style: TextStyle(fontSize: 11)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 16, color: Colors.grey),
                        tooltip: 'Remove',
                        onPressed: () => widget.onDeleteSomeday(t),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// #57 Workflow Status Swimlanes (`Not Started | In Progress | Blocked | Done`)
/// allowing Jira-style drag-and-drop across task statuses alongside DayPart stacks.
class PlannerStatusBoardView extends StatelessWidget {
  final List<TaskItem> tasks;
  final void Function(TaskItem task, TaskStatus targetStatus) onMoveTaskToStatus;
  final void Function(TaskItem task) onToggleTask;
  final void Function(TaskItem task) onFocusTask;

  const PlannerStatusBoardView({
    super.key,
    required this.tasks,
    required this.onMoveTaskToStatus,
    required this.onToggleTask,
    required this.onFocusTask,
  });

  static const List<TaskStatus> _statusLanes = [
    TaskStatus.notStarted,
    TaskStatus.inProgress,
    TaskStatus.blocked,
    TaskStatus.completed,
  ];

  static Color _statusAccent(TaskStatus st, bool isDark) {
    switch (st) {
      case TaskStatus.notStarted:
        return isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
      case TaskStatus.inProgress:
        return const Color(0xFF38BDF8);
      case TaskStatus.blocked:
        return CalmColors.priorityHigh;
      case TaskStatus.completed:
        return CalmColors.success;
      case TaskStatus.cancelled:
        return Colors.grey;
    }
  }

  static IconData _statusIcon(TaskStatus st) {
    switch (st) {
      case TaskStatus.notStarted:
        return Icons.radio_button_unchecked_rounded;
      case TaskStatus.inProgress:
        return Icons.pending_actions_rounded;
      case TaskStatus.blocked:
        return Icons.block_rounded;
      case TaskStatus.completed:
        return Icons.check_circle_rounded;
      case TaskStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'WORKFLOW STATUS SWIMLANES — DRAG TICKET TO TRANSITION STATE',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: Colors.grey),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _statusLanes.map((st) {
            final count = tasks.where((t) => t.status == st).length;
            final accent = _statusAccent(st, isDark);
            return DragTarget<TaskItem>(
              onWillAcceptWithDetails: (d) => d.data.status != st,
              onAcceptWithDetails: (d) => onMoveTaskToStatus(d.data, st),
              builder: (context, candidates, _) {
                final hovered = candidates.isNotEmpty;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: hovered
                        ? accent.withValues(alpha: 0.25)
                        : accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: hovered ? accent : accent.withValues(alpha: 0.3),
                      width: hovered ? 1.8 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_statusIcon(st), size: 13, color: accent),
                      const SizedBox(width: 4),
                      Text(
                        '${st.displayName} ($count)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: hovered ? FontWeight.w800 : FontWeight.w600,
                          color: hovered ? accent : null,
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final fitDesktop = constraints.maxWidth >= 900;
            Widget buildColumn(TaskStatus st, {double? width}) {
              final laneTasks = tasks.where((t) => t.status == st).toList();
              final accent = _statusAccent(st, isDark);
              return DragTarget<TaskItem>(
                onWillAcceptWithDetails: (d) => d.data.status != st,
                onAcceptWithDetails: (d) => onMoveTaskToStatus(d.data, st),
                builder: (context, candidates, _) {
                  final hovered = candidates.isNotEmpty;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: width,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: hovered
                          ? accent.withValues(alpha: isDark ? 0.2 : 0.12)
                          : (isDark ? CalmColors.darkSurface : CalmColors.lightSurface),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: hovered ? accent : accent.withValues(alpha: 0.28),
                        width: hovered ? 2.0 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(_statusIcon(st), size: 16, color: accent),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                st.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${laneTasks.length}',
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: accent),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 14),
                        Expanded(
                          child: laneTasks.isEmpty
                              ? Center(
                                  child: Text(
                                    hovered ? 'Drop here' : 'No ${st.displayName.toLowerCase()}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: hovered ? accent : Colors.grey,
                                      fontWeight: hovered ? FontWeight.w700 : FontWeight.normal,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: laneTasks.length,
                                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                                  itemBuilder: (_, idx) {
                                    final task = laneTasks[idx];
                                    final ticket = Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? CalmColors.darkSurfaceInset
                                            : CalmColors.lightSurfaceInset,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: accent.withValues(alpha: 0.22)),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              GestureDetector(
                                                onTap: () => onToggleTask(task),
                                                child: Icon(
                                                  task.isCompleted
                                                      ? Icons.check_box_rounded
                                                      : Icons.check_box_outline_blank_rounded,
                                                  size: 17,
                                                  color: task.isCompleted ? primaryColor : Colors.grey,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  task.title,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w700,
                                                    decoration: task.isCompleted
                                                        ? TextDecoration.lineThrough
                                                        : null,
                                                  ),
                                                ),
                                              ),
                                              PopupMenuButton<TaskStatus>(
                                                icon: const Icon(Icons.swap_horiz_rounded, size: 15, color: Colors.grey),
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                                onSelected: (target) => onMoveTaskToStatus(task, target),
                                                itemBuilder: (_) => _statusLanes
                                                    .map(
                                                      (s) => PopupMenuItem(
                                                        value: s,
                                                        child: Text(s.displayName, style: const TextStyle(fontSize: 12)),
                                                      ),
                                                    )
                                                    .toList(),
                                              ),
                                              Draggable<TaskItem>(
                                                data: task,
                                                feedback: Material(
                                                  elevation: 8,
                                                  borderRadius: BorderRadius.circular(12),
                                                  child: Container(
                                                    width: 210,
                                                    padding: const EdgeInsets.all(10),
                                                    color: isDark
                                                        ? CalmColors.darkSurface
                                                        : CalmColors.lightSurface,
                                                    child: Text(
                                                      task.title,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                                    ),
                                                  ),
                                                ),
                                                child: const Icon(Icons.drag_indicator_rounded, size: 16, color: Colors.grey),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              PriorityChip(priority: task.priority),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  '${task.dayPart.shortLabel} • ${task.estimatedDurationMinutes}m',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                                                ),
                                              ),
                                              if (!task.isCompleted)
                                                InkWell(
                                                  onTap: () => onFocusTask(task),
                                                  child: Icon(Icons.play_circle_outline_rounded, size: 17, color: primaryColor),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                    return LongPressDraggable<TaskItem>(
                                      data: task,
                                      feedback: Material(
                                        elevation: 8,
                                        borderRadius: BorderRadius.circular(12),
                                        child: SizedBox(width: 220, child: ticket),
                                      ),
                                      childWhenDragging: Opacity(opacity: 0.35, child: ticket),
                                      child: ticket,
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  );
                },
              );
            }

            if (fitDesktop) {
              return SizedBox(
                height: 460,
                child: Row(
                  children: [
                    for (int i = 0; i < _statusLanes.length; i++) ...[
                      Expanded(child: buildColumn(_statusLanes[i])),
                      if (i < _statusLanes.length - 1) const SizedBox(width: 10),
                    ],
                  ],
                ),
              );
            }
            return SizedBox(
              height: 440,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _statusLanes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => buildColumn(_statusLanes[i], width: 244),
              ),
            );
          },
        ),
      ],
    );
  }
}
