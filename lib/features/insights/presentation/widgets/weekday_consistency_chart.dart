import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';

class WeekdayConsistencyChart extends StatelessWidget {
  final Map<int, double> rates;

  const WeekdayConsistencyChart({super.key, required this.rates});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    final weekdayLabels = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };

    final barGroups = <BarChartGroupData>[];
    for (int d = 1; d <= 7; d++) {
      final rate = rates[d] ?? 0.0;
      final isWeekend = d >= 6;
      final barColor = isWeekend && rate < 50
          ? Colors.amber.withValues(alpha: 0.8)
          : primaryColor;

      barGroups.add(
        BarChartGroupData(
          x: d,
          barRods: [
            BarChartRodData(
              toY: rate,
              color: barColor,
              width: 16,
              borderRadius: BorderRadius.circular(4),
              backDrawRodData: BackgroundBarChartRodData(
                show: true,
                toY: 100,
                color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
              ),
            ),
          ],
        ),
      );
    }

    return CalmCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'HABIT CONSISTENCY BY WEEKDAY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '14-Day Baseline',
                style: TextStyle(fontSize: 11, color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 140,
            child: RepaintBoundary(
              child: BarChart(
              BarChartData(
                maxY: 100,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final day = weekdayLabels[group.x] ?? '';
                      return BarTooltipItem(
                        '$day: ${rod.toY.toInt()}%',
                        TextStyle(fontWeight: FontWeight.bold, color: primaryColor),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (val, _) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            weekdayLabels[val.toInt()] ?? '',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: barGroups,
              ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
