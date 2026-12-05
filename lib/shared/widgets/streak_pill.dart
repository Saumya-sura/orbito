import 'package:flutter/material.dart';
import '../../core/theme/color_palette.dart';

class StreakPill extends StatelessWidget {
  final int streakDays;
  final int? bestStreakDays;

  const StreakPill({
    super.key,
    required this.streakDays,
    this.bestStreakDays,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final isActive = streakDays > 0;
    final pillColor = isActive ? primaryColor : Colors.grey;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: isActive
            ? (isDark ? CalmColors.darkPrimaryTint : CalmColors.lightPrimaryTint)
            : (isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: pillColor.withValues(alpha: isActive ? 0.35 : 0.2),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isActive ? Icons.local_fire_department_rounded : Icons.bolt_outlined,
            size: 13,
            color: isActive ? const Color(0xFFD4882A) : Colors.grey,
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              bestStreakDays != null && bestStreakDays! > streakDays
                  ? '${streakDays}d • Best ${bestStreakDays}d'
                  : '${streakDays}d',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isActive ? pillColor : Colors.grey,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
