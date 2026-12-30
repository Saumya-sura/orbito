import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/di/service_locator.dart';
import '../../core/storage/local_storage_service.dart';
import '../../core/theme/color_palette.dart';
import '../../features/assistant/data/repositories/assistant_repository.dart';
import '../../features/goals/data/repositories/goal_repository.dart';
import '../../features/goals/domain/models/goal.dart';
import '../../features/knowledge_base/data/repositories/note_repository.dart';
import '../../features/knowledge_base/domain/models/note.dart';
import '../../features/planner/data/repositories/planner_repository.dart';
import '../../features/planner/domain/models/task_item.dart';
import '../models/common_enums.dart';
import 'attachment_research_section.dart';
import 'day_part_badge.dart';

class QuickCaptureDialog extends StatefulWidget {
  final DayPart? initialDayPart;
  final DateTime? initialDate;
  final String? initialUrl;
  final String? initialTitle;
  final int initialTabIndex;

  const QuickCaptureDialog({
    super.key,
    this.initialDayPart,
    this.initialDate,
    this.initialUrl,
    this.initialTitle,
    this.initialTabIndex = 0,
  });

  @override
  State<QuickCaptureDialog> createState() => _QuickCaptureDialogState();
}

class _QuickCaptureDialogState extends State<QuickCaptureDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _taskTitleController = TextEditingController();
  final TextEditingController _taskDurationController = TextEditingController(
    text: '30',
  );
  Priority _selectedPriority = Priority.medium;
  TaskStatus _selectedStatus = TaskStatus.notStarted;
  DayPart _selectedDayPart = DayPart.anytime;
  bool _isTopPriority = false;
  DateTime _selectedDate = DateTime.now();
  String _recurrenceRule = 'none';
  String? _selectedGoalId;
  int? _pomodoroMinutes;
  List<EmbeddedAttachment> _attachments = [];
  List<String> _connectedNoteIds = [];
  List<Goal> _activeGoals = const [];

  // Note controllers
  final TextEditingController _noteTitleController = TextEditingController();
  final TextEditingController _noteContentController = TextEditingController();

  // Smart Link Reminder controllers
  final TextEditingController _linkUrlController = TextEditingController();
  final TextEditingController _linkTitleController = TextEditingController();
  DateTime _reminderTargetDate = DateTime.now().add(const Duration(days: 7));
  bool _remind5DaysBefore = true;

  @override
  void initState() {
    super.initState();
    final baseDate = widget.initialDate ?? DateTime.now();
    _selectedDate = DateTime(baseDate.year, baseDate.month, baseDate.day);
    final startIdx =
        (widget.initialUrl != null && widget.initialUrl!.trim().isNotEmpty)
        ? 2
        : widget.initialTabIndex.clamp(0, 2);
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: startIdx,
    );
    if (widget.initialDayPart != null) {
      _selectedDayPart = widget.initialDayPart!;
    }
    if (widget.initialUrl != null && widget.initialUrl!.trim().isNotEmpty) {
      final cleanUrl = widget.initialUrl!.trim();
      _linkUrlController.text = cleanUrl;
      _noteContentController.text = cleanUrl;
      _attachments = [
        EmbeddedAttachment(
          label: (widget.initialTitle?.trim().isNotEmpty ?? false)
              ? widget.initialTitle!.trim()
              : 'Shared Link',
          url: cleanUrl,
          type: 'link',
        ),
      ];
    }
    if (widget.initialTitle != null && widget.initialTitle!.trim().isNotEmpty) {
      final cleanTitle = widget.initialTitle!.trim();
      _linkTitleController.text = cleanTitle;
      _taskTitleController.text = cleanTitle;
      _noteTitleController.text = cleanTitle;
    }
    if (sl.isRegistered<GoalRepository>()) {
      _activeGoals = sl<GoalRepository>()
          .getAllGoals()
          .where((g) => g.status == GoalStatus.active)
          .toList();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _taskTitleController.dispose();
    _taskDurationController.dispose();
    _noteTitleController.dispose();
    _noteContentController.dispose();
    _linkUrlController.dispose();
    _linkTitleController.dispose();
    super.dispose();
  }

  Future<void> _saveTask() async {
    final title = _taskTitleController.text.trim();
    if (title.isEmpty) return;

    final id = const Uuid().v4();
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final duration = int.tryParse(_taskDurationController.text) ?? 30;

    if (sl.isRegistered<PlannerRepository>()) {
      final repo = sl<PlannerRepository>();
      await repo.saveTask(
        TaskItem(
          id: id,
          title: title,
          priority: _selectedPriority,
          status: _selectedStatus,
          plannedDate: dateStr,
          dueTime: _selectedDayPart.taskDueTimeValue,
          estimatedDurationMinutes: duration,
          isTopPriority: _isTopPriority,
          connectedGoalId: _selectedGoalId,
          connectedNoteIds: _connectedNoteIds,
          attachments: _attachments,
          pomodoroMinutes: _pomodoroMinutes,
          createdAt: DateTime.now(),
        ),
      );
      if (_recurrenceRule != 'none') {
        await repo.setTaskRecurrence(id, _recurrenceRule);
      }
    } else {
      await sl<LocalStorageService>().saveTask(id, {
        'id': id,
        'title': title,
        'priority': _selectedPriority.name,
        'status': _selectedStatus.name,
        'planned_date': dateStr,
        'due_time': _selectedDayPart.taskDueTimeValue,
        'estimated_duration_minutes': duration,
        'is_top_priority': _isTopPriority,
        'connected_goal_id': _selectedGoalId,
        'connected_note_ids': _connectedNoteIds,
        'attachments': _attachments.map((a) => a.toMap()).toList(),
        'pomodoro_minutes': _pomodoroMinutes,
        'created_at': DateTime.now().toIso8601String(),
      });
      if (_recurrenceRule != 'none' && sl.isRegistered<LocalStorageService>()) {
        await sl<LocalStorageService>().setTaskRecurrence(id, _recurrenceRule);
      }
    }

    if (mounted) {
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Task "$title" added for ${DateFormat('MMM d').format(_selectedDate)}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _saveNote() async {
    final title = _noteTitleController.text.trim();
    final content = _noteContentController.text.trim();
    if (title.isEmpty && content.isEmpty) return;

    final id = const Uuid().v4();
    final now = DateTime.now();
    final resolvedTitle = title.isEmpty ? 'Quick Note' : title;

    if (sl.isRegistered<NoteRepository>()) {
      await sl<NoteRepository>().saveNote(
        Note(
          id: id,
          title: resolvedTitle,
          content: content,
          noteType: NoteType.quickCapture,
          createdAt: now,
          updatedAt: now,
        ),
      );
    } else {
      await sl<LocalStorageService>().saveNote(id, {
        'id': id,
        'title': resolvedTitle,
        'content': content,
        'note_type': NoteType.quickCapture.name,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    }

    if (mounted) {
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Saved to Knowledge Base'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _saveSmartLinkReminder() async {
    final url = _linkUrlController.text.trim();
    final title = _linkTitleController.text.trim();
    if (title.isEmpty) return;

    final assistantRepo = sl<AssistantRepository>();
    final targetDateStr = DateFormat('yyyy-MM-dd').format(_reminderTargetDate);

    await assistantRepo.createSmartLinkReminder(
      title: title,
      urlLink: url.isNotEmpty ? url : null,
      targetDate: targetDateStr,
      targetTime: '09:00',
      leadDaysIntervals: _remind5DaysBefore ? const [5, 1, 0] : const [1, 0],
    );

    if (mounted) {
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Smart Reminder created! Alert scheduled for ${DateFormat('MMM d').format(_reminderTargetDate)}${_remind5DaysBefore ? ' & 5 days prior' : ''}.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark
        ? CalmColors.darkSurface
        : CalmColors.lightSurface;
    final primaryColor = isDark
        ? CalmColors.darkPrimary
        : CalmColors.lightPrimary;
    final mq = MediaQuery.of(context);
    final isNarrow = mq.size.width < 400;
    final keyboardHeight = mq.viewInsets.bottom;
    final isKeyboardOpen = keyboardHeight > 80;
    final outerMaxHeight = (mq.size.height - keyboardHeight - 16).clamp(
      220.0,
      mq.size.height * 0.92,
    );
    final chromeAllowance = isKeyboardOpen ? 124.0 : 152.0;
    final bodyMaxHeight = math.max(
      110.0,
      math.min(460.0, outerMaxHeight - chromeAllowance),
    );

    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: keyboardHeight),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: outerMaxHeight),
        child: Material(
          color: surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              isNarrow ? 16 : 20,
              isKeyboardOpen ? 10 : 14,
              isNarrow ? 16 : 20,
              isKeyboardOpen ? 10 : 16,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark
                            ? CalmColors.darkBorder
                            : CalmColors.lightBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  SizedBox(height: isKeyboardOpen ? 8 : 12),

                  // Header
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Quick Capture',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, size: 20),
                      ),
                    ],
                  ),

                  // Tabs (compact single-line labels so 320px/360px never wraps)
                  TabBar(
                    controller: _tabController,
                    labelColor: primaryColor,
                    indicatorColor: primaryColor,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                    labelStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    tabs: [
                      Tab(
                        height: isKeyboardOpen ? 36 : 44,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_outline, size: 15),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Task',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Tab(
                        height: isKeyboardOpen ? 36 : 44,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.link, size: 15),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Reminder',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Tab(
                        height: isKeyboardOpen ? 36 : 44,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.note_alt_outlined, size: 15),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Note',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: isKeyboardOpen ? 8 : 12),

                  Flexible(
                    child: SizedBox(
                      height: bodyMaxHeight,
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          // Tab 1: Task
                          _buildTaskTab(primaryColor),
                          // Tab 2: Smart Link Reminder
                          _buildSmartReminderTab(primaryColor),
                          // Tab 3: Note
                          _buildNoteTab(primaryColor),
                        ],
                      ),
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

  Widget _buildTaskTab(Color primaryColor) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _taskTitleController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'What needs to be done?',
                    border: InputBorder.none,
                    hintStyle: TextStyle(fontSize: 16),
                  ),
                ),
                const SizedBox(height: 12),
                Builder(
                  builder: (context) {
                    final now = DateTime.now();
                    final today = DateTime(now.year, now.month, now.day);
                    final tomorrow = today.add(const Duration(days: 1));
                    final selectedNorm = DateTime(
                      _selectedDate.year,
                      _selectedDate.month,
                      _selectedDate.day,
                    );
                    final isToday = selectedNorm == today;
                    final isTomorrow = selectedNorm == tomorrow;
                    final minPickerDate = today.subtract(
                      const Duration(days: 30),
                    );
                    final firstDate = selectedNorm.isBefore(minPickerDate)
                        ? selectedNorm
                        : minPickerDate;
                    final maxPickerDate = today.add(const Duration(days: 365));
                    final lastDate = selectedNorm.isAfter(maxPickerDate)
                        ? selectedNorm
                        : maxPickerDate;
                    return Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ChoiceChip(
                          label: const Text(
                            'Today',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          visualDensity: VisualDensity.compact,
                          selected: isToday,
                          onSelected: (_) =>
                              setState(() => _selectedDate = today),
                        ),
                        ChoiceChip(
                          label: const Text(
                            'Tomorrow',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          visualDensity: VisualDensity.compact,
                          selected: isTomorrow,
                          onSelected: (_) =>
                              setState(() => _selectedDate = tomorrow),
                        ),
                        // Custom date picker chip
                        ActionChip(
                          avatar: const Icon(Icons.calendar_today, size: 14),
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            DateFormat('EEE, MMM d').format(_selectedDate),
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: selectedNorm,
                              firstDate: firstDate,
                              lastDate: lastDate,
                            );
                            if (picked != null) {
                              setState(() => _selectedDate = picked);
                            }
                          },
                        ),
                        // Priority dropdown
                        DropdownButton<Priority>(
                          value: _selectedPriority,
                          isDense: true,
                          underline: const SizedBox(),
                          items: Priority.values.map((p) {
                            return DropdownMenuItem(
                              value: p,
                              child: Text(
                                p.displayName,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            );
                          }).toList(),
                          onChanged: (v) => setState(
                            () => _selectedPriority = v ?? Priority.medium,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: DayPart.ordered.map((part) {
                      final isDark =
                          Theme.of(context).brightness == Brightness.dark;
                      final accent = part.accentColor(isDark);
                      final selected = _selectedDayPart == part;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          avatar: Icon(
                            part.icon,
                            size: 14,
                            color: selected ? Colors.white : accent,
                          ),
                          label: Text(
                            part.displayName,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: selected ? Colors.white : null,
                            ),
                          ),
                          selected: selected,
                          selectedColor: accent,
                          onSelected: (_) =>
                              setState(() => _selectedDayPart = part),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final opt in const [
                      ('none', 'Once'),
                      ('daily', 'Daily'),
                      ('weekdays', 'Weekdays'),
                      ('weekly', 'Weekly'),
                      ('monthly', 'Monthly'),
                    ])
                      ChoiceChip(
                        label: Text(
                          opt.$2,
                          style: const TextStyle(fontSize: 10.5),
                        ),
                        visualDensity: VisualDensity.compact,
                        selected: _recurrenceRule == opt.$1,
                        onSelected: (_) =>
                            setState(() => _recurrenceRule = opt.$1),
                      ),
                  ],
                ),
                if (_activeGoals.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: _selectedGoalId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Link to Goal (auto-advances progress)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('None'),
                      ),
                      ..._activeGoals.map(
                        (g) => DropdownMenuItem<String?>(
                          value: g.id,
                          child: Text(
                            g.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedGoalId = v),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final st in const [
                      TaskStatus.notStarted,
                      TaskStatus.inProgress,
                      TaskStatus.blocked,
                    ])
                      ChoiceChip(
                        label: Text(
                          st.displayName,
                          style: const TextStyle(fontSize: 10.5),
                        ),
                        visualDensity: VisualDensity.compact,
                        selected: _selectedStatus == st,
                        onSelected: (_) => setState(() => _selectedStatus = st),
                      ),
                    for (final mins in const [null, 15, 25, 45])
                      ChoiceChip(
                        label: Text(
                          mins == null ? 'Pomodoro: Auto' : '🍅 ${mins}m',
                          style: const TextStyle(fontSize: 10.5),
                        ),
                        visualDensity: VisualDensity.compact,
                        selected: _pomodoroMinutes == mins,
                        onSelected: (_) =>
                            setState(() => _pomodoroMinutes = mins),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                AttachmentResearchEditor(
                  attachments: _attachments,
                  connectedNoteIds: _connectedNoteIds,
                  onAttachmentsChanged: (next) =>
                      setState(() => _attachments = next),
                  onConnectedNotesChanged: (next) =>
                      setState(() => _connectedNoteIds = next),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChip(
                selected: _isTopPriority,
                label: const Text('Top 3 Focus'),
                onSelected: (val) => setState(() => _isTopPriority = val),
              ),
              ElevatedButton(
                onPressed: _saveTask,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Save Task'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSmartReminderTab(Color primaryColor) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _linkTitleController,
            decoration: const InputDecoration(
              hintText: 'Reminder Title (e.g. Exam Registration, Bill, Flight)',
              border: InputBorder.none,
            ),
          ),
          TextField(
            controller: _linkUrlController,
            decoration: const InputDecoration(
              hintText: 'https://example.com/link...',
              prefixIcon: Icon(Icons.link, size: 18),
              border: InputBorder.none,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Target Date:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              ActionChip(
                avatar: const Icon(Icons.event, size: 14),
                visualDensity: VisualDensity.compact,
                label: Text(
                  DateFormat('MMM d, yyyy').format(_reminderTargetDate),
                ),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _reminderTargetDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (picked != null) {
                    setState(() => _reminderTargetDate = picked);
                  }
                },
              ),
            ],
          ),
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Notify me 5 days before (Lead alert)',
              style: TextStyle(fontSize: 12),
            ),
            value: _remind5DaysBefore,
            activeColor: primaryColor,
            onChanged: (v) => setState(() => _remind5DaysBefore = v ?? true),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _saveSmartLinkReminder,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.notifications_active, size: 16),
              label: const Text('Schedule Reminder'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoteTab(Color primaryColor) {
    return SingleChildScrollView(
      child: Column(
        children: [
          TextField(
            controller: _noteTitleController,
            decoration: const InputDecoration(
              hintText: 'Note or Idea Title',
              border: InputBorder.none,
              hintStyle: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          TextField(
            controller: _noteContentController,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText:
                  'Capture your thoughts, bullet points, or reference notes...',
              border: InputBorder.none,
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: _saveNote,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Save Note'),
            ),
          ),
        ],
      ),
    );
  }
}
