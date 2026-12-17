import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/attachment_research_section.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../../../../shared/widgets/section_header.dart';
import '../cubit/habits_state.dart';
import '../widgets/habit_form_dialog.dart';
import '../widgets/habit_heatmap.dart';

class HabitDetailScreen extends StatefulWidget {
  final HabitWithStats item;
  final Function(String dateStr) onToggleDate;
  final Function(dynamic habit) onUpdate;
  final VoidCallback onDelete;

  const HabitDetailScreen({
    super.key,
    required this.item,
    required this.onToggleDate,
    required this.onUpdate,
    required this.onDelete,
  });

  @override
  State<HabitDetailScreen> createState() => _HabitDetailScreenState();
}

class _HabitDetailScreenState extends State<HabitDetailScreen> {
  late HabitWithStats _item;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
  }

  void _editHabit() async {
    final updated = await showDialog(
      context: context,
      builder: (ctx) => HabitFormDialog(habit: _item.habit),
    );
    if (!mounted) return;
    if (updated != null) {
      widget.onUpdate(updated);
      Navigator.pop(context);
    }
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Habit?'),
        content: Text('Are you sure you want to delete "${_item.habit.title}"? Completion history will also be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              widget.onDelete();
              Navigator.pop(context);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final habit = _item.habit;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Scaffold(
      appBar: AppBar(
        title: Text(habit.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: _editHabit,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            onPressed: _confirmDelete,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        children: [
          // Stat Badges
          Row(
            children: [
              Expanded(
                child: CalmCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('CURRENT STREAK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.bolt, color: primaryColor, size: 24),
                          const SizedBox(width: 4),
                          Text('${_item.currentStreak} days', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CalmCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('LONGEST STREAK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.emoji_events_outlined, color: Colors.amber, size: 24),
                          const SizedBox(width: 4),
                          Text('${_item.longestStreak} days', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Completion Rate Card
          CalmCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('30-DAY CONSISTENCY', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
                    const SizedBox(height: 4),
                    Text(
                      '${_item.completionRate.toStringAsFixed(1)}%',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: primaryColor),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      habit.frequencyType.displayName,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
                SizedBox(
                  width: 52,
                  height: 52,
                  child: CircularProgressIndicator(
                    value: _item.completionRate / 100,
                    strokeWidth: 6,
                    backgroundColor: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                    valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Priority, Workflow Status, Optional Pomodoro & Embedded Research Card
          CalmCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PriorityChip(priority: habit.priority),
                    ItemStatusChip(status: habit.status),
                    ActionChip(
                      avatar: Icon(Icons.timer_outlined, size: 15, color: primaryColor),
                      label: Text('Start ${habit.pomodoroMinutes}m Pomodoro'),
                      onPressed: () {
                        final encoded = Uri.encodeComponent(habit.title);
                        context.go('/focus?mode=pomodoro&title=$encoded&minutes=${habit.pomodoroMinutes}');
                      },
                    ),
                  ],
                ),
                if (habit.attachments.isNotEmpty || habit.connectedNoteIds.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  EmbeddedAttachmentsStrip(
                    attachments: habit.attachments,
                    connectedNoteIds: habit.connectedNoteIds,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Heatmap Card
          CalmCard(
            padding: const EdgeInsets.all(16),
            child: HabitHeatmap(
              habit: habit,
              completions: _item.completions,
              days: 70,
              onDateTapped: (dateStr) {
                widget.onToggleDate(dateStr);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Toggled completion for $dateStr'),
                    duration: const Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // Recent 14 Days History Log & Corrections
          const SectionHeader(
            title: 'Recent History & Corrections',
            subtitle: 'Tap any day to retroactively log or fix status',
          ),
          const SizedBox(height: 10),

          ...List.generate(14, (idx) {
            final date = DateTime.now().subtract(Duration(days: idx));
            final dateStr = DateFormat('yyyy-MM-dd').format(date);
            final isScheduled = habit.isScheduledOn(date);
            final isDone = _item.completions.any((c) => c.completionDate == dateStr && c.isCompleted);

            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder,
                    width: 0.8,
                  ),
                ),
                dense: true,
                tileColor: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                leading: Icon(
                  isDone
                      ? Icons.check_circle
                      : (isScheduled ? Icons.radio_button_unchecked : Icons.remove_circle_outline),
                  color: isDone
                      ? primaryColor
                      : (isScheduled ? Colors.grey : Colors.grey.withValues(alpha: 0.4)),
                ),
                title: Text(
                  DateFormat('EEEE, MMM d').format(date),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isDone ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                subtitle: Text(
                  isScheduled ? (isDone ? 'Completed' : 'Missed scheduled day') : 'Rest day (not scheduled)',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: TextButton(
                  onPressed: isScheduled ? () => widget.onToggleDate(dateStr) : null,
                  child: Text(isDone ? 'Undo' : 'Mark Done', style: const TextStyle(fontSize: 11)),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
