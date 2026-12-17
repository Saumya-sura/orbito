import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/progress_snapshot.dart';
import 'progress_chart_theme.dart';

/// Concept #5: 14-Day Day-Flow Energy Stacked Chart (Morning / Afternoon / Evening / Night).
class DayFlowEnergyCard extends StatefulWidget {
  final ProgressSnapshot snapshot;

  const DayFlowEnergyCard({super.key, required this.snapshot});

  @override
  State<DayFlowEnergyCard> createState() => _DayFlowEnergyCardState();
}

class _DayFlowEnergyCardState extends State<DayFlowEnergyCard> {
  bool _showFocus = true;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = ProgressChartColors.muted(isDark);
    final morningC = ProgressChartColors.morningAccent(isDark);
    final afternoonC = ProgressChartColors.afternoonAccent(isDark);
    final eveningC = ProgressChartColors.eveningAccent(isDark);
    final nightC = ProgressChartColors.nightAccent(isDark);

    final days = widget.snapshot.dayFlow14d;
    final shares = _showFocus
        ? widget.snapshot.dayFlowFocusShares
        : widget.snapshot.dayFlowTaskShares;
    final peakPart = _showFocus
        ? widget.snapshot.peakFocusWindow
        : widget.snapshot.peakTaskWindow;
    final peakPct = shares[peakPart] ?? 0;

    int maxTotal = _showFocus ? 60 : 5;
    for (final d in days) {
      final total = _showFocus ? d.totalFocus() : d.totalTasks();
      maxTotal = math.max(maxTotal, total);
    }
    final chartMaxY = _showFocus
        ? ((maxTotal / 30).ceil() * 30).toDouble().clamp(60.0, 480.0)
        : (maxTotal + 2).toDouble().clamp(6.0, 40.0);

    final barGroups = List<BarChartGroupData>.generate(days.length, (i) {
      final d = days[i];
      final map = _showFocus ? d.focusMinutesByPart : d.tasksDoneByPart;
      final m = (map[DayPart.morning] ?? 0).toDouble();
      final a = (map[DayPart.afternoon] ?? 0).toDouble();
      final e = (map[DayPart.evening] ?? 0).toDouble();
      final n = (map[DayPart.night] ?? 0).toDouble();
      final sum = m + a + e + n;

      return BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: sum,
            width: 10,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
            rodStackItems: [
              BarChartRodStackItem(0, m, morningC),
              BarChartRodStackItem(m, m + a, afternoonC),
              BarChartRodStackItem(m + a, m + a + e, eveningC),
              BarChartRodStackItem(m + a + e, sum, nightC),
            ],
          ),
        ],
      );
    });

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
                      'DAY-FLOW ENERGY STREAM (14D)',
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
                    Text(
                      'Peak Window: ${peakPart.displayName} ($peakPct%)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: morningC,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ProgressChipButton(
                    label: 'Focus',
                    selected: _showFocus,
                    accentColor: afternoonC,
                    onTap: () => setState(() => _showFocus = true),
                  ),
                  const SizedBox(width: 5),
                  ProgressChipButton(
                    label: 'Tasks',
                    selected: !_showFocus,
                    accentColor: eveningC,
                    onTap: () => setState(() => _showFocus = false),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 145,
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
                      getTooltipItem: (group, _, rod, _) {
                        final item = days[group.x];
                        final unit = _showFocus ? 'm' : ' tasks';
                        return BarTooltipItem(
                          '${item.shortLabel}: ${rod.toY.round()}$unit',
                          TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: morningC,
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
                        reservedSize: 32,
                        interval: chartMaxY / 2,
                        getTitlesWidget: (v, _) => Text(
                          _showFocus ? '${v.toInt()}m' : v.toInt().toString(),
                          style: TextStyle(fontSize: 9.5, color: muted),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx != 0 && idx != 6 && idx != 13) {
                            return const SizedBox.shrink();
                          }
                          if (idx < 0 || idx >= days.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              days[idx].shortLabel,
                              style: TextStyle(fontSize: 9.5, color: muted),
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
                color: morningC,
                label: 'Morning (${shares[DayPart.morning] ?? 0}%)',
              ),
              ProgressLegendDot(
                color: afternoonC,
                label: 'Afternoon (${shares[DayPart.afternoon] ?? 0}%)',
              ),
              ProgressLegendDot(
                color: eveningC,
                label: 'Evening (${shares[DayPart.evening] ?? 0}%)',
              ),
              ProgressLegendDot(
                color: nightC,
                label: 'Night (${shares[DayPart.night] ?? 0}%)',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
