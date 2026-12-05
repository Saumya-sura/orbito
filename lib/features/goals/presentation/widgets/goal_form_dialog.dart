import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../domain/models/goal.dart';
import '../../domain/models/goal_milestone.dart';

class GoalFormDialog extends StatefulWidget {
  final Goal? goal;
  final GoalTimeframe defaultTimeframe;

  const GoalFormDialog({
    super.key,
    this.goal,
    this.defaultTimeframe = GoalTimeframe.weekly,
  });

  @override
  State<GoalFormDialog> createState() => _GoalFormDialogState();
}

class _GoalFormDialogState extends State<GoalFormDialog> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _milestoneController = TextEditingController();
  final _customDaysController = TextEditingController();
  late GoalTimeframe _timeframe;
  late DateTime _targetDate;
  String _category = 'Career';
  Priority _priority = Priority.medium;
  final List<String> _milestones = [];

  static const List<int> _presetCustomDays = [3, 5, 10, 15, 21, 30, 45, 60, 90];

  final List<String> _categories = [
    'Career',
    'Learning',
    'Fitness',
    'Health',
    'Finance',
    'Personal Growth',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.goal != null) {
      final g = widget.goal!;
      _titleController.text = g.title;
      _descController.text = g.description ?? '';
      _timeframe = g.timeframe;
      _targetDate = g.targetDate;
      _category = g.category;
      _priority = g.priority;
      _milestones.addAll(g.milestones.map((m) => m.title));
      final base = DateTime(g.createdAt.year, g.createdAt.month, g.createdAt.day);
      final target = DateTime(g.targetDate.year, g.targetDate.month, g.targetDate.day);
      final days = target.difference(base).inDays.clamp(1, 3650);
      _customDaysController.text = '$days';
    } else {
      _timeframe = widget.defaultTimeframe;
      final defaultDays = switch (_timeframe) {
        GoalTimeframe.weekly => 7,
        GoalTimeframe.monthly => 30,
        GoalTimeframe.custom => 15,
      };
      _targetDate = DateTime.now().add(Duration(days: defaultDays));
      _customDaysController.text = '$defaultDays';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _milestoneController.dispose();
    _customDaysController.dispose();
    super.dispose();
  }

  void _applyDurationDays(int days) {
    final safeDays = days.clamp(1, 3650);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _targetDate = today.add(Duration(days: safeDays));
      _customDaysController.text = '$safeDays';
    });
  }

  void _addMilestone() {
    final text = _milestoneController.text.trim();
    if (text.isNotEmpty) {
      setState(() {
        _milestones.add(text);
        _milestoneController.clear();
      });
    }
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    final goalId = widget.goal?.id ?? const Uuid().v4();
    final milestoneObjects = _milestones.asMap().entries.map((entry) {
      return GoalMilestone(
        id: const Uuid().v4(),
        goalId: goalId,
        title: entry.value,
        sortOrder: entry.key,
      );
    }).toList();

    final goal = Goal(
      id: goalId,
      title: title,
      description: _descController.text.trim().isEmpty ? null : _descController.text.trim(),
      timeframe: _timeframe,
      targetDate: _targetDate,
      category: _category,
      priority: _priority,
      status: widget.goal?.status ?? GoalStatus.active,
      milestones: milestoneObjects,
      createdAt: widget.goal?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    Navigator.pop(context, goal);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text(widget.goal == null ? 'New Goal' : 'Edit Goal'),
      content: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Goal Title',
                  hintText: 'e.g. Master Edge Functions',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descController,
                decoration: const InputDecoration(
                  labelText: 'Outcome / Why it matters',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _category,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _category = val);
                },
              ),
              const SizedBox(height: 14),

              // Timeframe Toggle: Weekly / Monthly / Custom Days
              const Text('Goal Timeframe', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Weekly (7d)'),
                    selected: _timeframe == GoalTimeframe.weekly,
                    onSelected: (sel) {
                      if (sel) {
                        setState(() => _timeframe = GoalTimeframe.weekly);
                        if (widget.goal == null) _applyDurationDays(7);
                      }
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Monthly (30d)'),
                    selected: _timeframe == GoalTimeframe.monthly,
                    onSelected: (sel) {
                      if (sel) {
                        setState(() => _timeframe = GoalTimeframe.monthly);
                        if (widget.goal == null) _applyDurationDays(30);
                      }
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Custom Days'),
                    selected: _timeframe == GoalTimeframe.custom,
                    onSelected: (sel) {
                      if (sel) {
                        setState(() => _timeframe = GoalTimeframe.custom);
                        final parsed = int.tryParse(_customDaysController.text.trim()) ?? 15;
                        _applyDurationDays(parsed <= 0 ? 15 : parsed);
                      }
                    },
                  ),
                ],
              ),
              if (_timeframe == GoalTimeframe.custom) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _customDaysController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Duration (days)',
                    hintText: 'e.g. 10, 15, 21, 45',
                    border: OutlineInputBorder(),
                    isDense: true,
                    suffixText: 'days',
                  ),
                  onChanged: (val) {
                    final parsed = int.tryParse(val.trim());
                    if (parsed != null && parsed >= 1 && parsed <= 3650) {
                      final now = DateTime.now();
                      final today = DateTime(now.year, now.month, now.day);
                      setState(() {
                        _targetDate = today.add(Duration(days: parsed));
                      });
                    }
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _presetCustomDays.map((d) {
                    final selected = _customDaysController.text.trim() == '$d';
                    return ChoiceChip(
                      label: Text('${d}d', style: const TextStyle(fontSize: 11)),
                      selected: selected,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => _applyDurationDays(d),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 14),

              // Target Date
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Target Date:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ActionChip(
                    avatar: const Icon(Icons.event, size: 14),
                    label: Text(DateFormat('MMM d, yyyy').format(_targetDate)),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _targetDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 3650)),
                      );
                      if (picked != null) {
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        final diffDays = picked.difference(today).inDays.clamp(1, 3650);
                        setState(() {
                          _targetDate = picked;
                          _customDaysController.text = '$diffDays';
                        });
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Milestones Input
              const Text('Milestones / Key Results', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _milestoneController,
                      decoration: const InputDecoration(
                        hintText: 'Add a measurable milestone...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _addMilestone(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _addMilestone,
                    icon: const Icon(Icons.add, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_milestones.isNotEmpty)
                ..._milestones.asMap().entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.circle, size: 6, color: Colors.grey),
                        const SizedBox(width: 6),
                        Expanded(child: Text(entry.value, style: const TextStyle(fontSize: 12))),
                        IconButton(
                          icon: const Icon(Icons.close, size: 14),
                          onPressed: () => setState(() => _milestones.removeAt(entry.key)),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
          onPressed: _save,
          child: const Text('Save Goal'),
        ),
      ],
    );
  }
}
