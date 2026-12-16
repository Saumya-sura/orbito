import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../core/services/focus_session_controller.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../knowledge_base/data/repositories/note_repository.dart';
import '../../../knowledge_base/domain/models/note.dart';

/// Shared helper to append Focus Scratchpad thoughts or Post-Alarm debrief entries
/// into an attached Knowledge Base note (or auto-create a Focus Session Log note).
class FocusNoteDebriefHelper {
  static Future<Note?> appendEntryToNote({
    String? noteId,
    required String entryText,
    String sessionTitle = 'Focus Session Log',
    int? focusedMinutes,
  }) async {
    final clean = entryText.trim();
    if (clean.isEmpty || !sl.isRegistered<NoteRepository>()) return null;

    final repo = sl<NoteRepository>();
    final now = DateTime.now();
    final timeStr = DateFormat('MMM d, HH:mm').format(now);
    final durationTag = focusedMinutes != null && focusedMinutes > 0
        ? ' • ${focusedMinutes}m'
        : '';
    final formattedLine = '- **[$timeStr$durationTag]** $clean';

    Note? target;
    if (noteId != null && noteId.isNotEmpty) {
      target = repo.getAllNotes().where((n) => n.id == noteId).firstOrNull;
    }

    if (target == null) {
      final notes = repo.getAllNotes();
      target = notes
          .where((n) => n.title.toLowerCase() == 'focus scratchpad & debrief')
          .firstOrNull;
    }

    if (target != null) {
      final separator = target.content.trim().isEmpty ? '' : '\n';
      final updated = target.copyWith(
        content: '${target.content.trimRight()}$separator$formattedLine',
        updatedAt: now,
      );
      await repo.saveNote(updated);
      return updated;
    }

    final newNote = Note(
      id: const Uuid().v4(),
      title: 'Focus Scratchpad & Debrief',
      content:
          '> [!TIP] $sessionTitle\n> Mid-session ideas & post-session debriefs captured from Focus Centre.\n\n$formattedLine',
      noteType: NoteType.journal,
      tags: const ['focus-log'],
      createdAt: now,
      updatedAt: now,
    );
    await repo.saveNote(newNote);
    FocusSessionController().setConnectedNoteId(newNote.id);
    return newNote;
  }
}

/// Distraction-free Focus Scratchpad drawer usable during Pomodoro, Solo Focus, or Zen Mode.
class FocusNoteScratchpadSheet extends StatefulWidget {
  const FocusNoteScratchpadSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FocusNoteScratchpadSheet(),
    );
  }

  @override
  State<FocusNoteScratchpadSheet> createState() => _FocusNoteScratchpadSheetState();
}

class _FocusNoteScratchpadSheetState extends State<FocusNoteScratchpadSheet> {
  final TextEditingController _captureCtrl = TextEditingController();
  final FocusSessionController _focusCtrl = FocusSessionController();
  List<Note> _notes = const [];
  String? _selectedNoteId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedNoteId = _focusCtrl.snapshot.connectedNoteId;
    if (sl.isRegistered<NoteRepository>()) {
      _notes = sl<NoteRepository>().getAllNotes();
    }
  }

  @override
  void dispose() {
    _captureCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveThought() async {
    final text = _captureCtrl.text.trim();
    if (text.isEmpty || _saving) return;
    setState(() => _saving = true);
    final saved = await FocusNoteDebriefHelper.appendEntryToNote(
      noteId: _selectedNoteId,
      entryText: text,
      sessionTitle: _focusCtrl.snapshot.taskTitle,
    );
    if (!mounted) return;
    _captureCtrl.clear();
    if (saved != null) {
      _focusCtrl.setConnectedNoteId(saved.id);
      _selectedNoteId = saved.id;
      if (sl.isRegistered<NoteRepository>()) {
        _notes = sl<NoteRepository>().getAllNotes();
      }
    }
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Logged to "${saved?.title ?? 'Focus Note'}"'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final attachedNote = _notes.where((n) => n.id == _selectedNoteId).firstOrNull;
    final dark = OrbitoThemePalettes.activePreset.dark;
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: dark.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: dark.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.edit_note_rounded, color: dark.primary, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Focus Session Scratchpad',
                    style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            if (_notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              DropdownButtonFormField<String?>(
                initialValue: attachedNote?.id,
                isExpanded: true,
                dropdownColor: dark.surfaceInset,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(
                  labelText: 'Target Knowledge Base Note',
                  labelStyle: TextStyle(color: Colors.white60, fontSize: 11.5),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Auto-create "Focus Scratchpad & Debrief"'),
                  ),
                  ..._notes.map(
                    (n) => DropdownMenuItem<String?>(
                      value: n.id,
                      child: Text(n.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: (v) {
                  setState(() => _selectedNoteId = v);
                  _focusCtrl.setConnectedNoteId(v);
                },
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _captureCtrl,
              autofocus: true,
              maxLines: 3,
              minLines: 2,
              style: const TextStyle(color: Colors.white, fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Capture thought, blocker, or insight without breaking focus...',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 12.5),
                filled: true,
                fillColor: dark.surfaceInset,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white12),
                ),
              ),
              onSubmitted: (_) => _saveThought(),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _saveThought,
                style: ElevatedButton.styleFrom(
                  backgroundColor: dark.primary,
                  foregroundColor: dark.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.add_comment_rounded, size: 17),
                label: const Text('Append to Attached Note', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
