import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../domain/models/routine_models.dart';
import '../../domain/models/task_item.dart';

class MorningStartupDialog extends StatefulWidget {
  final List<TaskItem> unfinishedYesterday;
  final List<TaskItem> todayTasks;
  final Function(String taskId, String newDate) onReschedule;
  final Function(TaskItem updatedTask)? onUpdateTask;
  final Function(String taskId)? onDropTask;
  final Function(MorningStartup startup) onComplete;

  const MorningStartupDialog({
    super.key,
    required this.unfinishedYesterday,
    required this.todayTasks,
    required this.onReschedule,
    this.onUpdateTask,
    this.onDropTask,
    required this.onComplete,
  });

  @override
  State<MorningStartupDialog> createState() => _MorningStartupDialogState();
}

class _MorningStartupDialogState extends State<MorningStartupDialog> {
  int _currentStep = 0;
  final _intentionController = TextEditingController();
  final Set<String> _selectedTopPriorityIds = {};
  late List<TaskItem> _yesterdayTasks;
  late List<TaskItem> _todayTasks;

  @override
  void initState() {
    super.initState();
    _yesterdayTasks = List.from(widget.unfinishedYesterday);
    _todayTasks = List.from(widget.todayTasks);
  }

  @override
  void dispose() {
    _intentionController.dispose();
    super.dispose();
  }

