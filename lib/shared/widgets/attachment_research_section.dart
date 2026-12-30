import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/di/service_locator.dart';
import '../../core/theme/color_palette.dart';
import '../../features/knowledge_base/data/repositories/note_repository.dart';
import '../../features/knowledge_base/domain/models/note.dart';
import '../../features/knowledge_base/presentation/widgets/note_editor_view.dart';
import '../models/common_enums.dart';

/// Compact color-coded workflow status pill (`In Progress`, `Blocked`, `Done`, etc.).
class ItemStatusChip extends StatelessWidget {
  final TaskStatus status;
  final VoidCallback? onTap;
  final bool compact;

  const ItemStatusChip({
    super.key,
    required this.status,
    this.onTap,
    this.compact = false,
  });

  static Color accentFor(TaskStatus status) {
    switch (status) {
      case TaskStatus.inProgress:
        return const Color(0xFF4C759A);
      case TaskStatus.blocked:
        return const Color(0xFFD65A31);
      case TaskStatus.completed:
        return CalmColors.success;
      case TaskStatus.cancelled:
        return Colors.grey;
      case TaskStatus.notStarted:
        return const Color(0xFF7D8580);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = accentFor(status);
    final badge = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 0.7),
      ),
      child: Text(
        status.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: compact ? 9.5 : 10.5,
          fontWeight: FontWeight.w700,
          color: accent,
        ),
      ),
    );
    if (onTap == null) return badge;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: badge,
    );
  }
}

/// Interactive horizontal/wrapping strip displaying embedded attachments & linked research notes.
class EmbeddedAttachmentsStrip extends StatelessWidget {
  final List<EmbeddedAttachment> attachments;
  final List<String> connectedNoteIds;
  final String? urlLink;
  final bool compact;

  const EmbeddedAttachmentsStrip({
    super.key,
    this.attachments = const [],
    this.connectedNoteIds = const [],
    this.urlLink,
    this.compact = false,
  });

  static IconData _iconForType(String type) {
    switch (type) {
      case 'research':
        return Icons.science_outlined;
      case 'doc':
        return Icons.description_outlined;
      case 'image':
        return Icons.image_outlined;
      case 'code':
        return Icons.code_rounded;
      case 'link':
      default:
        return Icons.attach_file_rounded;
    }
  }

