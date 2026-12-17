import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/progress_snapshot.dart';
import 'progress_chart_theme.dart';

/// Concept #3: Goal Pace & Milestone Burnup Chart (Ideal diagonal vs Actual line).
class GoalPaceBurnupCard extends StatefulWidget {
  final ProgressSnapshot snapshot;
  final VoidCallback? onOpenGoals;

  const GoalPaceBurnupCard({
    super.key,
    required this.snapshot,
    this.onOpenGoals,
  });

  @override
  State<GoalPaceBurnupCard> createState() => _GoalPaceBurnupCardState();
}

class _GoalPaceBurnupCardState extends State<GoalPaceBurnupCard> {
  int _selectedIdx = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = ProgressChartColors.muted(isDark);
    final goodColor = ProgressChartColors.habitsAccent(isDark);
    final warnColor = isDark ? Colors.amber : const Color(0xFFD97706);

    final goals = widget.snapshot.goalBurnups;
    if (goals.isEmpty) {
      return CalmCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GOAL PACE & BURNUP',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Create a Weekly, Monthly, or Sprint goal to see Ideal Pace vs. Actual Burnup.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            if (widget.onOpenGoals != null) ...[
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: widget.onOpenGoals,
                child: const Text('Add Goal', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ],
        ),
      );
    }

    final safeIdx = _selectedIdx.clamp(0, goals.length - 1);
    final g = goals[safeIdx];
    final lineColor = g.isAheadOrOnTrack ? goodColor : warnColor;
    final maxX = (g.actualSteps.length - 1).toDouble().clamp(1.0, 20.0).toDouble();

    final actualSpots = List<FlSpot>.generate(
      g.actualSteps.length,
      (i) => FlSpot(i.toDouble(), g.actualSteps[i]),
    );
    final idealSpots = [
      const FlSpot(0, 0),
      FlSpot(maxX, g.idealPercent.toDouble()),
    ];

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
                      'GOAL BURNUP • ${g.horizonLabel.toUpperCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      g.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: lineColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: lineColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  g.statusLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: lineColor,
                  ),
                ),
              ),
            ],
          ),
          if (goals.length > 1) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(goals.length, (idx) {
                  final item = goals[idx];
                  final shortTitle = item.title.length > 20
                      ? '${item.title.substring(0, 18)}..'
                      : item.title;
                  return Padding(
                    padding: EdgeInsets.only(right: idx < goals.length - 1 ? 6 : 0),
                    child: ProgressChipButton(
                      label: shortTitle,
                      selected: idx == safeIdx,
                      accentColor: item.isAheadOrOnTrack ? goodColor : warnColor,
                      onTap: () => setState(() => _selectedIdx = idx),
                    ),
                  );
                }),
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 145,
            child: RepaintBoundary(
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: maxX,
                  minY: 0,
                  maxY: 100,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 25,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: (isDark ? Colors.white : Colors.black)
                          .withValues(alpha: 0.08),
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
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
                        reservedSize: 32,
                        interval: 50,
                        getTitlesWidget: (v, _) => Text(
                          '${v.toInt()}%',
                          style: TextStyle(fontSize: 9.5, color: muted),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: maxX,
                        getTitlesWidget: (v, _) {
                          final text = v == 0 ? 'Start' : 'Today';
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              text,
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
                      getTooltipItems: (spots) => spots.map((s) {
                        final label = s.barIndex == 0 ? 'Ideal' : 'Actual';
                        return LineTooltipItem(
                          '$label: ${s.y.round()}%',
                          TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: s.barIndex == 0 ? muted : lineColor,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: idealSpots,
                      isCurved: false,
                      color: muted.withValues(alpha: 0.65),
                      barWidth: 1.8,
                      dashArray: [6, 4],
                      dotData: const FlDotData(show: false),
                    ),
                    LineChartBarData(
                      spots: actualSpots,
                      isCurved: false,
                      color: lineColor,
                      barWidth: 2.8,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (_, _, _, i) => FlDotCirclePainter(
                          radius: i == actualSpots.length - 1 ? 4.2 : 2.5,
                          color: lineColor,
                          strokeWidth: 1.4,
                          strokeColor: Theme.of(context).scaffoldBackgroundColor,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            lineColor.withValues(alpha: 0.25),
                            lineColor.withValues(alpha: 0.02),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              ProgressLegendDot(
                color: lineColor,
                label: 'Actual (${g.actualPercent}%)',
              ),
              ProgressLegendDot(
                color: muted,
                label: 'Ideal (${g.idealPercent}%)',
                dashed: true,
              ),
              if (g.milestoneMarkers.isNotEmpty)
                ProgressLegendDot(
                  color: Colors.amber,
                  label:
                      '${g.milestoneMarkers.where((m) => m.isCompleted).length}/${g.milestoneMarkers.length} Milestones',
                ),
            ],
          ),
        ],
      ),
    );
  }
}
