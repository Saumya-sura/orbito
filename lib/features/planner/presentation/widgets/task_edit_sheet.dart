import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/android_item_reminder_section.dart';
import '../../../../shared/widgets/attachment_research_section.dart';
import '../../../goals/data/repositories/goal_repository.dart';
import '../../../goals/domain/models/goal.dart';
import '../../domain/models/task_item.dart';

/// Rich task details sheet for updating Priority, Status, Subtasks, DayPart,
/// Optional Pomodoro Duration, Embedded Attachments & Linked Research Notes.
class TaskEditSheet extends StatefulWidget {
  final TaskItem task;
  final Future<void> Function(TaskItem updated) onSave;
  final VoidCallback? onLaunchPomodoro;

  const TaskEditSheet({
    super.key,
    required this.task,
    required this.onSave,
    this.onLaunchPomodoro,
  });

  static Future<void> show(
    BuildContext context, {
    required TaskItem task,
    required Future<void> Function(TaskItem updated) onSave,
    VoidCallback? onLaunchPomodoro,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TaskEditSheet(
        task: task,
        onSave: onSave,
        onLaunchPomodoro: onLaunchPomodoro,
      ),
    );
  }

  @override
  State<TaskEditSheet> createState() => _TaskEditSheetState();
}

class _TaskEditSheetState extends State<TaskEditSheet> {
  late TextEditingController _titleCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _subtaskCtrl;
  late Priority _priority;
  late TaskStatus _status;
  late DayPart _dayPart;
  late bool _isTopPriority;
  late int _estimatedMinutes;
  late int? _pomodoroMinutes;
  late String? _connectedGoalId;
  late List<TaskSubtask> _subtasks;
  late List<EmbeddedAttachment> _attachments;
  late List<String> _connectedNoteIds;
  List<Goal> _goals = const [];

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    _titleCtrl = TextEditingController(text: t.title);
    _descCtrl = TextEditingController(text: t.description ?? '');
    _subtaskCtrl = TextEditingController();
    _priority = t.priority;
    _status = t.status;
    _dayPart = t.dayPart;
    _isTopPriority = t.isTopPriority;
    _estimatedMinutes = t.estimatedDurationMinutes;
    _pomodoroMinutes = t.pomodoroMinutes;
    _connectedGoalId = t.connectedGoalId;
    _subtasks = List<TaskSubtask>.from(t.subtasks);
    _attachments = List<EmbeddedAttachment>.from(t.attachments);
    _connectedNoteIds = List<String>.from(t.connectedNoteIds);
    if (sl.isRegistered<GoalRepository>()) {
      _goals = sl<GoalRepository>().getAllGoals();
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _subtaskCtrl.dispose();
    super.dispose();
  }

