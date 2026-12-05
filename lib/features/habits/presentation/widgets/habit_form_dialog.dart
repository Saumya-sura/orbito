import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../domain/models/habit.dart';

class HabitFormDialog extends StatefulWidget {
  final Habit? habit;
  final DayPart? initialDayPart;

  const HabitFormDialog({super.key, this.habit, this.initialDayPart});

  @override
  State<HabitFormDialog> createState() => _HabitFormDialogState();
}

class _HabitFormDialogState extends State<HabitFormDialog> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  String _category = 'Health';
  DayPart _dayPart = DayPart.anytime;
  FrequencyType _frequencyType = FrequencyType.daily;
  final List<int> _selectedDays = [1, 2, 3, 4, 5, 6, 7];
  int _targetValue = 1;
  String _targetUnit = 'times';

  final List<String> _categories = [
    'Health',
    'Learning',
    'Career',
    'Mindful',
    'Fitness',
    'Personal',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.habit != null) {
      final h = widget.habit!;
      _titleController.text = h.title;
      _descController.text = h.description ?? '';
      _category = h.category;
      _dayPart = h.dayPart;
      _frequencyType = h.frequencyType;
      _selectedDays.clear();
      _selectedDays.addAll(h.scheduledDays);
      _targetValue = h.targetValue;
      _targetUnit = h.targetUnit;
    } else if (widget.initialDayPart != null) {
      _dayPart = widget.initialDayPart!;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    final habit = Habit(
      id: widget.habit?.id ?? const Uuid().v4(),
      title: title,
      description: _descController.text.trim().isEmpty ? null : _descController.text.trim(),
      iconName: _dayPart.habitIconKey,
      colorHex: widget.habit?.colorHex ?? '#3D5A45',
      category: _category,
      frequencyType: _frequencyType,
      scheduledDays: _selectedDays,
      targetValue: _targetValue,
      targetUnit: _targetUnit,
      startDate: widget.habit?.startDate ?? DateTime.now(),
      isActive: widget.habit?.isActive ?? true,
      createdAt: widget.habit?.createdAt ?? DateTime.now(),
    );

    Navigator.pop(context, habit);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return AlertDialog(
      title: Text(widget.habit == null ? 'Create Habit' : 'Edit Habit'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Habit Title',
                  hintText: 'e.g. Read 20 pages, LeetCode, Exercise',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descController,
                decoration: const InputDecoration(
                  labelText: 'Description / Purpose (Optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),

              // Time of Day Stack
              const Text('Time of Day Stack', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: DayPart.ordered.map((part) {
                  final isSelected = _dayPart == part;
                  final accent = part.accentColor(isDark);
                  return ChoiceChip(
                    avatar: Icon(
                      part.icon,
                      size: 14,
                      color: isSelected ? Colors.white : accent,
                    ),
                    label: Text(
                      part.displayName,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Colors.white : null,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: accent,
                    onSelected: (sel) {
                      if (sel) setState(() => _dayPart = part);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Category
              const Text('Category', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: _categories.map((c) {
                  final isSelected = _category == c;
                  return ChoiceChip(
                    label: Text(c),
                    selected: isSelected,
                    onSelected: (sel) {
                      if (sel) setState(() => _category = c);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Frequency
              const Text('Frequency', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              DropdownButtonFormField<FrequencyType>(
                value: _frequencyType,
                decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                items: FrequencyType.values.map((f) {
                  return DropdownMenuItem(value: f, child: Text(f.displayName));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _frequencyType = val);
                },
              ),
              const SizedBox(height: 12),

              // Specific Days Selector
              if (_frequencyType == FrequencyType.specificDays) ...[
                const Text('Select Scheduled Days', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    {'id': 1, 'name': 'Mon'},
                    {'id': 2, 'name': 'Tue'},
                    {'id': 3, 'name': 'Wed'},
                    {'id': 4, 'name': 'Thu'},
                    {'id': 5, 'name': 'Fri'},
                    {'id': 6, 'name': 'Sat'},
                    {'id': 7, 'name': 'Sun'},
                  ].map((day) {
                    final dayId = day['id'] as int;
                    final isChecked = _selectedDays.contains(dayId);
                    return FilterChip(
                      label: Text(day['name'] as String),
                      selected: isChecked,
                      onSelected: (val) {
                        setState(() {
                          if (val) {
                            _selectedDays.add(dayId);
                          } else {
                            _selectedDays.remove(dayId);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
          ),
          child: const Text('Save Habit'),
        ),
      ],
    );
  }
}
