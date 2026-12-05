import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/habit.dart';
import '../../domain/models/habit_completion.dart';
import '../../domain/services/streak_calculator.dart';

class CalendarHabitHeatmap extends StatefulWidget {
  final List<Habit> habits;
  final List<HabitCompletion> allCompletions;

  const CalendarHabitHeatmap({
    super.key,
    required this.habits,
    required this.allCompletions,
  });

  @override
  State<CalendarHabitHeatmap> createState() => _CalendarHabitHeatmapState();
}

class _CalendarHabitHeatmapState extends State<CalendarHabitHeatmap> {
  late DateTime _displayedMonth;
  int? _selectedDay;
  String? _selectedHabitId;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month, 1);
    _selectedDay = now.day;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final now = DateTime.now();
    final isCurrentMonth =
        _displayedMonth.year == now.year && _displayedMonth.month == now.month;

    final filteredHabits = _selectedHabitId == null
        ? widget.habits
        : widget.habits.where((h) => h.id == _selectedHabitId).toList();

    final dayMap = StreakCalculator.getMonthlyCalendarHeatmap(
      habits: filteredHabits,
      allCompletions: widget.allCompletions,
      year: _displayedMonth.year,
      month: _displayedMonth.month,
    );

    final daysInMonth = DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    final firstWeekdayOffset = _displayedMonth.weekday - 1; // Mon=0 .. Sun=6
    final totalCells = firstWeekdayOffset + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    final selectedStatus = (_selectedDay != null && dayMap.containsKey(_selectedDay))
        ? dayMap[_selectedDay!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filter Chips (All Habits or Individual Habit)
        if (widget.habits.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All Habits', style: TextStyle(fontSize: 11)),
                    selected: _selectedHabitId == null,
                    onSelected: (_) => setState(() => _selectedHabitId = null),
                  ),
                ),
                ...widget.habits.where((h) => h.isActive).map((h) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(h.title, style: const TextStyle(fontSize: 11)),
                      selected: _selectedHabitId == h.id,
                      onSelected: (_) => setState(() => _selectedHabitId = h.id),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        CalmCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Month Header
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    tooltip: 'Previous Month',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      setState(() {
                        _displayedMonth = DateTime(
                          _displayedMonth.year,
                          _displayedMonth.month - 1,
                          1,
                        );
                        _selectedDay = 1;
                      });
                    },
                  ),
                  Expanded(
                    child: Text(
                      DateFormat('MMMM yyyy').format(_displayedMonth),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    tooltip: 'Next Month',
                    visualDensity: VisualDensity.compact,
                    onPressed: isCurrentMonth
                        ? null
                        : () {
                            setState(() {
                              _displayedMonth = DateTime(
                                _displayedMonth.year,
                                _displayedMonth.month + 1,
                                1,
                              );
                              _selectedDay = 1;
                            });
                          },
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Weekday Headers
              Row(
                children: const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                    .map(
                      (label) => Expanded(
                        child: Center(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),

              // Calendar Heatmap Grid
              for (int row = 0; row < rowCount; row++) ...[
                if (row > 0) const SizedBox(height: 6),
                Row(
                  children: [
                    for (int col = 0; col < 7; col++)
                      Expanded(
                        child: _buildCalendarCell(
                          cellIndex: row * 7 + col,
                          firstWeekdayOffset: firstWeekdayOffset,
                          daysInMonth: daysInMonth,
                          dayMap: dayMap,
                          isDark: isDark,
                          primaryColor: primaryColor,
                          today: now,
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),

              // Color Intensity Legend
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text('Less ', style: TextStyle(fontSize: 10, color: Colors.grey)),
                  _legendTile(
                    Colors.amber.withValues(alpha: 0.16),
                    Colors.amber.withValues(alpha: 0.45),
                  ),
                  const SizedBox(width: 4),
                  _legendTile(primaryColor.withValues(alpha: 0.25), primaryColor.withValues(alpha: 0.4)),
                  const SizedBox(width: 4),
                  _legendTile(primaryColor.withValues(alpha: 0.58), primaryColor.withValues(alpha: 0.7)),
                  const SizedBox(width: 4),
                  _legendTile(primaryColor, primaryColor),
                  const Text(' More', style: TextStyle(fontSize: 10, color: Colors.grey)),
                ],
              ),
            ],
          ),
        ),

        // Selected Day Breakdown
        if (selectedStatus != null) ...[
          const SizedBox(height: 12),
          CalmCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        DateFormat('EEEE, MMM d, yyyy').format(selectedStatus.date),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      selectedStatus.scheduledCount > 0
                          ? '${selectedStatus.completedCount}/${selectedStatus.scheduledCount} done'
                          : 'Rest day',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: selectedStatus.completedCount == selectedStatus.scheduledCount &&
                                selectedStatus.scheduledCount > 0
                            ? primaryColor
                            : Colors.grey,
                      ),
                    ),
                  ],
                ),
                if (selectedStatus.completedHabitTitles.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: selectedStatus.completedHabitTitles
                        .map(
                          (title) => Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: primaryColor.withValues(alpha: 0.14),
                            side: BorderSide.none,
                            avatar: Icon(Icons.check_circle, size: 14, color: primaryColor),
                            label: Text(title, style: const TextStyle(fontSize: 11)),
                          ),
                        )
                        .toList(),
                  ),
                ],
                if (selectedStatus.missedHabitTitles.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: selectedStatus.missedHabitTitles
                        .map(
                          (title) => Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.amber.withValues(alpha: 0.14),
                            side: BorderSide.none,
                            avatar: const Icon(Icons.radio_button_unchecked, size: 14, color: Colors.amber),
                            label: Text(title, style: const TextStyle(fontSize: 11)),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCalendarCell({
    required int cellIndex,
    required int firstWeekdayOffset,
    required int daysInMonth,
    required Map<int, CalendarDayStatus> dayMap,
    required bool isDark,
    required Color primaryColor,
    required DateTime today,
  }) {
    final dayNum = cellIndex - firstWeekdayOffset + 1;
    if (dayNum < 1 || dayNum > daysInMonth) {
      return const SizedBox(height: 38);
    }

    final status = dayMap[dayNum];
    final isSelected = _selectedDay == dayNum;
    final isToday = _displayedMonth.year == today.year &&
        _displayedMonth.month == today.month &&
        dayNum == today.day;

    Color bg = isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset;
    Color border = isDark ? CalmColors.darkBorder : CalmColors.lightBorder;
    Color textColor = isDark ? Colors.white70 : Colors.black87;

    if (status != null) {
      if (status.isFuture || status.scheduledCount == 0) {
        bg = Colors.transparent;
        textColor = Colors.grey;
      } else if (status.completedCount == 0) {
        bg = Colors.amber.withValues(alpha: 0.16);
        border = Colors.amber.withValues(alpha: 0.45);
      } else if (status.ratio >= 0.9) {
        bg = primaryColor;
        border = primaryColor;
        textColor = isDark ? Colors.black : Colors.white;
      } else if (status.ratio >= 0.5) {
        bg = primaryColor.withValues(alpha: 0.58);
        border = primaryColor.withValues(alpha: 0.75);
        textColor = isDark ? Colors.black : Colors.white;
      } else {
        bg = primaryColor.withValues(alpha: 0.25);
        border = primaryColor.withValues(alpha: 0.45);
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.5),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _selectedDay = dayNum),
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? (isDark ? Colors.white : Colors.black87)
                  : (isToday ? primaryColor : border),
              width: isSelected || isToday ? 1.6 : 0.8,
            ),
          ),
          child: Text(
            '$dayNum',
            style: TextStyle(
              fontSize: 12,
              fontWeight: isToday || isSelected ? FontWeight.w800 : FontWeight.w600,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _legendTile(Color bg, Color border) {
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: border, width: 0.8),
      ),
    );
  }
}
