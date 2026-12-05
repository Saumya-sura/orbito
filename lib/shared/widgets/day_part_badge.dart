import 'package:flutter/material.dart';
import '../models/common_enums.dart';

extension DayPartUi on DayPart {
  IconData get icon {
    switch (this) {
      case DayPart.morning:
        return Icons.wb_sunny_rounded;
      case DayPart.afternoon:
        return Icons.light_mode_rounded;
      case DayPart.evening:
        return Icons.wb_twilight_rounded;
      case DayPart.night:
        return Icons.nights_stay_rounded;
      case DayPart.anytime:
        return Icons.all_inclusive_rounded;
    }
  }

  Color accentColor(bool isDark) {
    switch (this) {
      case DayPart.morning:
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      case DayPart.afternoon:
        return isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
      case DayPart.evening:
        return isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48);
      case DayPart.night:
        return isDark ? const Color(0xFFA78BFA) : const Color(0xFF6D28D9);
      case DayPart.anytime:
        return isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    }
  }
}

class DayPartBadge extends StatelessWidget {
  final DayPart dayPart;
  final bool compact;
  final bool showRange;

  const DayPartBadge({
    super.key,
    required this.dayPart,
    this.compact = false,
    this.showRange = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = dayPart.accentColor(isDark);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.11),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(dayPart.icon, size: compact ? 10 : 12, color: color),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              showRange
                  ? '${dayPart.displayName} (${dayPart.timeRangeLabel})'
                  : dayPart.displayName,
              style: TextStyle(
                fontSize: compact ? 9.5 : 11,
                fontWeight: FontWeight.w700,
                color: color,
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
