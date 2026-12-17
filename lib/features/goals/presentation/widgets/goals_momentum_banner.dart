import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../domain/models/goal.dart';
import '../../domain/services/goal_progress_linker.dart';

/// Shared hero momentum overview card for Weekly and Monthly goal views.
class GoalsMomentumBanner extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Goal> goals;
  final int daysRemainingInPeriod;
  final String periodUnitLabel;

  const GoalsMomentumBanner({
    super.key,
    required this.title,
    required this.subtitle,
    required this.goals,
    required this.daysRemainingInPeriod,
    required this.periodUnitLabel,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final mutedText = isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted;

    final totalGoals = goals.length;
    final summaries = goals
        .map((g) => GoalProgressLinker.computeExecutionSummaryFromStorage(g))
        .toList();
    final completedGoals = summaries
        .where((s) => s.goal.status == GoalStatus.completed || s.effectiveProgressPercent >= 100)
        .length;
    final totalMilestones = goals.fold<int>(0, (sum, g) => sum + g.milestones.length);
    final doneMilestones = goals.fold<int>(
      0,
      (sum, g) => sum + g.milestones.where((m) => m.isCompleted).length,
    );
    final avgProgress = totalGoals == 0
        ? 0
        : (summaries.fold<int>(0, (sum, s) => sum + s.effectiveProgressPercent) / totalGoals)
            .round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF141E18), Color(0xFF0E1411)]
              : const [Color(0xFFEDF3EE), Color(0xFFF6F5F0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: primaryColor.withValues(alpha: 0.26)),
      ),
      child: Row(
        children: [
          // Aggregate Progress Ring
          SizedBox(
            width: 58,
            height: 58,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: (avgProgress / 100).clamp(0.0, 1.0),
                  strokeWidth: 5,
                  backgroundColor: isDark
                      ? CalmColors.darkSurfaceInset
                      : Colors.white.withValues(alpha: 0.7),
                  valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                ),
                Text(
                  '$avgProgress%',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: primaryColor,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4A253).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$daysRemainingInPeriod ${daysRemainingInPeriod == 1 ? 'day' : 'days'} left in $periodUnitLabel',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFD4A253),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: mutedText),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _miniMetric(Icons.flag_rounded, '$completedGoals/$totalGoals goals', primaryColor),
                    if (totalMilestones > 0)
                      _miniMetric(
                        Icons.checklist_rounded,
                        '$doneMilestones/$totalMilestones steps',
                        CalmColors.success,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniMetric(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
        ),
      ],
    );
  }
}