  void _openAttachmentPreview(BuildContext context, EmbeddedAttachment item) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(_iconForType(item.type), size: 18, color: CalmColors.lightPrimary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                item.label,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'TYPE: ${item.type.toUpperCase()}',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            SelectableText(
              item.url.isEmpty ? item.label : item.url,
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
        actions: [
          if (item.url.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 15),
              label: const Text('Copy Reference'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: item.url));
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Attachment reference copied'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openLinkedNote(BuildContext context, Note note) {
    final repo = sl.isRegistered<NoteRepository>() ? sl<NoteRepository>() : null;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NoteEditorView(
          note: note,
          onSave: (updated) async {
            await repo?.saveNote(updated);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasUrl = urlLink != null && urlLink!.trim().isNotEmpty;
    final linkedNotes = <Note>[];
    if (connectedNoteIds.isNotEmpty && sl.isRegistered<NoteRepository>()) {
      final allNotes = sl<NoteRepository>().getAllNotes();
      for (final id in connectedNoteIds) {
        final match = allNotes.where((n) => n.id == id).firstOrNull;
        if (match != null) linkedNotes.add(match);
      }
    }

    if (!hasUrl && attachments.isEmpty && linkedNotes.isEmpty) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final noteColor = const Color(0xFF9C8CE0);
    final attachColor = const Color(0xFF4C759A);
    final chipPadH = compact ? 6.0 : 8.0;
    final chipPadV = compact ? 2.0 : 3.5;
    final textSize = compact ? 10.0 : 10.5;

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        if (hasUrl)
          InkWell(
            onTap: () => _openAttachmentPreview(
              context,
              EmbeddedAttachment(label: urlLink!.trim(), url: urlLink!.trim(), type: 'link'),
            ),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: chipPadH, vertical: chipPadV),
              decoration: BoxDecoration(
                color: attachColor.withValues(alpha: isDark ? 0.2 : 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.link_rounded, size: compact ? 11 : 12, color: attachColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: Text(
                        urlLink!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: textSize, fontWeight: FontWeight.w600, color: attachColor),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ...attachments.map(
          (att) => InkWell(
            onTap: () => _openAttachmentPreview(context, att),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: chipPadH, vertical: chipPadV),
              decoration: BoxDecoration(
                color: attachColor.withValues(alpha: isDark ? 0.2 : 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_iconForType(att.type), size: compact ? 11 : 12, color: attachColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: Text(
                        att.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: textSize, fontWeight: FontWeight.w600, color: attachColor),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ...linkedNotes.map(
          (note) => InkWell(
            onTap: () => _openLinkedNote(context, note),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: chipPadH, vertical: chipPadV),
              decoration: BoxDecoration(
                color: noteColor.withValues(alpha: isDark ? 0.22 : 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.menu_book_rounded, size: compact ? 11 : 12, color: noteColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: Text(
                        note.title.trim().isEmpty ? 'Research Note' : note.title.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: textSize, fontWeight: FontWeight.w600, color: noteColor),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Reusable editor widget for Embedded Attachments & Linked Knowledge Base Research Notes.
class AttachmentResearchEditor extends StatefulWidget {
  final List<EmbeddedAttachment> attachments;
  final List<String> connectedNoteIds;
  final ValueChanged<List<EmbeddedAttachment>> onAttachmentsChanged;
  final ValueChanged<List<String>> onConnectedNotesChanged;

  const AttachmentResearchEditor({
    super.key,
    required this.attachments,
    required this.connectedNoteIds,
    required this.onAttachmentsChanged,
    required this.onConnectedNotesChanged,
  });

  @override
  State<AttachmentResearchEditor> createState() => _AttachmentResearchEditorState();
}

class _AttachmentResearchEditorState extends State<AttachmentResearchEditor> {
  final TextEditingController _labelCtrl = TextEditingController();
  final TextEditingController _urlCtrl = TextEditingController();
  String _type = 'link';

  @override
  void dispose() {
    _labelCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  void _addAttachment() {
    final label = _labelCtrl.text.trim();
    final url = _urlCtrl.text.trim();
    if (label.isEmpty && url.isEmpty) return;
    final next = [
      ...widget.attachments,
      EmbeddedAttachment(
        label: label.isNotEmpty ? label : url,
        url: url,
        type: _type,
      ),
    ];
    _labelCtrl.clear();
    _urlCtrl.clear();
    widget.onAttachmentsChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final notes = sl.isRegistered<NoteRepository>()
        ? sl<NoteRepository>().getAllNotes()
        : const <Note>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Embed Attachments & Research Links',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Builder(
          builder: (context) {
            final isNarrow = MediaQuery.sizeOf(context).width < 520;
            final titleField = TextField(
              controller: _labelCtrl,
              decoration: const InputDecoration(
                hintText: 'Title (e.g. Figma Spec)',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            );
            final urlField = TextField(
              controller: _urlCtrl,
              decoration: const InputDecoration(
                hintText: 'URL / Path / Note',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            );
            if (isNarrow) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  titleField,
                  const SizedBox(height: 6),
                  urlField,
                ],
              );
            }
            return Row(
              children: [
                Expanded(flex: 5, child: titleField),
                const SizedBox(width: 6),
                Expanded(flex: 5, child: urlField),
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              DropdownButton<String>(
                value: _type,
                isDense: true,
                underline: const SizedBox(),
                items: const [
                  DropdownMenuItem(value: 'link', child: Text('Link', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 'research', child: Text('Research', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 'doc', child: Text('Doc / PDF', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 'image', child: Text('Image', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 'code', child: Text('Code / Repo', style: TextStyle(fontSize: 12))),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _type = v);
                },
              ),
              TextButton.icon(
                onPressed: _addAttachment,
                icon: const Icon(Icons.add_link_rounded, size: 16),
                label: const Text('Attach', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ),
        if (widget.attachments.isNotEmpty) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: widget.attachments.asMap().entries.map((entry) {
              return Chip(
                visualDensity: VisualDensity.compact,
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 155),
                  child: Text(
                    '${entry.value.type}: ${entry.value.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10.5),
                  ),
                ),
                onDeleted: () {
                  final next = List<EmbeddedAttachment>.from(widget.attachments)..removeAt(entry.key);
                  widget.onAttachmentsChanged(next);
                },
              );
            }).toList(),
          ),
        ],
        if (notes.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text(
            'Link Relevant Knowledge Base Research',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: notes.take(12).map((n) {
              final selected = widget.connectedNoteIds.contains(n.id);
              return FilterChip(
                selected: selected,
                visualDensity: VisualDensity.compact,
                avatar: const Icon(Icons.menu_book_outlined, size: 13),
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 155),
                  child: Text(
                    n.title.trim().isEmpty ? 'Untitled Note' : n.title.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                onSelected: (on) {
                  final next = List<String>.from(widget.connectedNoteIds);
                  if (on && !next.contains(n.id)) {
                    next.add(n.id);
                  } else if (!on) {
                    next.remove(n.id);
                  }
                  widget.onConnectedNotesChanged(next);
                },
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}
