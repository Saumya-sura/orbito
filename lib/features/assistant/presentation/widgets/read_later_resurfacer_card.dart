import 'package:flutter/material.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/shared/widgets/calm_card.dart';
import 'package:orbito/features/assistant/domain/services/assistant_intelligence_engine.dart';

class ReadLaterResurfacerCard extends StatelessWidget {
  final List<StaleReadLaterItem> items;
  final Function(StaleReadLaterItem item) onScheduleForSunday;
  final Function(StaleReadLaterItem item) onArchive;

  const ReadLaterResurfacerCard({
    super.key,
    required this.items,
    required this.onScheduleForSunday,
    required this.onArchive,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: CalmCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.bookmark_border, color: primaryColor, size: 18),
                    const SizedBox(width: 8),
                    const Text('READ-LATER RESURFACER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                  ],
                ),
                Text('${items.length} unread links', style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'These saved links have sat unread for over a week. Schedule 25 minutes or keep your workspace clean.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            ...items.take(2).map((item) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.note.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          Text('Saved ${item.daysStale} days ago', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.calendar_today, size: 16),
                      tooltip: 'Schedule on Sunday',
                      onPressed: () => onScheduleForSunday(item),
                    ),
                    IconButton(
                      icon: const Icon(Icons.archive_outlined, size: 16),
                      tooltip: 'Archive',
                      onPressed: () => onArchive(item),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
