import 'package:flutter/material.dart';
import '../../core/theme/color_palette.dart';
import '../models/common_enums.dart';

class PriorityChip extends StatelessWidget {
  final Priority priority;

  const PriorityChip({super.key, required this.priority});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;

    switch (priority) {
      case Priority.urgent:
        bg = CalmColors.priorityUrgent.withValues(alpha: 0.12);
        fg = CalmColors.priorityUrgent;
        break;
      case Priority.high:
        bg = CalmColors.priorityHigh.withValues(alpha: 0.12);
        fg = CalmColors.priorityHigh;
        break;
      case Priority.medium:
        bg = CalmColors.priorityMedium.withValues(alpha: 0.12);
        fg = CalmColors.priorityMedium;
        break;
      case Priority.low:
        bg = CalmColors.priorityLow.withValues(alpha: 0.12);
        fg = CalmColors.priorityLow;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        priority.displayName,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    );
  }
}