  void _finish() {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final startup = MorningStartup(
      id: const Uuid().v4(),
      routineDate: todayStr,
      intention: _intentionController.text.trim().isEmpty ? null : _intentionController.text.trim(),
      topPriorityTaskIds: _selectedTopPriorityIds.toList(),
      isCompleted: true,
      completedAt: DateTime.now(),
    );

    widget.onComplete(startup);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Morning Startup Routine'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Step Indicator
                Row(
                  children: [
                    _stepCircle(0, '1. Review Yesterday', primaryColor),
                    _stepDivider(primaryColor, _currentStep >= 1),
                    _stepCircle(1, '2. Top 3 Priorities', primaryColor),
                    _stepDivider(primaryColor, _currentStep >= 2),
                    _stepCircle(2, '3. Intention', primaryColor),
                  ],
                ),
                const SizedBox(height: 24),

                // Step Content
                Expanded(
                  child: _buildStepContent(primaryColor),
                ),

                // Bottom Navigation
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_currentStep > 0)
                      TextButton(
                        onPressed: () => setState(() => _currentStep--),
                        child: const Text('Back'),
                      )
                    else
                      const SizedBox(),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        if (_currentStep < 2) {
                          setState(() => _currentStep++);
                        } else {
                          _finish();
                        }
                      },
                      child: Text(_currentStep == 2 ? 'Begin Day ☀️' : 'Next Step'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepCircle(int step, String label, Color color) {
    final isActive = _currentStep == step;
    final isDone = _currentStep > step;

    return Expanded(
      child: Column(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: isDone ? color : (isActive ? color : Colors.grey.withValues(alpha: 0.3)),
            child: Text(
              '${step + 1}',
              style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, fontWeight: isActive ? FontWeight.bold : FontWeight.normal),
          ),
        ],
      ),
    );
  }

  Widget _stepDivider(Color color, bool active) {
    return Container(
      width: 16,
      height: 2,
      color: active ? color : Colors.grey.withValues(alpha: 0.3),
      margin: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  Widget _buildStepContent(Color primaryColor) {
    if (_currentStep == 0) {
      // Step 1: Yesterday's triage with Rollover Swipes + Bulk Actions
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final tomorrowStr =
          DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 1)));

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Unfinished Tasks from Yesterday', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    SizedBox(height: 4),
                    Text('Swipe right for Today, left to Drop, or roll all at once.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
              if (_yesterdayTasks.isNotEmpty)
                TextButton.icon(
                  onPressed: () {
                    final moving = List<TaskItem>.from(_yesterdayTasks);
                    for (final t in moving) {
                      widget.onReschedule(t.id, todayStr);
                    }
                    setState(() {
                      _todayTasks.addAll(moving.map((t) => t.copyWith(plannedDate: todayStr)));
                      _yesterdayTasks.clear();
                    });
                  },
                  icon: Icon(Icons.bolt_rounded, size: 16, color: primaryColor),
                  label: const Text('Roll All Today', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_yesterdayTasks.isEmpty)
            const Expanded(
              child: Center(
                child: Text('All caught up! No unfinished tasks from yesterday. 🎉', style: TextStyle(fontSize: 14)),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _yesterdayTasks.length,
                itemBuilder: (ctx, idx) {
                  final task = _yesterdayTasks[idx];
                  return Dismissible(
                    key: ValueKey('rollover_${task.id}'),
                    background: Container(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.today_rounded, size: 18, color: primaryColor),
                          const SizedBox(width: 6),
                          Text('Move to Today', style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                    ),
                    secondaryBackground: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('Drop Task', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                          SizedBox(width: 6),
                          Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                        ],
                      ),
                    ),
                    onDismissed: (dir) {
                      setState(() => _yesterdayTasks.removeAt(idx));
                      if (dir == DismissDirection.startToEnd) {
                        widget.onReschedule(task.id, todayStr);
                        setState(() => _todayTasks.add(task.copyWith(plannedDate: todayStr)));
                      } else {
                        widget.onDropTask?.call(task.id);
                      }
                    },
                    child: Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(task.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text('${task.estimatedDurationMinutes}m • ${task.priority.displayName}', style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              children: [
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryColor,
                                    foregroundColor: Colors.white,
                                    minimumSize: Size.zero,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  ),
                                  onPressed: () {
                                    widget.onReschedule(task.id, todayStr);
                                    setState(() {
                                      _yesterdayTasks.removeAt(idx);
                                      _todayTasks.add(task.copyWith(plannedDate: todayStr));
                                    });
                                  },
                                  child: const Text('Today', style: TextStyle(fontSize: 11)),
                                ),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: Size.zero,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  ),
                                  onPressed: () {
                                    widget.onReschedule(task.id, tomorrowStr);
                                    setState(() => _yesterdayTasks.removeAt(idx));
                                  },
                                  child: const Text('Tomorrow', style: TextStyle(fontSize: 11)),
                                ),
                                if (widget.onDropTask != null)
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      minimumSize: Size.zero,
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                      foregroundColor: Colors.redAccent,
                                    ),
                                    onPressed: () {
                                      widget.onDropTask!.call(task.id);
                                      setState(() => _yesterdayTasks.removeAt(idx));
                                    },
                                    child: const Text('Drop', style: TextStyle(fontSize: 11)),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      );
    } else if (_currentStep == 1) {
      // Step 2: Choose Top 3 Priorities & Assign Morning / Afternoon / Evening / Night
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Priorities & Day Blocks', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            'Picked: ${_selectedTopPriorityIds.length}/3 top priorities • Tap a time block to divide your day.',
            style: TextStyle(fontSize: 12, color: _selectedTopPriorityIds.length == 3 ? Colors.green : Colors.grey),
          ),
          const SizedBox(height: 14),
          if (_todayTasks.isEmpty)
            const Text('No tasks scheduled for today yet. Add some tasks first!')
          else
            Expanded(
              child: ListView.builder(
                itemCount: _todayTasks.length,
                itemBuilder: (ctx, idx) {
                  final task = _todayTasks[idx];
                  final isSelected = _selectedTopPriorityIds.contains(task.id);

                  return Card(
                    color: isSelected ? primaryColor.withValues(alpha: 0.1) : null,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CheckboxListTile(
                            title: Text(task.title, style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                            subtitle: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text('${task.estimatedDurationMinutes}m • ${task.category}'),
                                if (task.dayPart != DayPart.anytime)
                                  DayPartBadge(dayPart: task.dayPart, compact: true),
                              ],
                            ),
                            value: isSelected,
                            activeColor: primaryColor,
                            onChanged: (val) {
                              setState(() {
                                if (val == true) {
                                  if (_selectedTopPriorityIds.length < 3) {
                                    _selectedTopPriorityIds.add(task.id);
                                  }
                                } else {
                                  _selectedTopPriorityIds.remove(task.id);
                                }
                              });
                            },
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: DayPart.timeWindows.map((part) {
                                  final selectedSlot = task.dayPart == part;
                                  final accent = part.accentColor(isDark);
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      avatar: Icon(
                                        part.icon,
                                        size: 13,
                                        color: selectedSlot ? Colors.white : accent,
                                      ),
                                      label: Text(
                                        part.displayName,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: selectedSlot ? Colors.white : null,
                                        ),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      selected: selectedSlot,
                                      selectedColor: accent,
                                      onSelected: (_) {
                                        final updated = task.copyWith(
                                          dayPart: selectedSlot ? DayPart.anytime : part,
                                          clearDueTime: selectedSlot,
                                        );
                                        setState(() => _todayTasks[idx] = updated);
                                        widget.onUpdateTask?.call(updated);
                                      },
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      );
    } else {
      // Step 3: Intention
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Set Your Daily Intention', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text('What mindset or focal principle will guide your work today?', style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 20),
          TextField(
            controller: _intentionController,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'e.g. Focus on deep work for Kubernetes without multitasking. Maintain calm when debugging.',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      );
    }
  }
}
