import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';

/// Shared palette tokens and compact pills for all 7 Progress Tracker cards.
class ProgressChartColors {
  static Color focusAccent(BuildContext context, bool isDark) =>
      Theme.of(context).colorScheme.primary;

  static Color habitsAccent(bool isDark) =>
      isDark ? const Color(0xFF34D399) : const Color(0xFF1F7A5A);

  static Color tasksAccent(bool isDark) =>
      isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);

  static Color morningAccent(bool isDark) =>
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);

  static Color afternoonAccent(bool isDark) =>
      isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);

  static Color eveningAccent(bool isDark) =>
      isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);

  static Color nightAccent(bool isDark) =>
      isDark ? const Color(0xFFC084FC) : const Color(0xFF7E22CE);

  static Color muted(bool isDark) =>
      isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted;
}

class ProgressLegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final bool dashed;

  const ProgressLegendDot({
    super.key,
    required this.color,
    required this.label,
    this.dashed = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: dashed ? 12 : 9,
          height: dashed ? 3 : 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(dashed ? 2 : 99),
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: ProgressChartColors.muted(isDark),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class ProgressChipButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  const ProgressChipButton({
    super.key,
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withValues(alpha: isDark ? 0.20 : 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? accentColor.withValues(alpha: 0.72)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.12)),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? (isDark ? Colors.white : accentColor)
                : ProgressChartColors.muted(isDark),
          ),
        ),
      ),
    );
  }
}
