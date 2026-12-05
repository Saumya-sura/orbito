import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/note.dart';

class NoteCard extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onDelete;

  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    required this.onTogglePin,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    // Snippet preview
    final preview = note.content.replaceAll('\n', ' ').trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CalmCard(
        padding: const EdgeInsets.all(16),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (note.isPinned) ...[
                  Icon(Icons.push_pin, size: 14, color: primaryColor),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    note.title,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  DateFormat('MMM d').format(note.updatedAt),
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 16),
                  onSelected: (val) {
                    if (val == 'pin') onTogglePin();
                    if (val == 'delete') onDelete();
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(value: 'pin', child: Text(note.isPinned ? 'Unpin Note' : 'Pin Note', style: const TextStyle(fontSize: 12))),
                    const PopupMenuItem(value: 'delete', child: Text('Delete Note', style: TextStyle(fontSize: 12, color: Colors.red))),
                  ],
                ),
              ],
            ),
            if (preview.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                preview,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Colors.grey, height: 1.4),
              ),
            ],
            const SizedBox(height: 10),

            // Connected Pills (Tasks, Goals, Habits)
            Row(
              children: [
                if (note.connectedTaskIds.isNotEmpty) ...[
                  _connectionBadge(Icons.check_circle_outline, '${note.connectedTaskIds.length} tasks', Colors.blueGrey),
                  const SizedBox(width: 6),
                ],
                if (note.connectedGoalIds.isNotEmpty) ...[
                  _connectionBadge(Icons.flag_outlined, '${note.connectedGoalIds.length} goals', primaryColor),
                  const SizedBox(width: 6),
                ],
                if (note.tags.isNotEmpty)
                  ...note.tags.take(2).map((t) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text('#$t', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                        ),
                      )),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _connectionBadge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
