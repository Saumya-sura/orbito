import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/folder.dart';
import '../../domain/models/note.dart';
import '../../domain/services/note_formatting_helper.dart';

class NoteCard extends StatelessWidget {
  final Note note;
  final NoteFolder? folder;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onDelete;
  final bool compactGrid;

  const NoteCard({
    super.key,
    required this.note,
    this.folder,
    required this.onTap,
    required this.onTogglePin,
    required this.onDelete,
    this.compactGrid = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final mutedText = isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted;
    final visual = NoteFormattingHelper.typeVisual(note.noteType, primaryColor);
    final preview = NoteFormattingHelper.stripMarkdown(note.content);
    final stats = NoteFormattingHelper.computeStats(note.content);

    return Padding(
      padding: EdgeInsets.only(bottom: compactGrid ? 0 : 12),
      child: CalmCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        borderColor: note.isPinned
            ? visual.accent.withValues(alpha: 0.45)
            : null,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Type color accent spine
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: visual.accent,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(16),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 13, 10, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top row: NoteType badge + Pin + Date + Overflow menu
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: visual.accent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(visual.icon, size: 11, color: visual.accent),
                                        if (!compactGrid) ...[
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              visual.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: visual.accent,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                if (note.isPinned) ...[
                                  const SizedBox(width: 5),
                                  Icon(Icons.push_pin_rounded, size: 13, color: visual.accent),
                                ],
                              ],
                            ),
                          ),
                          Text(
                            DateFormat('MMM d').format(note.updatedAt),
                            style: TextStyle(fontSize: 10.5, color: mutedText),
                          ),
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: PopupMenuButton<String>(
                              padding: EdgeInsets.zero,
                              icon: Icon(Icons.more_vert, size: 16, color: mutedText),
                              onSelected: (val) {
                                if (val == 'pin') onTogglePin();
                                if (val == 'delete') onDelete();
                              },
                              itemBuilder: (ctx) => [
                                PopupMenuItem(
                                  value: 'pin',
                                  child: Text(
                                    note.isPinned ? 'Unpin Note' : 'Pin Note',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text(
                                    'Delete Note',
                                    style: TextStyle(fontSize: 12, color: Colors.red),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Title
                      Text(
                        note.title.trim().isEmpty ? 'Untitled Note' : note.title,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          height: 1.25,
                        ),
                        maxLines: compactGrid ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (preview.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          preview,
                          maxLines: compactGrid ? 3 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: mutedText,
                            height: 1.45,
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 5),
                        Text(
                          'Empty note — tap to start writing',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: mutedText.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),

                      // Metadata & Linked Entities Row
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (folder != null) ...[
                            Builder(
                              builder: (_) {
                                final fColor = NoteFormattingHelper.parseHexColor(
                                  folder!.colorHex,
                                  primaryColor,
                                );
                                return _metaPill(
                                  icon: Icons.folder_outlined,
                                  label: folder!.name,
                                  color: fColor,
                                  bgColor: fColor.withValues(alpha: 0.13),
                                );
                              },
                            ),
                          ],
                          if (stats.readingMinutes > 0)
                            _metaPill(
                              icon: Icons.schedule_rounded,
                              label: '${stats.readingMinutes}m read',
                              color: mutedText,
                              bgColor: isDark
                                  ? CalmColors.darkSurfaceInset
                                  : CalmColors.lightSurfaceInset,
                            ),
                          if (stats.totalCheckboxes > 0)
                            _metaPill(
                              icon: Icons.check_box_outlined,
                              label: '${stats.checkedCheckboxes}/${stats.totalCheckboxes}',
                              color: stats.checkedCheckboxes == stats.totalCheckboxes
                                  ? CalmColors.success
                                  : primaryColor,
                              bgColor: (stats.checkedCheckboxes == stats.totalCheckboxes
                                      ? CalmColors.success
                                      : primaryColor)
                                  .withValues(alpha: 0.12),
                            ),
                          if (note.backlinkNoteIds.isNotEmpty)
                            _metaPill(
                              icon: Icons.link_rounded,
                              label: '${note.backlinkNoteIds.length} links',
                              color: const Color(0xFF4C9A9A),
                              bgColor: const Color(0xFF4C9A9A).withValues(alpha: 0.12),
                            ),
                          if (note.connectedTaskIds.isNotEmpty)
                            _metaPill(
                              icon: Icons.check_circle_outline,
                              label: '${note.connectedTaskIds.length} tasks',
                              color: Colors.blueGrey,
                              bgColor: Colors.blueGrey.withValues(alpha: 0.12),
                            ),
                          if (note.connectedGoalIds.isNotEmpty)
                            _metaPill(
                              icon: Icons.flag_outlined,
                              label: '${note.connectedGoalIds.length} goals',
                              color: primaryColor,
                              bgColor: primaryColor.withValues(alpha: 0.12),
                            ),
                          if (note.connectedHabitIds.isNotEmpty)
                            _metaPill(
                              icon: Icons.repeat_rounded,
                              label: '${note.connectedHabitIds.length} habits',
                              color: const Color(0xFF9C8CE0),
                              bgColor: const Color(0xFF9C8CE0).withValues(alpha: 0.12),
                            ),
                          ...note.tags.take(compactGrid ? 2 : 3).map(
                                (t) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? CalmColors.darkSurfaceInset
                                        : CalmColors.lightSurfaceInset,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '#$t',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: mutedText,
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metaPill({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10.5, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
