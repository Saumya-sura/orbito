import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../domain/models/habit.dart';
import '../../domain/models/habit_completion.dart';
import '../../domain/services/streak_calculator.dart';

class HabitHeatmap extends StatelessWidget {
  final Habit habit;
  final List<HabitCompletion> completions;
  final int days;
  final Function(String dateStr)? onDateTapped;

  const HabitHeatmap({
    super.key,
    required this.habit,
    required this.completions,
    this.days = 70, // 10 weeks
    this.onDateTapped,
  });

  @override
  Widget build(BuildContext context) {
    final heatmapData = StreakCalculator.getHeatmapData(
      habit: habit,
      completions: completions,
      days: days,
    );

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    final sortedEntries = heatmapData.entries.toList();
    final weekColumns = <List<MapEntry<String, int>>>[];
    for (int i = 0; i < sortedEntries.length; i += 7) {
      final end = (i + 7 <= sortedEntries.length) ? i + 7 : sortedEntries.length;
      weekColumns.add(sortedEntries.sublist(i, end));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'ACTIVITY HEATMAP',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1),
            ),
            Row(
              children: [
                _legendDot(Colors.transparent, isDark ? CalmColors.darkBorder : CalmColors.lightBorder, 'Off'),
                const SizedBox(width: 8),
                _legendDot(Colors.amber.withValues(alpha: 0.3), Colors.amber, 'Missed'),
                const SizedBox(width: 8),
                _legendDot(primaryColor, primaryColor, 'Done'),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int col = 0; col < weekColumns.length; col++) ...[
                if (col > 0) const SizedBox(width: 5),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int row = 0; row < weekColumns[col].length; row++) ...[
                      if (row > 0) const SizedBox(height: 5),
                      _buildCell(
                        entry: weekColumns[col][row],
                        isDark: isDark,
                        primaryColor: primaryColor,
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCell({
    required MapEntry<String, int> entry,
    required bool isDark,
    required Color primaryColor,
  }) {
    final dateStr = entry.key;
    final status = entry.value;

    Color bg = Colors.transparent;
    Color border = isDark ? CalmColors.darkBorder : CalmColors.lightBorder;

    if (status == 2) {
      bg = primaryColor;
      border = primaryColor;
    } else if (status == 1) {
      bg = Colors.amber.withValues(alpha: 0.15);
      border = Colors.amber.withValues(alpha: 0.4);
    }

    return Tooltip(
      message: '$dateStr: ${status == 2 ? "Completed" : (status == 1 ? "Missed" : "Not scheduled")}',
      child: InkWell(
        onTap: onDateTapped != null ? () => onDateTapped!(dateStr) : null,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: border, width: 1),
          ),
        ),
      ),
    );
  }

  Widget _legendDot(Color bg, Color border, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(2.5),
            border: Border.all(color: border, width: 0.8),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }
}
