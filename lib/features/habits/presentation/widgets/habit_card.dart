import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../../../shared/widgets/streak_pill.dart';
import '../cubit/habits_state.dart';

class HabitCard extends StatelessWidget {
  final HabitWithStats item;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  const HabitCard({
    super.key,
    required this.item,
    required this.onToggle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final habit = item.habit;
    final isDone = item.isCompletedToday;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CalmCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        onTap: onTap,
        child: Row(
          children: [
            // Checkbox
            GestureDetector(
              onTap: onToggle,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: isDone ? primaryColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: isDone ? primaryColor : (isDark ? CalmColors.darkBorder : CalmColors.lightBorder),
                    width: 1.5,
                  ),
                ),
                child: isDone
                    ? Icon(Icons.check, size: 16, color: isDark ? Colors.black : Colors.white)
                    : null,
              ),
            ),
            const SizedBox(width: 10),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    habit.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      decoration: isDone ? TextDecoration.lineThrough : null,
                      color: isDone ? Colors.grey : null,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          habit.category,
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.grey),
                        ),
                      ),
                      if (habit.dayPart != DayPart.anytime)
                        DayPartBadge(dayPart: habit.dayPart, compact: true),
                      Text(
                        '${habit.frequencyType.displayName} • ${item.completionRate.toStringAsFixed(0)}% (30d)',
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),

            // Streak Pill prominently in front of each daily habit
            StreakPill(
              streakDays: item.currentStreak,
              bestStreakDays: item.longestStreak,
            ),
          ],
        ),
      ),
    );
  }
}
