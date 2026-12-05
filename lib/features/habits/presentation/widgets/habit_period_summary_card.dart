import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/streak_pill.dart';
import '../../domain/models/habit.dart';
import '../../domain/models/habit_completion.dart';
import '../../domain/services/streak_calculator.dart';

class HabitPeriodSummaryCard extends StatefulWidget {
  final List<Habit> habits;
  final List<HabitCompletion> allCompletions;

  const HabitPeriodSummaryCard({
    super.key,
    required this.habits,
    required this.allCompletions,
  });

  @override
  State<HabitPeriodSummaryCard> createState() => _HabitPeriodSummaryCardState();
}

class _HabitPeriodSummaryCardState extends State<HabitPeriodSummaryCard> {
  bool _isMonthly = false;
  int _periodOffset = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    final summary = StreakCalculator.computePeriodSummary(
      habits: widget.habits,
      allCompletions: widget.allCompletions,
      isMonthly: _isMonthly,
      periodOffset: _periodOffset,
    );

    final topHabit = summary.topStreakHabit;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Mode Switcher + Period Navigator
        CalmCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment<bool>(
                          value: false,
                          icon: Icon(Icons.view_week_outlined, size: 15),
                          label: Text('Weekly', style: TextStyle(fontSize: 12)),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          icon: Icon(Icons.calendar_month_outlined, size: 15),
                          label: Text('Monthly', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                      selected: {_isMonthly},
                      onSelectionChanged: (sel) {
                        setState(() {
                          _isMonthly = sel.first;
                          _periodOffset = 0;
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    tooltip: _isMonthly ? 'Previous Month' : 'Previous Week',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _periodOffset--),
                  ),
                  Expanded(
                    child: Text(
                      summary.periodLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    tooltip: _isMonthly ? 'Next Month' : 'Next Week',
                    visualDensity: VisualDensity.compact,
                    onPressed: _periodOffset < 0
                        ? () => setState(() => _periodOffset++)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 3 KPI Summary Tiles
              Row(
                children: [
                  _SummaryMetricBox(
                    label: 'CONSISTENCY',
                    value: '${summary.overallRate.toStringAsFixed(0)}%',
                    color: primaryColor,
                  ),
                  const SizedBox(width: 8),
                  _SummaryMetricBox(
                    label: 'CHECK-INS',
                    value: '${summary.totalCompletions}/${summary.totalScheduled}',
                    color: primaryColor,
                  ),
                  const SizedBox(width: 8),
                  _SummaryMetricBox(
                    label: 'PERFECT DAYS',
                    value: '${summary.perfectDaysCount}',
                    color: const Color(0xFFD4882A),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Top Streak Habit Highlight
        if (topHabit != null) ...[
          CalmCard(
            padding: const EdgeInsets.all(14),
            backgroundColor: isDark
                ? const Color(0xFF19201B)
                : const Color(0xFFF3F6F2),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4882A).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    color: Color(0xFFD4882A),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isMonthly
                            ? 'TOP MONTHLY STREAK CHAMPION'
                            : 'TOP WEEKLY STREAK CHAMPION',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Color(0xFFD4882A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        topHabit.habit.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Peak ${topHabit.longestStreakInPeriod}d streak in period • ${topHabit.completedDays}/${topHabit.scheduledDays} days (${topHabit.completionRate.toStringAsFixed(0)}%)',
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                StreakPill(streakDays: topHabit.currentStreak),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Streak & Consistency Leaderboard across all habits
        CalmCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _isMonthly
                          ? 'MONTHLY STREAK LEADERBOARD'
                          : 'WEEKLY STREAK LEADERBOARD',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${summary.leaderboard.length} habits',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (summary.leaderboard.isEmpty)
                const Text(
                  'Create active habits to track weekly and monthly streak rankings.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                )
              else
                ...summary.leaderboard.asMap().entries.map((mapEntry) {
                  final rank = mapEntry.key + 1;
                  final item = mapEntry.value;
                  final ratio = (item.completionRate / 100).clamp(0.0, 1.0);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: rank == 1
                                    ? const Color(0xFFD4882A).withValues(alpha: 0.18)
                                    : (isDark
                                        ? CalmColors.darkSurfaceInset
                                        : CalmColors.lightSurfaceInset),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '#$rank',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: rank == 1
                                      ? const Color(0xFFD4882A)
                                      : Colors.grey,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item.habit.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Peak ${item.longestStreakInPeriod}d',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: primaryColor,
                              ),
                            ),
                            const SizedBox(width: 6),
                            StreakPill(streakDays: item.currentStreak),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 5,
                            backgroundColor: isDark
                                ? CalmColors.darkSurfaceInset
                                : CalmColors.lightSurfaceInset,
                            valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${item.completedDays} of ${item.scheduledDays} scheduled days (${item.completionRate.toStringAsFixed(0)}%) • All-time best: ${item.overallLongestStreak}d',
                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryMetricBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryMetricBox({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                letterSpacing: 0.7,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
