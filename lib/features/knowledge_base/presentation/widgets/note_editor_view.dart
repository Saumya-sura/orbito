import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/color_palette.dart';
import '../../domain/models/note.dart';
import '../../../planner/data/repositories/planner_repository.dart';
import '../../../goals/data/repositories/goal_repository.dart';
import '../../../planner/domain/models/task_item.dart';
import '../../../goals/domain/models/goal.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/home_widget_service.dart';

class NoteEditorView extends StatefulWidget {
  final Note note;
  final Function(Note updated) onSave;

  const NoteEditorView({
    super.key,
    required this.note,
    required this.onSave,
  });

  @override
  State<NoteEditorView> createState() => _NoteEditorViewState();
}

class _NoteEditorViewState extends State<NoteEditorView> {
  late TextEditingController _titleController;
  late TextEditingController _contentController;
  late Note _currentNote;
  bool _isPreviewMode = false;
  String _syncStatus = 'Saved';
  Timer? _debounceTimer;

  late PlannerRepository _plannerRepo;
  late GoalRepository _goalRepo;
  List<TaskItem> _allTasks = [];
  List<Goal> _allGoals = [];

  @override
  void initState() {
    super.initState();
    _currentNote = widget.note;
    _titleController = TextEditingController(text: _currentNote.title);
    _contentController = TextEditingController(text: _currentNote.content);

    _plannerRepo = sl<PlannerRepository>();
    _goalRepo = sl<GoalRepository>();
    _allTasks = _plannerRepo.getAllTasks();
    _allGoals = _goalRepo.getAllGoals();

    _titleController.addListener(_onTextChanged);
    _contentController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    if (_debounceTimer?.isActive ?? false) {
      _debounceTimer?.cancel();
      _saveChanges(updateState: false);
    }
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    setState(() => _syncStatus = 'Saving...');
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 600), () {
      _saveChanges();
    });
  }

  void _saveChanges({bool updateState = true}) {
    final updated = _currentNote.copyWith(
      title: _titleController.text.trim().isEmpty ? 'Untitled Note' : _titleController.text.trim(),
      content: _contentController.text,
      updatedAt: DateTime.now(),
    );
    _currentNote = updated;
    widget.onSave(updated);
    if (updateState && mounted) {
      setState(() => _syncStatus = 'Saved');
    }
  }

  void _handleBackPressed() {
    if (_debounceTimer?.isActive ?? false) {
      _debounceTimer?.cancel();
      _saveChanges(updateState: false);
    }
    Navigator.of(context).pop();
  }

  void _insertFormatting(String prefix, String suffix) {
    final text = _contentController.text;
    final selection = _contentController.selection;
    if (selection.start < 0) return;

    final newText = text.replaceRange(
      selection.start,
      selection.end,
      '$prefix${text.substring(selection.start, selection.end)}$suffix',
    );
    _contentController.text = newText;
    _contentController.selection = TextSelection.collapsed(
      offset: selection.start + prefix.length,
    );
  }

  void _createTaskFromNote() async {
    final title = _titleController.text.trim();
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final taskId = const Uuid().v4();

    final newTask = TaskItem(
      id: taskId,
      title: 'Review: $title',
      description: 'Auto-created from note "${_currentNote.title}"',
      plannedDate: todayStr,
      connectedNoteIds: [_currentNote.id],
      createdAt: DateTime.now(),
    );

    await _plannerRepo.saveTask(newTask);

    // Link back to note
    final updated = _currentNote.copyWith(
      connectedTaskIds: [..._currentNote.connectedTaskIds, taskId],
    );
    _currentNote = updated;
    widget.onSave(updated);

    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Created task "Review: $title" connected to this note!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openConnectionsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: const EdgeInsets.all(20),
              height: 480,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Connected Second Brain Entities', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  const Text('Link this knowledge note to daily tasks or high-level goals.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  const Divider(height: 24),

                  const Text('LINKED GOALS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 8),
                  if (_allGoals.isEmpty)
                    const Text('No goals available. Create a goal in Planner first.', style: TextStyle(fontSize: 12, color: Colors.grey))
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _allGoals.map((g) {
                        final isLinked = _currentNote.connectedGoalIds.contains(g.id);
                        return FilterChip(
                          avatar: Icon(Icons.flag, size: 14, color: isLinked ? Colors.white : Colors.grey),
                          label: Text(g.title),
                          selected: isLinked,
                          onSelected: (val) {
                            setSheetState(() {
                              final list = List<String>.from(_currentNote.connectedGoalIds);
                              if (val) {
                                list.add(g.id);
                              } else {
                                list.remove(g.id);
                              }
                              _currentNote = _currentNote.copyWith(connectedGoalIds: list);
                              widget.onSave(_currentNote);
                            });
                            setState(() {});
                          },
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 16),

                  const Text('LINKED TASKS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 8),
                  if (_allTasks.isEmpty)
                    const Text('No tasks available to link.', style: TextStyle(fontSize: 12, color: Colors.grey))
                  else
                    Expanded(
                      child: ListView.builder(
                        itemCount: _allTasks.length,
                        itemBuilder: (context, idx) {
                          final task = _allTasks[idx];
                          final isLinked = _currentNote.connectedTaskIds.contains(task.id);

                          return CheckboxListTile(
                            dense: true,
                            title: Text(task.title, style: const TextStyle(fontSize: 13)),
                            subtitle: Text('Planned: ${task.plannedDate}'),
                            value: isLinked,
                            onChanged: (val) {
                              setSheetState(() {
                                final list = List<String>.from(_currentNote.connectedTaskIds);
                                if (val == true) {
                                  list.add(task.id);
                                } else {
                                  list.remove(task.id);
                                }
                                _currentNote = _currentNote.copyWith(connectedTaskIds: list);
                                widget.onSave(_currentNote);
                              });
                              setState(() {});
                            },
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
    );
  }

  Future<void> _pinToHomeWidget() async {
    final noteToPin = _currentNote.copyWith(
      title: _titleController.text.trim().isEmpty ? 'Untitled Note' : _titleController.text.trim(),
      content: _contentController.text,
      tags: _currentNote.tags,
      updatedAt: DateTime.now(),
    );

    await HomeWidgetService.pinNoteToWidget(noteToPin);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pinned "${noteToPin.title}" to Android Home Widget!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _handleBackPressed),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _syncStatus == 'Saved' ? Colors.green.withOpacity(0.12) : Colors.amber.withOpacity(0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  Icon(
                    _syncStatus == 'Saved' ? Icons.cloud_done_outlined : Icons.sync,
                    size: 12,
                    color: _syncStatus == 'Saved' ? Colors.green : Colors.amber,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _syncStatus,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: _syncStatus == 'Saved' ? Colors.green : Colors.amber,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(_isPreviewMode ? Icons.edit_note : Icons.visibility_outlined),
            tooltip: _isPreviewMode ? 'Edit Markdown' : 'Preview Note',
            onPressed: () => setState(() => _isPreviewMode = !_isPreviewMode),
          ),
          IconButton(
            icon: const Icon(Icons.hub_outlined),
            tooltip: 'Connections & Second Brain',
            onPressed: _openConnectionsSheet,
          ),
          IconButton(
            icon: const Icon(Icons.widgets_outlined),
            tooltip: 'Pin to Android Home Widget',
            onPressed: _pinToHomeWidget,
          ),
          IconButton(
            icon: const Icon(Icons.add_task),
            tooltip: 'Create Task from Note',
            onPressed: _createTaskFromNote,
          ),
        ],
      ),
      body: Column(
        children: [
          // Formatting Toolbar (when not preview)
          if (!_isPreviewMode)
            Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                border: Border(bottom: BorderSide(color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder)),
              ),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  IconButton(icon: const Icon(Icons.title, size: 18), onPressed: () => _insertFormatting('# ', '')),
                  IconButton(icon: const Icon(Icons.format_bold, size: 18), onPressed: () => _insertFormatting('**', '**')),
                  IconButton(icon: const Icon(Icons.format_italic, size: 18), onPressed: () => _insertFormatting('*', '*')),
                  IconButton(icon: const Icon(Icons.format_list_bulleted, size: 18), onPressed: () => _insertFormatting('- ', '')),
                  IconButton(icon: const Icon(Icons.check_box_outlined, size: 18), onPressed: () => _insertFormatting('- [ ] ', '')),
                  IconButton(icon: const Icon(Icons.code, size: 18), onPressed: () => _insertFormatting('```\n', '\n```')),
                  IconButton(icon: const Icon(Icons.format_quote, size: 18), onPressed: () => _insertFormatting('> ', '')),
                  IconButton(icon: const Icon(Icons.link, size: 18), onPressed: () => _insertFormatting('[', '](url)')),
                ],
              ),
            ),

          // Main Canvas
          Expanded(
            child: _isPreviewMode
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: Markdown(
                      data: '# ${_titleController.text}\n\n${_contentController.text}',
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Column(
                      children: [
                        TextField(
                          controller: _titleController,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                          decoration: const InputDecoration(
                            hintText: 'Note Title...',
                            border: InputBorder.none,
                          ),
                        ),
                        const Divider(height: 12),
                        Expanded(
                          child: TextField(
                            controller: _contentController,
                            maxLines: null,
                            expands: true,
                            keyboardType: TextInputType.multiline,
                            style: const TextStyle(fontSize: 15, height: 1.6),
                            decoration: const InputDecoration(
                              hintText: 'Start writing markdown, thoughts, research notes, code blocks...',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
