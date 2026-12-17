import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/progress_snapshot.dart';
import 'progress_chart_theme.dart';

/// #2 365-Day "Year in Pixels" + Copyable Milestone Snapshot Card.
class YearInPixelsCard extends StatefulWidget {
  final ProgressSnapshot snapshot;

  const YearInPixelsCard({super.key, required this.snapshot});

  @override
  State<YearInPixelsCard> createState() => _YearInPixelsCardState();
}

class _YearInPixelsCardState extends State<YearInPixelsCard> {
  YearPixelDay? _selectedPixel;

  @override
  Widget build(BuildContext context) {
    final pixels = widget.snapshot.yearPixels365;
    if (pixels.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final focusColor = ProgressChartColors.focusAccent(context, isDark);
    final goodColor = ProgressChartColors.habitsAccent(isDark);
    final muted = ProgressChartColors.muted(isDark);

    final activeDays = pixels.where((p) => p.intensity > 0 && !p.isVacation).length;
    final vacationDays = pixels.where((p) => p.isVacation).length;
    final totalFocusHours =
        (pixels.fold<int>(0, (s, p) => s + p.focusMinutes) / 60.0).toStringAsFixed(1);
    final totalTasks = pixels.fold<int>(0, (s, p) => s + p.tasksDone);

    // Organize 365 days into weekly columns of 7 rows each
    final weeks = <List<YearPixelDay>>[];
    for (int i = 0; i < pixels.length; i += 7) {
      weeks.add(pixels.sublist(i, math.min(i + 7, pixels.length)));
    }

    Color cellColor(YearPixelDay d) {
      if (d.isVacation) return const Color(0xFF38BDF8).withValues(alpha: 0.72);
      switch (d.intensity) {
        case 4:
          return goodColor;
        case 3:
          return goodColor.withValues(alpha: 0.75);
        case 2:
          return goodColor.withValues(alpha: 0.45);
        case 1:
          return goodColor.withValues(alpha: 0.22);
        default:
          return isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.06);
      }
    }

    return CalmCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YEAR IN PIXELS (365D)',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: goodColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$activeDays active days • ${totalFocusHours}h Focus • $totalTasks tasks${vacationDays > 0 ? ' • ${vacationDays}d shielded' : ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onPressed: () async {
                  final text = 'Orbito 365D Snapshot:\n'
                      '- Active Momentum Days: $activeDays / ${pixels.length}\n'
                      '- Deep Focus Logged: ${totalFocusHours}h\n'
                      '- Tasks Completed: $totalTasks\n'
                      '- Orbit Rings Streak: ${widget.snapshot.orbitRingsStreak}d (${widget.snapshot.closedDaysThisWeek}/7 this week)\n'
                      '- Momentum Score: ${widget.snapshot.currentMomentumScore}/100 | Life Balance: ${widget.snapshot.balanceScore}%';
                  await Clipboard.setData(ClipboardData(text: text));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('365D Milestone Snapshot copied to clipboard!'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                icon: Icon(Icons.copy_all_outlined, size: 14, color: focusColor),
                label: const Text('Copy Snapshot', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: weeks.map((weekCol) {
                return Padding(
                  padding: const EdgeInsets.only(right: 2.5),
                  child: Column(
                    children: weekCol.map((day) {
                      final isSel = _selectedPixel?.dateKey == day.dateKey;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedPixel = day),
                        child: Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsets.only(bottom: 2.5),
                          decoration: BoxDecoration(
                            color: cellColor(day),
                            borderRadius: BorderRadius.circular(2.2),
                            border: isSel ? Border.all(color: Colors.white, width: 1.2) : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  _selectedPixel == null
                      ? 'Tap any pixel square to inspect Focus & Tasks on that date'
                      : (_selectedPixel!.isVacation
                          ? '${_selectedPixel!.dateKey} • Pause / Vacation Streak Shield Active'
                          : '${_selectedPixel!.dateKey} • ${_selectedPixel!.focusMinutes}m Focus • ${_selectedPixel!.tasksDone} tasks • ${_selectedPixel!.habitRatePercent}% habits'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: muted),
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Less ', style: TextStyle(fontSize: 9.5, color: muted)),
                  for (final lv in [0, 1, 2, 3, 4])
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 2),
                      decoration: BoxDecoration(
                        color: lv == 0
                            ? (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.06))
                            : goodColor.withValues(alpha: [0.0, 0.22, 0.45, 0.75, 1.0][lv]),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  Text(' More', style: TextStyle(fontSize: 9.5, color: muted)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