  void _addSubtask() {
    final clean = _subtaskCtrl.text.trim();
    if (clean.isEmpty) return;
    setState(() {
      _subtasks.add(TaskSubtask(id: const Uuid().v4(), title: clean));
      _subtaskCtrl.clear();
    });
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final updated = widget.task.copyWith(
      title: title,
      description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      priority: _priority,
      status: _status,
      completedAt: _status == TaskStatus.completed
          ? (widget.task.completedAt ?? DateTime.now())
          : null,
      clearCompletedAt: _status != TaskStatus.completed,
      dueTime: widget.task.hasClockTime ? widget.task.dueTime : _dayPart.taskDueTimeValue,
      clearDueTime: !widget.task.hasClockTime && _dayPart == DayPart.anytime,
      isTopPriority: _isTopPriority,
      estimatedDurationMinutes: _estimatedMinutes,
      pomodoroMinutes: _pomodoroMinutes,
      clearPomodoroMinutes: _pomodoroMinutes == null,
      connectedGoalId: _connectedGoalId,
      subtasks: _subtasks,
      attachments: _attachments,
      connectedNoteIds: _connectedNoteIds,
    );
    await widget.onSave(updated);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final mq = MediaQuery.of(context);
    final isNarrow = mq.size.width < 400;

    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: (mq.size.height - mq.viewInsets.bottom - 16).clamp(240.0, mq.size.height * 0.92),
        ),
        child: Material(
          color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(isNarrow ? 16 : 20, 14, isNarrow ? 16 : 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'TASK DETAILS, STACK & RESEARCH',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: primaryColor,
                          ),
                        ),
                      ),
                      if (widget.onLaunchPomodoro != null && _status != TaskStatus.completed)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onLaunchPomodoro!();
                          },
                          icon: const Icon(Icons.timer_outlined, size: 15),
                          label: Text(
                            '${_pomodoroMinutes ?? _estimatedMinutes}m Focus',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Task Title',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes / Context',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),

              const Text('Priority', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  FilterChip(
                    label: const Text('Top 3 Focus', style: TextStyle(fontSize: 11)),
                    selected: _isTopPriority,
                    onSelected: (v) => setState(() => _isTopPriority = v),
                  ),
                  ...Priority.values.map(
                    (p) => ChoiceChip(
                      label: Text(p.displayName, style: const TextStyle(fontSize: 11)),
                      selected: _priority == p,
                      onSelected: (_) => setState(() => _priority = p),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              const Text('Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  TaskStatus.notStarted,
                  TaskStatus.inProgress,
                  TaskStatus.blocked,
                  TaskStatus.completed,
                ].map(
                  (st) => ChoiceChip(
                    label: Text(st.displayName, style: const TextStyle(fontSize: 11)),
                    selected: _status == st,
                    onSelected: (_) => setState(() => _status = st),
                  ),
                ).toList(),
              ),
              const SizedBox(height: 12),

              const Text('Time Block & Optional Pomodoro Timer', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in const [null, 15, 25, 45, 60])
                    ChoiceChip(
                      label: Text(
                        m == null ? 'Auto (${_estimatedMinutes}m)' : '${m}m Pomodoro',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _pomodoroMinutes == m,
                      onSelected: (_) => setState(() => _pomodoroMinutes = m),
                    ),
                ],
              ),
              if (widget.task.actualDurationMinutes != null &&
                  widget.task.actualDurationMinutes! > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Actual Focus Time Logged: ${widget.task.actualDurationMinutes}m',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: primaryColor),
                ),
              ],
              const SizedBox(height: 12),
              AndroidItemReminderSection(
                itemId: widget.task.id,
                itemKind: 'task',
                resolveTitle: () => _titleCtrl.text.trim().isEmpty
                    ? widget.task.title
                    : _titleCtrl.text.trim(),
                category: widget.task.category,
                focusMinutes: _pomodoroMinutes ?? _estimatedMinutes,
              ),
              const SizedBox(height: 12),

              const Text('Subtasks Checklist', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _subtaskCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Add checklist step...',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _addSubtask(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _addSubtask,
                    style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                    child: const Text('Add'),
                  ),
                ],
              ),
              ..._subtasks.asMap().entries.map(
                (entry) => CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: entry.value.isCompleted,
                  title: Text(entry.value.title, style: const TextStyle(fontSize: 12.5)),
                  secondary: IconButton(
                    icon: const Icon(Icons.close, size: 15),
                    onPressed: () => setState(() => _subtasks.removeAt(entry.key)),
                  ),
                  onChanged: (v) {
                    setState(() {
                      _subtasks[entry.key] = entry.value.copyWith(isCompleted: v ?? false);
                    });
                  },
                ),
              ),
              if (_goals.isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: _goals.any((g) => g.id == _connectedGoalId) ? _connectedGoalId : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Linked Strategic Goal',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('None')),
                    ..._goals.map(
                      (g) => DropdownMenuItem<String?>(
                        value: g.id,
                        child: Text(g.title, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _connectedGoalId = v),
                ),
              ],
              const SizedBox(height: 12),

              AttachmentResearchEditor(
                attachments: _attachments,
                connectedNoteIds: _connectedNoteIds,
                onAttachmentsChanged: (next) => setState(() => _attachments = next),
                onConnectedNotesChanged: (next) => setState(() => _connectedNoteIds = next),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  child: const Text('Save Task Updates', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
      ),
    );
  }
}
