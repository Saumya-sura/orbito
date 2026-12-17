import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/services/home_widget_service.dart';
import '../../../../core/services/voice_speech_service.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../assistant/domain/services/smart_url_metadata_service.dart';
import '../../../assistant/presentation/widgets/voice_modulation_bars.dart';
import '../../../goals/data/repositories/goal_repository.dart';
import '../../../goals/domain/models/goal.dart';
import '../../../habits/data/repositories/habit_repository.dart';
import '../../../habits/domain/models/habit.dart';
import '../../../planner/data/repositories/planner_repository.dart';
import '../../../planner/domain/models/task_item.dart';
import '../../data/repositories/note_repository.dart';
import '../../domain/models/folder.dart';
import '../../domain/models/note.dart';
import '../../domain/services/note_formatting_helper.dart';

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
  bool _isSplitView = false;
  bool _isDictating = false;
  String _dictationLiveText = '';
  String _syncStatus = 'Saved';
  Note? _referenceNote;
  Timer? _debounceTimer;

  List<TaskItem> _allTasks = [];
  List<Goal> _allGoals = [];
  List<Habit> _allHabits = [];
  List<Note> _allNotes = [];
  List<NoteFolder> _allFolders = [];

  // Active [[wiki-link query before cursor
  String? _activeWikiQuery;
  int _wikiTriggerStart = -1;

  // Active /slash command query before cursor
  String? _activeSlashQuery;
  int _slashTriggerStart = -1;

  // Tracks which collapsible >>> toggle blocks are expanded in preview
  final Set<int> _expandedToggles = {};

  @override
  void initState() {
    super.initState();
    _currentNote = widget.note;
    _titleController = TextEditingController(text: _currentNote.title);
    _contentController = TextEditingController(text: _currentNote.content);

    _allTasks = sl.isRegistered<PlannerRepository>()
        ? sl<PlannerRepository>().getAllTasks()
        : [];
    _allGoals = sl.isRegistered<GoalRepository>()
        ? sl<GoalRepository>().getAllGoals()
        : [];
    _allHabits = sl.isRegistered<HabitRepository>()
        ? sl<HabitRepository>().getHabits()
        : [];
    if (sl.isRegistered<NoteRepository>()) {
      final repo = sl<NoteRepository>();
      _allNotes = repo.getAllNotes();
      _allFolders = repo.getAllFolders();
    }

    _titleController.addListener(_onTextChanged);
    _contentController.addListener(_onContentChanged);
  }

  @override
  void dispose() {
    if (_isDictating) {
      VoiceSpeechService().stopListening();
    }
    if (_debounceTimer?.isActive ?? false) {
      _debounceTimer?.cancel();
      _saveChanges(updateState: false);
    }
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _onContentChanged() {
    _detectWikiTrigger();
    _detectSlashTrigger();
    _onTextChanged();
  }

  void _detectSlashTrigger() {
    final sel = _contentController.selection;
    if (!sel.isValid || !sel.isCollapsed) {
      if (_activeSlashQuery != null) {
        setState(() {
          _activeSlashQuery = null;
          _slashTriggerStart = -1;
        });
      }
      return;
    }
    final cursor = sel.baseOffset;
    final prefix = _contentController.text.substring(0, cursor);
    final match = RegExp(r'(?:^|\s)(/[a-zA-Z0-9_-]*)$').firstMatch(prefix);
    if (match != null && _activeWikiQuery == null) {
      final token = match.group(1)!;
      final slashIndex = prefix.length - token.length;
      setState(() {
        _activeSlashQuery = token.substring(1);
        _slashTriggerStart = slashIndex;
      });
      return;
    }
    if (_activeSlashQuery != null) {
      setState(() {
        _activeSlashQuery = null;
        _slashTriggerStart = -1;
      });
    }
  }

  void _insertSlashSnippet(String snippet) {
    final text = _contentController.text;
    final cursor = _contentController.selection.isValid && _contentController.selection.baseOffset >= 0
        ? _contentController.selection.baseOffset
        : text.length;
    final start = _slashTriggerStart >= 0 ? _slashTriggerStart : cursor;
    final safeEnd = cursor.clamp(start, text.length);
    final isBlockSnippet =
        snippet.startsWith('>') || snippet.startsWith('#') || snippet.startsWith('```');
    final needsNewline = isBlockSnippet && start > 0 && text[start - 1] != '\n';
    final effectiveSnippet = needsNewline ? '\n$snippet' : snippet;
    final updatedText = text.replaceRange(start, safeEnd, effectiveSnippet);
    _contentController.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: start + effectiveSnippet.length),
    );
    setState(() {
      _activeSlashQuery = null;
      _slashTriggerStart = -1;
    });
    _detectWikiTrigger();
    _saveChanges();
  }

  void _applyTemplateIntoNote(({
    String id,
    String label,
    NoteType type,
    String title,
    String body,
    List<String> tags,
  }) tpl) {
    final existing = _contentController.text.trim();
    final nextBody = existing.isEmpty ? tpl.body : '$existing\n\n${tpl.body}';
    if (_titleController.text.trim().isEmpty || _titleController.text.trim() == 'New Note') {
      _titleController.text = tpl.title;
    }
    _contentController.text = nextBody;
    final mergedTags = <String>{..._currentNote.tags, ...tpl.tags}.toList();
    setState(() {
      _currentNote = _currentNote.copyWith(
        noteType: tpl.type,
        tags: mergedTags,
        updatedAt: DateTime.now(),
      );
    });
    _saveChanges();
  }

  void _detectWikiTrigger() {
    final sel = _contentController.selection;
    if (!sel.isValid || !sel.isCollapsed) {
      if (_activeWikiQuery != null) {
        setState(() {
          _activeWikiQuery = null;
          _wikiTriggerStart = -1;
        });
      }
      return;
    }
    final cursor = sel.baseOffset;
    final prefix = _contentController.text.substring(0, cursor);
    final openIdx = prefix.lastIndexOf('[[');
    if (openIdx >= 0) {
      final fragment = prefix.substring(openIdx + 2);
      if (!fragment.contains(']]') && !fragment.contains('\n')) {
        setState(() {
          _activeWikiQuery = fragment;
          _wikiTriggerStart = openIdx;
        });
        return;
      }
    }
    if (_activeWikiQuery != null) {
      setState(() {
        _activeWikiQuery = null;
        _wikiTriggerStart = -1;
      });
    }
  }

  void _insertWikiLink(Note target) {
    if (_wikiTriggerStart < 0) return;
    final text = _contentController.text;
    final cursor = _contentController.selection.isValid
        ? _contentController.selection.baseOffset
        : text.length;
    final safeEnd = cursor.clamp(_wikiTriggerStart, text.length);
    final replacement = '[[${target.title}]] ';
    final updatedText = text.replaceRange(_wikiTriggerStart, safeEnd, replacement);
    _contentController.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: _wikiTriggerStart + replacement.length),
    );
    setState(() {
      _activeWikiQuery = null;
      _wikiTriggerStart = -1;
    });
    _saveChanges();
  }

  void _onTextChanged() {
    setState(() => _syncStatus = 'Saving...');
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 600), () {
      _saveChanges();
    });
  }

  void _saveChanges({bool updateState = true}) {
    final content = _contentController.text;
    final backlinks = NoteFormattingHelper.resolveBacklinkIds(
      content,
      _allNotes,
      excludeNoteId: _currentNote.id,
    );
    final updated = _currentNote.copyWith(
      title: _titleController.text.trim().isEmpty
          ? 'Untitled Note'
          : _titleController.text.trim(),
      content: content,
      backlinkNoteIds: backlinks,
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
    final start = selection.isValid && selection.start >= 0 ? selection.start : text.length;
    final end = selection.isValid && selection.end >= start ? selection.end : start;

    final newText = text.replaceRange(
      start,
      end,
      '$prefix${text.substring(start, end)}$suffix',
    );
    _contentController.text = newText;
    _contentController.selection = TextSelection.collapsed(
      offset: start + prefix.length,
    );
  }

  void _insertDictatedText(String spoken) {
    final clean = spoken.trim();
    if (clean.isEmpty) return;
    final text = _contentController.text;
    final selection = _contentController.selection;
    final start = selection.isValid && selection.start >= 0 ? selection.start : text.length;
    final needsSpaceBefore = start > 0 && !RegExp(r'[\s\n]$').hasMatch(text.substring(0, start));
    final insertion = '${needsSpaceBefore ? ' ' : ''}$clean ';
    final updated = text.replaceRange(start, start, insertion);
    _contentController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + insertion.length),
    );
  }

  Future<void> _toggleDictation() async {
    final voice = VoiceSpeechService();
    if (_isDictating) {
      await voice.stopListening();
      if (mounted) {
        setState(() {
          _isDictating = false;
          _dictationLiveText = '';
        });
      }
      return;
    }

    setState(() {
      _isDictating = true;
      _dictationLiveText = 'Listening for note dictation...';
    });

    final ok = await voice.startListening(
      onResult: (words) {
        if (mounted) {
          setState(() => _dictationLiveText = words);
        }
      },
      onFinal: (words) {
        if (!mounted) return;
        setState(() {
          _isDictating = false;
          _dictationLiveText = '';
        });
        _insertDictatedText(words);
      },
      onStop: () {
        if (mounted && _isDictating) {
          setState(() {
            _isDictating = false;
            _dictationLiveText = '';
          });
        }
      },
      onError: (err) {
        if (!mounted) return;
        setState(() {
          _isDictating = false;
          _dictationLiveText = '';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), behavior: SnackBarBehavior.floating),
        );
      },
    );

    if (!ok && mounted) {
      setState(() {
        _isDictating = false;
        _dictationLiveText = '';
      });
    }
  }

  void _toggleMarkdownCheckbox(int index) {
    final nextContent = NoteFormattingHelper.toggleCheckboxAtIndex(
      _contentController.text,
      index,
    );
    if (nextContent == _contentController.text) return;
    _contentController.text = nextContent;
    _saveChanges();
  }

  static const String _customTemplatesPrefKey = 'kb_custom_templates_v1';

  List<({String id, String label, NoteType type, String title, String body, List<String> tags})>
      _getCustomBlueprints() {
    if (!sl.isRegistered<LocalStorageService>()) return const [];
    final raw = sl<LocalStorageService>().getPreference(_customTemplatesPrefKey);
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((m) {
      final map = Map<String, dynamic>.from(m);
      return (
        id: map['id']?.toString() ?? const Uuid().v4(),
        label: map['label']?.toString() ?? 'Custom Template',
        type: NoteType.fromString(map['type']?.toString()),
        title: map['title']?.toString() ?? 'Custom Blueprint',
        body: map['body']?.toString() ?? '',
        tags: (map['tags'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[],
      );
    }).toList();
  }

  Future<void> _saveCurrentAsCustomBlueprint() async {
    if (!sl.isRegistered<LocalStorageService>()) return;
    final ctrl = TextEditingController(
      text: _titleController.text.trim().isNotEmpty ? _titleController.text.trim() : 'My Blueprint',
    );
    final label = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Note as Blueprint', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Blueprint Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (label == null || label.trim().isEmpty) return;

    final storage = sl<LocalStorageService>();
    final raw = storage.getPreference(_customTemplatesPrefKey);
    final list = raw is List
        ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    list.add({
      'id': const Uuid().v4(),
      'label': label.trim(),
      'type': _currentNote.noteType.name,
      'title': label.trim(),
      'body': _contentController.text,
      'tags': _currentNote.tags,
    });
    await storage.setPreference(_customTemplatesPrefKey, list);
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved "${label.trim()}" to Knowledge Base Blueprints!')),
      );
    }
  }

  Future<void> _extractChecklistToPlannerTasks() async {
    if (!sl.isRegistered<PlannerRepository>()) return;
    final matches = RegExp(r'^\s*(?:>\s*)?[-*+]\s+\[\s\]\s+(.+)$', multiLine: true)
        .allMatches(_contentController.text)
        .map((m) => (m.group(1) ?? '').trim())
        .where((s) => s.isNotEmpty)
        .toList();

    if (matches.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No unchecked `- [ ]` checklist lines found in this note.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final repo = sl<PlannerRepository>();
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final goalId = _currentNote.connectedGoalIds.isNotEmpty
        ? _currentNote.connectedGoalIds.first
        : null;
    for (final line in matches) {
      await repo.saveTask(
        TaskItem(
          id: const Uuid().v4(),
          title: line,
          plannedDate: todayStr,
          connectedGoalId: goalId,
          connectedNoteIds: [_currentNote.id],
          createdAt: DateTime.now(),
        ),
      );
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Extracted ${matches.length} checklist items into Today\'s Planner!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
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

    if (sl.isRegistered<PlannerRepository>()) {
      await sl<PlannerRepository>().saveTask(newTask);
    }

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
            return SizedBox(
              height: 520,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Connected Second Brain Entities',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Link this note to daily habits, tasks, or high-level goals.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const Divider(height: 20),
                    Expanded(
                      child: ListView(
                        children: [
                          const Text(
                            'LINKED GOALS',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                          ),
                          const SizedBox(height: 8),
                          if (_allGoals.isEmpty)
                            const Text(
                              'No goals available. Create a goal in Planner first.',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            )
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
                                      val ? list.add(g.id) : list.remove(g.id);
                                      _currentNote = _currentNote.copyWith(connectedGoalIds: list);
                                      widget.onSave(_currentNote);
                                    });
                                    setState(() {});
                                  },
                                );
                              }).toList(),
                            ),
                          const SizedBox(height: 16),

                          const Text(
                            'LINKED HABITS',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                          ),
                          const SizedBox(height: 8),
                          if (_allHabits.isEmpty)
                            const Text(
                              'No active habits available.',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _allHabits.map((h) {
                                final isLinked = _currentNote.connectedHabitIds.contains(h.id);
                                return FilterChip(
                                  avatar: Icon(Icons.repeat_rounded, size: 14, color: isLinked ? Colors.white : Colors.grey),
                                  label: Text(h.title),
                                  selected: isLinked,
                                  onSelected: (val) {
                                    setSheetState(() {
                                      final list = List<String>.from(_currentNote.connectedHabitIds);
                                      val ? list.add(h.id) : list.remove(h.id);
                                      _currentNote = _currentNote.copyWith(connectedHabitIds: list);
                                      widget.onSave(_currentNote);
                                    });
                                    setState(() {});
                                  },
                                );
                              }).toList(),
                            ),
                          const SizedBox(height: 16),

                          const Text(
                            'LINKED TASKS',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                          ),
                          const SizedBox(height: 8),
                          if (_allTasks.isEmpty)
                            const Text(
                              'No tasks available to link.',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            )
                          else
                            ..._allTasks.map((task) {
                              final isLinked = _currentNote.connectedTaskIds.contains(task.id);
                              return CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                title: Text(task.title, style: const TextStyle(fontSize: 13)),
                                subtitle: Text('Planned: ${task.plannedDate}'),
                                value: isLinked,
                                onChanged: (val) {
                                  setSheetState(() {
                                    final list = List<String>.from(_currentNote.connectedTaskIds);
                                    val == true ? list.add(task.id) : list.remove(task.id);
                                    _currentNote = _currentNote.copyWith(connectedTaskIds: list);
                                    widget.onSave(_currentNote);
                                  });
                                  setState(() {});
                                },
                              );
                            }),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _promptAddTag() async {
    final ctrl = TextEditingController();
    final newTag = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Note Tag', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g. architecture, q4_goals',
            prefixText: '#',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newTag == null) return;
    final cleaned = newTag.trim().replaceAll('#', '').toLowerCase();
    if (cleaned.isEmpty || _currentNote.tags.contains(cleaned)) return;
    setState(() {
      _currentNote = _currentNote.copyWith(
        tags: [..._currentNote.tags, cleaned],
        updatedAt: DateTime.now(),
      );
    });
    widget.onSave(_currentNote);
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

  void _openLinkedNote(Note target) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => NoteEditorView(
          note: target,
          onSave: widget.onSave,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final wideScreen = MediaQuery.sizeOf(context).width >= 720;
    final canDualReference = MediaQuery.sizeOf(context).width >= 850;
    final otherNotes = _allNotes.where((n) => n.id != _currentNote.id).toList();

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _handleBackPressed),
        titleSpacing: 0,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _syncStatus == 'Saved'
                  ? Colors.green.withValues(alpha: 0.12)
                  : Colors.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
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
        ),
        actions: [
          if (canDualReference && otherNotes.isNotEmpty)
            PopupMenuButton<String>(
              key: const ValueKey('dual_note_reference_button'),
              tooltip: _referenceNote != null
                  ? 'Reference: ${_referenceNote!.title}'
                  : 'Side-by-Side Reference Note',
              icon: Icon(
                _referenceNote != null
                    ? Icons.menu_book_rounded
                    : Icons.menu_book_outlined,
                color: _referenceNote != null ? primaryColor : null,
              ),
              onSelected: (value) {
                if (value == '__close__') {
                  setState(() => _referenceNote = null);
                  return;
                }
                final picked = otherNotes.where((n) => n.id == value).firstOrNull;
                if (picked != null) {
                  setState(() {
                    _referenceNote = picked;
                    _isSplitView = false;
                  });
                }
              },
              itemBuilder: (ctx) => [
                if (_referenceNote != null)
                  const PopupMenuItem<String>(
                    value: '__close__',
                    child: Row(
                      children: [
                        Icon(Icons.close_rounded, size: 18, color: Colors.redAccent),
                        SizedBox(width: 8),
                        Text('Close Reference Pane'),
                      ],
                    ),
                  ),
                ...otherNotes.take(15).map(
                  (n) => PopupMenuItem<String>(
                    value: n.id,
                    child: Row(
                      children: [
                        Icon(
                          _referenceNote?.id == n.id
                              ? Icons.check_circle_rounded
                              : Icons.description_outlined,
                          size: 16,
                          color: _referenceNote?.id == n.id ? primaryColor : Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            n.title.trim().isEmpty ? 'Untitled Note' : n.title.trim(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          if (wideScreen)
            IconButton(
              icon: Icon(_isSplitView ? Icons.vertical_split : Icons.vertical_split_outlined),
              tooltip: _isSplitView ? 'Single Pane' : 'Split Edit & Preview',
              onPressed: () => setState(() {
                _isSplitView = !_isSplitView;
                if (_isSplitView) {
                  _isPreviewMode = false;
                  _referenceNote = null;
                }
              }),
            ),
          if (!_isSplitView)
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
            icon: const Icon(Icons.playlist_add_check_rounded),
            tooltip: 'Extract `- [ ]` Checklist to Planner Tasks',
            onPressed: _extractChecklistToPlannerTasks,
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
          // Metadata, Folder, Type & Tag Strip
          _buildMetadataStrip(isDark, primaryColor),

          // Live Voice Dictation Indicator Banner
          if (_isDictating)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF131B16),
                border: Border(
                  bottom: BorderSide(color: primaryColor.withValues(alpha: 0.4)),
                ),
              ),
              child: Row(
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: VoiceSpeechService().soundLevelNotifier,
                    builder: (_, level, _) => VoiceModulationBars(
                      level: level.clamp(0.18, 1.0),
                      phase: DateTime.now().millisecond / 1000.0,
                      active: true,
                      color: primaryColor,
                      barCount: 7,
                      maxHeight: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _dictationLiveText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: _toggleDictation,
                    child: const Text('Stop', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ),
                ],
              ),
            ),

          // [[Wiki-Link]] Autocomplete Bar when typing [[...
          if (_activeWikiQuery != null && (!_isPreviewMode || _isSplitView))
            _buildWikiSuggestionBar(isDark, primaryColor),

          // /Slash Command Bar when typing /...
          if (_activeSlashQuery != null && (!_isPreviewMode || _isSplitView))
            _buildSlashCommandBar(isDark, primaryColor),

          // Formatting + Dictation Toolbar
          if (!_isPreviewMode || _isSplitView)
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
                  IconButton(
                    icon: Icon(
                      _isDictating ? Icons.mic : Icons.mic_none_outlined,
                      size: 19,
                      color: _isDictating ? Colors.redAccent : primaryColor,
                    ),
                    tooltip: 'Dictate into Note',
                    onPressed: _toggleDictation,
                  ),
                  IconButton(
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    tooltip: 'Slash Commands (/)',
                    onPressed: () {
                      _slashTriggerStart = -1;
                      setState(() => _activeSlashQuery = '');
                    },
                  ),
                  PopupMenuButton<int>(
                    tooltip: 'Insert Smart Template',
                    icon: const Icon(Icons.auto_awesome_mosaic_outlined, size: 18),
                    onSelected: (idx) {
                      if (idx == -1) {
                        _saveCurrentAsCustomBlueprint();
                        return;
                      }
                      final allTemplates = [
                        ...NoteFormattingHelper.noteTemplates,
                        ..._getCustomBlueprints(),
                      ];
                      if (idx >= 0 && idx < allTemplates.length) {
                        _applyTemplateIntoNote(allTemplates[idx]);
                      }
                    },
                    itemBuilder: (_) {
                      final allTemplates = [
                        ...NoteFormattingHelper.noteTemplates,
                        ..._getCustomBlueprints(),
                      ];
                      return [
                        ...List.generate(
                          allTemplates.length,
                          (idx) {
                            final tpl = allTemplates[idx];
                            final vis = NoteFormattingHelper.typeVisual(tpl.type, primaryColor);
                            return PopupMenuItem(
                              value: idx,
                              child: Row(
                                children: [
                                  Icon(vis.icon, size: 16, color: vis.accent),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      tpl.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: -1,
                          child: Row(
                            children: [
                              Icon(Icons.bookmark_add_outlined, size: 16),
                              SizedBox(width: 8),
                              Text('Save This Note as Blueprint', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ];
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.tips_and_updates_outlined, size: 18),
                    tooltip: 'Insert Callout Box',
                    onPressed: () => _insertFormatting('> [!TIP] Key Insight\n> ', ''),
                  ),
                  IconButton(
                    icon: const Icon(Icons.unfold_more_rounded, size: 18),
                    tooltip: 'Insert Collapsible Toggle',
                    onPressed: () => _insertFormatting('>>> Section Title\n', '\n<<<\n'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.link_rounded, size: 18),
                    tooltip: 'Link Another Note [[...]]',
                    onPressed: () => _insertFormatting('[[', ']]'),
                  ),
                  IconButton(icon: const Icon(Icons.title, size: 18), onPressed: () => _insertFormatting('# ', '')),
                  IconButton(icon: const Icon(Icons.format_bold, size: 18), onPressed: () => _insertFormatting('**', '**')),
                  IconButton(icon: const Icon(Icons.format_italic, size: 18), onPressed: () => _insertFormatting('*', '*')),
                  IconButton(icon: const Icon(Icons.format_list_bulleted, size: 18), onPressed: () => _insertFormatting('- ', '')),
                  IconButton(icon: const Icon(Icons.check_box_outlined, size: 18), onPressed: () => _insertFormatting('- [ ] ', '')),
                  IconButton(icon: const Icon(Icons.code, size: 18), onPressed: () => _insertFormatting('```\n', '\n```')),
                  IconButton(icon: const Icon(Icons.format_quote, size: 18), onPressed: () => _insertFormatting('> ', '')),
                  IconButton(icon: const Icon(Icons.open_in_new, size: 18), onPressed: () => _insertFormatting('[', '](https://)')),
                ],
              ),
            ),

          // Main Editor / Preview / Split / Dual-Note Reference Canvas
          Expanded(
            child: _referenceNote != null && canDualReference
                ? Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: _isPreviewMode
                            ? _buildInteractivePreview(isDark, primaryColor)
                            : _buildEditCanvas(),
                      ),
                      VerticalDivider(
                        width: 1,
                        color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder,
                      ),
                      Expanded(
                        flex: 5,
                        child: _buildReferenceNotePane(
                          _referenceNote!,
                          isDark,
                          primaryColor,
                        ),
                      ),
                    ],
                  )
                : (_isSplitView && wideScreen
                    ? Row(
                        children: [
                          Expanded(child: _buildEditCanvas()),
                          VerticalDivider(
                            width: 1,
                            color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder,
                          ),
                          Expanded(child: _buildInteractivePreview(isDark, primaryColor)),
                        ],
                      )
                    : (_isPreviewMode
                        ? _buildInteractivePreview(isDark, primaryColor)
                        : _buildEditCanvas())),
          ),

          // Read-Later URL Cards + Wiki Backlinks Graph Footer
          _buildKnowledgeFooter(isDark, primaryColor),
        ],
      ),
    );
  }

  Widget _buildMetadataStrip(bool isDark, Color primaryColor) {
    final stats = NoteFormattingHelper.computeStats(_contentController.text);
    final typeVisual = NoteFormattingHelper.typeVisual(_currentNote.noteType, primaryColor);
    NoteFolder? activeFolder;
    for (final f in _allFolders) {
      if (f.id == _currentNote.folderId) {
        activeFolder = f;
        break;
      }
    }
    final folderColor = activeFolder != null
        ? NoteFormattingHelper.parseHexColor(activeFolder.colorHex, primaryColor)
        : Colors.grey;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
        border: Border(
          bottom: BorderSide(
            color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder,
          ),
        ),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PopupMenuButton<NoteType>(
            tooltip: 'Change Note Type',
            onSelected: (selectedType) {
              setState(() {
                _currentNote = _currentNote.copyWith(
                  noteType: selectedType,
                  updatedAt: DateTime.now(),
                );
              });
              widget.onSave(_currentNote);
            },
            itemBuilder: (ctx) => NoteType.values.map((t) {
              final vis = NoteFormattingHelper.typeVisual(t, primaryColor);
              return PopupMenuItem(
                value: t,
                child: Row(
                  children: [
                    Icon(vis.icon, size: 16, color: vis.accent),
                    const SizedBox(width: 8),
                    Text(vis.label, style: const TextStyle(fontSize: 12.5)),
                  ],
                ),
              );
            }).toList(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: typeVisual.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(typeVisual.icon, size: 12, color: typeVisual.accent),
                  const SizedBox(width: 4),
                  Text(
                    typeVisual.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: typeVisual.accent,
                    ),
                  ),
                  Icon(Icons.arrow_drop_down, size: 14, color: typeVisual.accent),
                ],
              ),
            ),
          ),
          if (_allFolders.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: 'Move to Folder',
              onSelected: (val) {
                setState(() {
                  _currentNote = val.isEmpty
                      ? _currentNote.copyWith(clearFolderId: true, updatedAt: DateTime.now())
                      : _currentNote.copyWith(folderId: val, updatedAt: DateTime.now());
                });
                widget.onSave(_currentNote);
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: '',
                  child: Row(
                    children: [
                      Icon(Icons.folder_off_outlined, size: 16, color: Colors.grey),
                      SizedBox(width: 8),
                      Text('Unfiled (Root)', style: TextStyle(fontSize: 12.5)),
                    ],
                  ),
                ),
                ..._allFolders.map((f) {
                  final c = NoteFormattingHelper.parseHexColor(f.colorHex, primaryColor);
                  return PopupMenuItem(
                    value: f.id,
                    child: Row(
                      children: [
                        Icon(Icons.folder_rounded, size: 16, color: c),
                        const SizedBox(width: 8),
                        Text(f.name, style: const TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  );
                }),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: folderColor.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.folder_outlined, size: 12, color: folderColor),
                    const SizedBox(width: 4),
                    Text(
                      activeFolder?.name ?? 'Folder',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: folderColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${stats.words} words • ${stats.readingMinutes}m read',
              style: const TextStyle(fontSize: 10.5, color: Colors.grey, fontWeight: FontWeight.w600),
            ),
          ),
          ..._currentNote.tags.map(
            (tag) => InputChip(
              label: Text('#$tag', style: const TextStyle(fontSize: 11)),
              visualDensity: VisualDensity.compact,
              deleteIcon: const Icon(Icons.close, size: 13),
              onDeleted: () {
                setState(() {
                  _currentNote = _currentNote.copyWith(
                    tags: _currentNote.tags.where((t) => t != tag).toList(),
                    updatedAt: DateTime.now(),
                  );
                });
                widget.onSave(_currentNote);
              },
            ),
          ),
          ActionChip(
            avatar: Icon(Icons.add, size: 13, color: primaryColor),
            label: const Text('Tag', style: TextStyle(fontSize: 11)),
            visualDensity: VisualDensity.compact,
            onPressed: _promptAddTag,
          ),
        ],
      ),
    );
  }

  Widget _buildSlashCommandBar(bool isDark, Color primaryColor) {
    final q = (_activeSlashQuery ?? '').toLowerCase();
    final matches = NoteFormattingHelper.slashCommands
        .where(
          (cmd) =>
              q.isEmpty ||
              cmd.command.contains(q) ||
              cmd.description.toLowerCase().contains(q),
        )
        .toList();

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF151C24) : const Color(0xFFEEF3F7),
        border: Border(
          bottom: BorderSide(color: primaryColor.withValues(alpha: 0.25)),
        ),
      ),
      child: matches.isEmpty
          ? const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'No matching /command — try /tip, /toggle, /meeting, /book, /tasks',
                style: TextStyle(fontSize: 11.5, color: Colors.grey),
              ),
            )
          : ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: matches.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (ctx, i) {
                final cmd = matches[i];
                return ActionChip(
                  avatar: Icon(cmd.icon, size: 14, color: primaryColor),
                  label: Text(
                    '${cmd.label} · ${cmd.description}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _insertSlashSnippet(cmd.snippet),
                );
              },
            ),
    );
  }

  Widget _buildWikiSuggestionBar(bool isDark, Color primaryColor) {
    final q = (_activeWikiQuery ?? '').toLowerCase();
    final matches = _allNotes
        .where(
          (n) =>
              n.id != _currentNote.id &&
              (q.isEmpty || n.title.toLowerCase().contains(q)),
        )
        .take(6)
        .toList();

    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF141D18) : const Color(0xFFEDF3EE),
        border: Border(
          bottom: BorderSide(color: primaryColor.withValues(alpha: 0.25)),
        ),
      ),
      child: matches.isEmpty
          ? const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Keep typing note title to create [[Wiki-Link]]...',
                style: TextStyle(fontSize: 11.5, color: Colors.grey),
              ),
            )
          : ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: matches.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (ctx, i) {
                final target = matches[i];
                return ActionChip(
                  avatar: Icon(Icons.link_rounded, size: 13, color: primaryColor),
                  label: Text(target.title, style: const TextStyle(fontSize: 11.5)),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _insertWikiLink(target),
                );
              },
            ),
    );
  }

  Widget _buildEditCanvas() {
    return Padding(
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
                hintText: 'Write Markdown, type / for templates & callouts, [[ for wiki-links, or tap the Mic...',
                border: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReferenceNotePane(Note refNote, bool isDark, Color primaryColor) {
    final safeTitle = refNote.title.trim().isEmpty ? 'Untitled Note' : refNote.title.trim();
    return Container(
      color: isDark
          ? CalmColors.darkSurfaceInset.withValues(alpha: 0.45)
          : CalmColors.lightSurfaceInset.withValues(alpha: 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
              border: Border(
                bottom: BorderSide(
                  color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder,
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'REFERENCE',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    safeTitle,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    final linkTitle = refNote.title.trim();
                    if (linkTitle.isNotEmpty) {
                      _insertFormatting('[[$linkTitle]]', '');
                    }
                  },
                  icon: const Icon(Icons.link_rounded, size: 14),
                  label: const Text('Cite', style: TextStyle(fontSize: 11)),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  tooltip: 'Open Reference Note',
                  onPressed: () => _openLinkedNote(refNote),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 16),
                  tooltip: 'Close Reference',
                  onPressed: () => setState(() => _referenceNote = null),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: refNote.content.trim().isEmpty
                  ? Text(
                      'This reference note has no body content yet.',
                      style: TextStyle(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        color: isDark ? Colors.white54 : Colors.black45,
                      ),
                    )
                  : MarkdownBody(
                      data: refNote.content,
                      styleSheet: _markdownStyleSheet(isDark, primaryColor),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  MarkdownStyleSheet _markdownStyleSheet(bool isDark, Color primaryColor) {
    return MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      h1: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, height: 1.3),
      h2: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: primaryColor,
      ),
      p: const TextStyle(fontSize: 15, height: 1.6),
      blockquoteDecoration: BoxDecoration(
        color: primaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: primaryColor.withValues(alpha: 0.28)),
      ),
      codeblockDecoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }

  Widget _buildMarkdownSection(
    String data,
    int checkboxOffset,
    bool isDark,
    Color primaryColor,
  ) {
    int localCounter = 0;
    return MarkdownBody(
      data: data,
      checkboxBuilder: (checked) {
        final targetIndex = checkboxOffset + localCounter++;
        return GestureDetector(
          onTap: () => _toggleMarkdownCheckbox(targetIndex),
          child: Icon(
            checked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
            size: 18,
            color: checked ? primaryColor : Colors.grey,
          ),
        );
      },
      styleSheet: _markdownStyleSheet(isDark, primaryColor),
    );
  }

  Widget _buildCalloutCard(
    NoteContentBlock block,
    bool isDark,
    Color primaryColor,
  ) {
    final visual = NoteFormattingHelper.calloutVisual(block.calloutType, primaryColor);
    final headerText = block.title.isNotEmpty ? block.title : visual.label;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: visual.accent.withValues(alpha: isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: visual.accent.withValues(alpha: 0.28)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 12),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: visual.accent, width: 3.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(visual.icon, size: 16, color: visual.accent),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      headerText,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: visual.accent,
                      ),
                    ),
                  ),
                  Text(
                    visual.label,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: visual.accent.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
              if (block.content.isNotEmpty) ...[
                const SizedBox(height: 6),
                _buildMarkdownSection(
                  block.content,
                  block.checkboxOffset,
                  isDark,
                  primaryColor,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCollapsibleToggle(
    NoteContentBlock block,
    bool isDark,
    Color primaryColor,
  ) {
    final isExpanded = _expandedToggles.contains(block.toggleIndex);
    final borderColor = isDark ? CalmColors.darkBorder : CalmColors.lightBorder;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isExpanded ? primaryColor.withValues(alpha: 0.4) : borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _expandedToggles.remove(block.toggleIndex);
                } else {
                  _expandedToggles.add(block.toggleIndex);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    isExpanded ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_right_rounded,
                    size: 18,
                    color: primaryColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      block.title,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    isExpanded ? 'Hide' : 'Expand',
                    style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded && block.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 14, 12),
              child: _buildMarkdownSection(
                block.content,
                block.checkboxOffset,
                isDark,
                primaryColor,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInteractivePreview(bool isDark, Color primaryColor) {
    final blocks = NoteFormattingHelper.parseStructuredBlocks(_contentController.text);
    final titleText = _titleController.text.trim().isEmpty ? 'Untitled Note' : _titleController.text.trim();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titleText,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, height: 1.3),
          ),
          const SizedBox(height: 12),
          if (blocks.isEmpty)
            const Text(
              'Nothing here yet — switch back to Edit or type / to drop a template.',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            )
          else
            ...blocks.map((block) {
              switch (block.kind) {
                case NoteContentBlockKind.callout:
                  return _buildCalloutCard(block, isDark, primaryColor);
                case NoteContentBlockKind.toggle:
                  return _buildCollapsibleToggle(block, isDark, primaryColor);
                case NoteContentBlockKind.markdown:
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: _buildMarkdownSection(
                      block.content,
                      block.checkboxOffset,
                      isDark,
                      primaryColor,
                    ),
                  );
              }
            }),
        ],
      ),
    );
  }

  Widget _buildKnowledgeFooter(bool isDark, Color primaryColor) {
    final graph = NoteFormattingHelper.resolveGraphConnections(
      _currentNote.copyWith(content: _contentController.text),
      _allNotes,
    );
    final urls = NoteFormattingHelper.extractUrls(_contentController.text);
    if (graph.outgoing.isEmpty && graph.incoming.isEmpty && urls.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
        border: Border(
          top: BorderSide(color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (urls.isNotEmpty) ...[
            Text(
              'SAVED LINKS (${urls.length})',
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: urls.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final meta = SmartUrlMetadataService.analyzeUrl(urls[i]);
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: meta.rawUrl));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Copied link: ${meta.cleanTitle}'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.article_outlined, size: 14, color: primaryColor),
                          const SizedBox(width: 6),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                meta.cleanTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${meta.domain} • ${meta.readingTimeLabel}',
                                style: const TextStyle(fontSize: 9.5, color: Colors.grey),
                              ),
                            ],
                          ),
                          const SizedBox(width: 6),
                          const Icon(Icons.copy_rounded, size: 12, color: Colors.grey),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            if (graph.outgoing.isNotEmpty || graph.incoming.isNotEmpty) const SizedBox(height: 8),
          ],
          if (graph.outgoing.isNotEmpty || graph.incoming.isNotEmpty) ...[
            const Text(
              'WIKI LINKS & BACKLINKS',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...graph.outgoing.map(
                    (n) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        avatar: Icon(Icons.arrow_outward_rounded, size: 13, color: primaryColor),
                        label: Text(n.title, style: const TextStyle(fontSize: 11)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _openLinkedNote(n),
                      ),
                    ),
                  ),
                  ...graph.incoming.map(
                    (n) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        avatar: const Icon(Icons.subdirectory_arrow_left_rounded, size: 13, color: Color(0xFF4C9A9A)),
                        label: Text('From: ${n.title}', style: const TextStyle(fontSize: 11)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _openLinkedNote(n),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
