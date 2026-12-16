import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/orbito_logo_mark.dart';
import '../../../knowledge_base/data/repositories/note_repository.dart';
import '../../../knowledge_base/domain/models/note.dart';
import '../../domain/services/worklog_generator_service.dart';

/// Interactive Standup Worklog & Brag Sheet Studio with instant 1-tap Copy & Paste presets.
class StandupWorklogSheet extends StatefulWidget {
  final WorklogRangePreset initialPreset;
  final WorklogFormat initialFormat;

  const StandupWorklogSheet({
    super.key,
    this.initialPreset = WorklogRangePreset.today,
    this.initialFormat = WorklogFormat.todayDone,
  });

  static Future<void> show(
    BuildContext context, {
    WorklogRangePreset initialPreset = WorklogRangePreset.today,
    WorklogFormat initialFormat = WorklogFormat.todayDone,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StandupWorklogSheet(
        initialPreset: initialPreset,
        initialFormat: initialFormat,
      ),
    );
  }

  @override
  State<StandupWorklogSheet> createState() => _StandupWorklogSheetState();
}

class _StandupWorklogSheetState extends State<StandupWorklogSheet> {
  late WorklogRangePreset _preset;
  late WorklogFormat _format;
  DateTime? _customStart;
  DateTime? _customEnd;
  WorklogIncludeOptions _options = const WorklogIncludeOptions();
  late WorklogSnapshot _snapshot;
  final TextEditingController _previewCtrl = TextEditingController();
  bool _savedToNotes = false;

  @override
  void initState() {
    super.initState();
    _preset = widget.initialPreset;
    _format = widget.initialFormat;
    _rebuild();
  }

  @override
  void dispose() {
    _previewCtrl.dispose();
    super.dispose();
  }

