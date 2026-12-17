import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/progress_snapshot.dart';
import 'progress_chart_theme.dart';

/// Concept #4: Planned vs. Completed Volume Chart (Estimate Reality Grouped Bars).
class PlannedVsCompletedCard extends StatelessWidget {
  final ProgressSnapshot snapshot;

  const PlannedVsCompletedCard({super.key, required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = ProgressChartColors.focusAccent(context, isDark);
    final muted = ProgressChartColors.muted(isDark);
    final days = snapshot.workloadWeek;

    int maxVal = 120;
    for (final d in days) {
      maxVal = math.max(maxVal, math.max(d.plannedMinutes, d.completedMinutes));
    }
    final chartMaxY = ((maxVal / 60).ceil() * 60).toDouble().clamp(120.0, 600.0);

    final barGroups = List<BarChartGroupData>.generate(days.length, (i) {
      final d = days[i];
      final doneColor = d.isOverloaded ? Colors.amber : primary;
      return BarChartGroupData(
        x: i,
        barsSpace: 4,
        barRods: [
          BarChartRodData(
            toY: d.plannedMinutes.toDouble(),
            width: 8,
            color: muted.withValues(alpha: isDark ? 0.30 : 0.24),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
          BarChartRodData(
            toY: d.completedMinutes.toDouble(),
            width: 8,
            color: doneColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ],
      );
    });

    final overloadDays = days.where((d) => d.isOverloaded).length;

    return CalmCard(
      padding: const EdgeInsets.all(16),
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
                      'PLANNED VS. COMPLETED VOLUME',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${snapshot.workloadRealityPercent}% Reality',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                        Text(
                          overloadDays > 0
                              ? '• $overloadDays heavy ${overloadDays == 1 ? 'day' : 'days'}'
                              : '• balanced load',
                          style: TextStyle(
                            fontSize: 11,
                            color: overloadDays > 0 ? Colors.amber : muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 150,
            child: RepaintBoundary(
              child: BarChart(
                BarChartData(
                  maxY: chartMaxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: chartMaxY / 3,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: (isDark ? Colors.white : Colors.black)
                          .withValues(alpha: 0.08),
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => isDark
                          ? CalmColors.darkSurface
                          : CalmColors.lightSurface,
                      getTooltipItem: (group, _, rod, rodIdx) {
                        final item = days[group.x];
                        final kind = rodIdx == 0 ? 'Planned' : 'Completed';
                        final extra = item.postponedCount > 0
                            ? ' (${item.postponedCount} deferred)'
                            : '';
                        return BarTooltipItem(
                          '${item.dayLabel} • $kind: ${rod.toY.round()}m$extra',
                          TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: rodIdx == 0 ? muted : primary,
                          ),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 34,
                        interval: chartMaxY / 2,
                        getTitlesWidget: (v, _) => Text(
                          '${v.toInt()}m',
                          style: TextStyle(fontSize: 9.5, color: muted),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= days.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              days[idx].dayLabel,
                              style: TextStyle(fontSize: 10, color: muted),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: barGroups,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              ProgressLegendDot(
                color: muted.withValues(alpha: 0.45),
                label: 'Planned',
              ),
              ProgressLegendDot(color: primary, label: 'Completed'),
              const ProgressLegendDot(
                color: Colors.amber,
                label: 'Overloaded / Deferred',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
