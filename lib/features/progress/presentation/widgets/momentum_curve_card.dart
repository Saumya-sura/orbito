import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/progress_snapshot.dart';
import 'progress_chart_theme.dart';

enum _MomentumMetric { momentum, focus, habits, tasks }

/// Concept #1: Unified Momentum Curve (7D / 30D / 90D multi-metric area + baseline).
class MomentumCurveCard extends StatefulWidget {
  final ProgressSnapshot snapshot;

  const MomentumCurveCard({super.key, required this.snapshot});

  @override
  State<MomentumCurveCard> createState() => _MomentumCurveCardState();
}

class _MomentumCurveCardState extends State<MomentumCurveCard> {
  int _rangeDays = 30;
  _MomentumMetric _metric = _MomentumMetric.momentum;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = ProgressChartColors.muted(isDark);
    final points = widget.snapshot.momentumForRange(_rangeDays);

    Color seriesColor;
    String unitSuffix;
    double maxY;
    double Function(MomentumPoint) extractor;

    switch (_metric) {
      case _MomentumMetric.momentum:
        seriesColor = ProgressChartColors.focusAccent(context, isDark);
        unitSuffix = '/100';
        maxY = 100;
        extractor = (p) => p.momentumScore.toDouble();
        break;
      case _MomentumMetric.focus:
        seriesColor = ProgressChartColors.tasksAccent(isDark);
        unitSuffix = 'm';
        final peakFocus = points.fold<int>(
          60,
          (m, e) => e.focusMinutes > m ? e.focusMinutes : m,
        );
        maxY = ((peakFocus / 30).ceil() * 30).toDouble().clamp(60, 480);
        extractor = (p) => p.focusMinutes.toDouble();
        break;
      case _MomentumMetric.habits:
        seriesColor = ProgressChartColors.habitsAccent(isDark);
        unitSuffix = '%';
        maxY = 100;
        extractor = (p) => p.habitRatePercent.toDouble();
        break;
      case _MomentumMetric.tasks:
        seriesColor = ProgressChartColors.morningAccent(isDark);
        unitSuffix = ' tasks';
        final peakTasks = points.fold<int>(
          5,
          (m, e) => e.tasksDone > m ? e.tasksDone : m,
        );
        maxY = (peakTasks + 2).toDouble().clamp(6, 40);
        extractor = (p) => p.tasksDone.toDouble();
        break;
    }

    final spots = List<FlSpot>.generate(
      points.length,
      (i) => FlSpot(i.toDouble(), extractor(points[i])),
    );

    final latestVal = points.isEmpty ? 0 : extractor(points.last).round();
    final avgVal = points.isEmpty
        ? 0.0
        : points.map(extractor).reduce((a, b) => a + b) / points.length;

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
                      'MOMENTUM CURVE (${_rangeDays}D)',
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
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '$latestVal$unitSuffix',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: seriesColor,
                          ),
                        ),
                        Text(
                          'avg ${avgVal.round()}$unitSuffix • ${widget.snapshot.momentumDeltaPercent >= 0 ? '+' : ''}${widget.snapshot.momentumDeltaPercent}% vs last wk',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [7, 30, 90].map((d) {
                  final sel = _rangeDays == d;
                  return Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: InkWell(
                      onTap: () => setState(() => _rangeDays = d),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: sel
                              ? seriesColor.withValues(alpha: 0.18)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: sel
                                ? seriesColor.withValues(alpha: 0.6)
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : Colors.black.withValues(alpha: 0.12)),
                          ),
                        ),
                        child: Text(
                          '${d}D',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: sel ? seriesColor : muted,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 155,
            child: RepaintBoundary(
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: maxY,
                  minX: 0,
                  maxX: (points.length - 1).toDouble().clamp(1.0, 100.0).toDouble(),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxY / 4,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: (isDark ? Colors.white : Colors.black)
                          .withValues(alpha: 0.08),
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      HorizontalLine(
                        y: avgVal,
                        color: muted.withValues(alpha: 0.65),
                        strokeWidth: 1.3,
                        dashArray: [5, 4],
                      ),
                    ],
                  ),
                  borderData: FlBorderData(show: false),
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
                        reservedSize: 30,
                        interval: maxY / 2,
                        getTitlesWidget: (v, _) => Text(
                          v.toInt().toString(),
                          style: TextStyle(fontSize: 9.5, color: muted),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: (_rangeDays / 3).clamp(1, 40),
                        getTitlesWidget: (val, _) {
                          final idx = val.round();
                          if (idx < 0 || idx >= points.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              points[idx].shortLabel,
                              style: TextStyle(fontSize: 9.5, color: muted),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => isDark
                          ? CalmColors.darkSurface
                          : CalmColors.lightSurface,
                      getTooltipItems: (touchedSpots) => touchedSpots.map((s) {
                        final idx = s.x.round().clamp(0, points.length - 1);
                        return LineTooltipItem(
                          '${points[idx].shortLabel}\n${s.y.round()}$unitSuffix',
                          TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: seriesColor,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      curveSmoothness: 0.28,
                      color: seriesColor,
                      barWidth: 2.6,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: _rangeDays <= 7,
                        getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                          radius: 3.2,
                          color: seriesColor,
                          strokeWidth: 1.5,
                          strokeColor: Theme.of(context).scaffoldBackgroundColor,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            seriesColor.withValues(alpha: 0.28),
                            seriesColor.withValues(alpha: 0.01),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ProgressChipButton(
                label: 'Momentum',
                selected: _metric == _MomentumMetric.momentum,
                accentColor: ProgressChartColors.focusAccent(context, isDark),
                onTap: () => setState(() => _metric = _MomentumMetric.momentum),
              ),
              ProgressChipButton(
                label: 'Focus Mins',
                selected: _metric == _MomentumMetric.focus,
                accentColor: ProgressChartColors.tasksAccent(isDark),
                onTap: () => setState(() => _metric = _MomentumMetric.focus),
              ),
              ProgressChipButton(
                label: 'Habits %',
                selected: _metric == _MomentumMetric.habits,
                accentColor: ProgressChartColors.habitsAccent(isDark),
                onTap: () => setState(() => _metric = _MomentumMetric.habits),
              ),
              ProgressChipButton(
                label: 'Tasks Done',
                selected: _metric == _MomentumMetric.tasks,
                accentColor: ProgressChartColors.morningAccent(isDark),
                onTap: () => setState(() => _metric = _MomentumMetric.tasks),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