  void _rebuild() {
    _snapshot = WorklogGeneratorService.collectFromApp(
      preset: _preset,
      customStart: _customStart,
      customEnd: _customEnd,
    );
    _previewCtrl.text = WorklogGeneratorService.formatWorklog(
      _snapshot,
      format: _format,
      options: _options,
    );
    _savedToNotes = false;
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final initialRange = DateTimeRange(
      start: _customStart ?? now.subtract(const Duration(days: 6)),
      end: _customEnd ?? now,
    );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      initialDateRange: initialRange,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _preset = WorklogRangePreset.custom;
      _customStart = picked.start;
      _customEnd = picked.end;
      _rebuild();
    });
  }

  Future<void> _copyText(String text, String confirmationLabel) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$confirmationLabel (${text.split('\n').length} lines copied)'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _saveToNotes() async {
    if (!sl.isRegistered<NoteRepository>()) return;
    final body = _previewCtrl.text.trim();
    if (body.isEmpty) return;

    final stamp = DateFormat('MMM d, yyyy').format(DateTime.now());
    final note = Note(
      id: const Uuid().v4(),
      title: 'Worklog & Brag Sheet — $stamp',
      content: body,
      noteType: NoteType.journal,
      tags: const ['worklog', 'brag-sheet'],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await sl<NoteRepository>().saveNote(note);
    if (!mounted) return;
    setState(() => _savedToNotes = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Saved Worklog & Brag Sheet to Knowledge Base Vault!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spec = context.orbitoTheme;
    final p = spec.palette;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Container(
            margin: const EdgeInsets.only(top: 32),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border.all(color: p.border),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: p.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const OrbitoLogoMark(size: 30),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Standup Worklog & Brag Sheet',
                                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                '${_snapshot.completedTasks.length} tasks done • ${_snapshot.totalFocusMinutes}m focus • ${_snapshot.completedHabits.length} habits • ${_snapshot.touchedNotes.length} notes',
                                style: TextStyle(fontSize: 11.5, color: p.textMuted),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Timeframe selector
                    Text(
                      'TIMEFRAME',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: p.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: WorklogRangePreset.values.map((preset) {
                        final selected = _preset == preset;
                        return ChoiceChip(
                          label: Text(
                            preset.label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                          selected: selected,
                          selectedColor: p.primaryTint,
                          onSelected: (_) {
                            if (preset == WorklogRangePreset.custom) {
                              _pickCustomRange();
                            } else {
                              setState(() {
                                _preset = preset;
                                _rebuild();
                              });
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),

                    // Output Format selector
                    Text(
                      'COPY FORMAT',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: p.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: WorklogFormat.values.map((fmt) {
                        final selected = _format == fmt;
                        return ChoiceChip(
                          label: Text(
                            fmt.label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                          selected: selected,
                          selectedColor: p.primaryTint,
                          onSelected: (_) {
                            setState(() {
                              _format = fmt;
                              _rebuild();
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),

                    // Section inclusion toggles
                    Text(
                      'INCLUDE SECTIONS',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: p.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _ToggleChip(
                          label: 'Completed Tasks',
                          selected: _options.includeTasks,
                          onTap: () => setState(() {
                            _options = _options.copyWith(includeTasks: !_options.includeTasks);
                            _rebuild();
                          }),
                        ),
                        _ToggleChip(
                          label: 'Up Next',
                          selected: _options.includeUpNext,
                          onTap: () => setState(() {
                            _options = _options.copyWith(includeUpNext: !_options.includeUpNext);
                            _rebuild();
                          }),
                        ),
                        _ToggleChip(
                          label: 'Deep Focus',
                          selected: _options.includeFocus,
                          onTap: () => setState(() {
                            _options = _options.copyWith(includeFocus: !_options.includeFocus);
                            _rebuild();
                          }),
                        ),
                        _ToggleChip(
                          label: 'Habits',
                          selected: _options.includeHabits,
                          onTap: () => setState(() {
                            _options = _options.copyWith(includeHabits: !_options.includeHabits);
                            _rebuild();
                          }),
                        ),
                        _ToggleChip(
                          label: 'Goals',
                          selected: _options.includeGoals,
                          onTap: () => setState(() {
                            _options = _options.copyWith(includeGoals: !_options.includeGoals);
                            _rebuild();
                          }),
                        ),
                        _ToggleChip(
                          label: 'Notes',
                          selected: _options.includeNotes,
                          onTap: () => setState(() {
                            _options = _options.copyWith(includeNotes: !_options.includeNotes);
                            _rebuild();
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Editable Ready-to-Paste Preview
                    TextField(
                      controller: _previewCtrl,
                      maxLines: 11,
                      minLines: 7,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: p.textMain,
                        fontFamily: 'monospace',
                      ),
                      decoration: InputDecoration(
                        labelText: 'Editable Copy & Paste Preview (${_snapshot.rangeLabel})',
                        filled: true,
                        fillColor: p.surfaceInset,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: p.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: p.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Instant Copy & Save Buttons
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _copyText(
                            _previewCtrl.text,
                            'Copied ${_format.label} to clipboard',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: p.primary,
                            foregroundColor: p.onPrimary,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          icon: const Icon(Icons.content_copy_rounded, size: 17),
                          label: Text(
                            'Copy ${_format.label}',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _copyText(
                            WorklogGeneratorService.formatCompletedTasksOnly(_snapshot),
                            'Copied completed tasks list',
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          icon: const Icon(Icons.checklist_rtl_rounded, size: 17),
                          label: Text(
                            'Copy Tasks Only (${_snapshot.completedTasks.length})',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _savedToNotes ? null : _saveToNotes,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          icon: Icon(
                            _savedToNotes ? Icons.check_circle_outline : Icons.bookmark_add_outlined,
                            size: 17,
                          ),
                          label: Text(
                            _savedToNotes ? 'Saved to Notes' : 'Save Note',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.orbitoTheme.palette;
    return FilterChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: selected,
      selectedColor: p.primaryTint,
      checkmarkColor: p.primary,
      onSelected: (_) => onTap(),
    );
  }
}
