import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../planner/domain/models/task_item.dart';
import '../../domain/models/focus_session.dart';
import '../../domain/services/focus_gamification_engine.dart';

class FocusTaskPeriodSummaryCard extends StatefulWidget {
  final List<FocusSession> sessions;
  final List<TaskItem> tasks;
  final DateTime? initialDate;

  const FocusTaskPeriodSummaryCard({
    super.key,
    required this.sessions,
    required this.tasks,
    this.initialDate,
  });

  @override
  State<FocusTaskPeriodSummaryCard> createState() =>
      _FocusTaskPeriodSummaryCardState();
}

class _FocusTaskPeriodSummaryCardState
    extends State<FocusTaskPeriodSummaryCard> {
  bool _isWeekly = true;
  int _periodOffset = 0;
  int _heatmapMonthOffset = 0;
  int? _selectedHeatmapDay;

  DateTime get _refDate => widget.initialDate ?? DateTime.now();

  String _formatMins(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final secondaryText =
        isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted;

    final summary = FocusAnalyticsEngine.computePeriodSummary(
      sessions: widget.sessions,
      tasks: widget.tasks,
      isWeekly: _isWeekly,
      periodOffset: _periodOffset,
      referenceDate: _refDate,
    );

    final heatmapMonth = DateTime(
      _refDate.year,
      _refDate.month + _heatmapMonthOffset,
      1,
    );
    final heatmapDays = FocusAnalyticsEngine.getMonthlyFocusHeatmap(
      sessions: widget.sessions,
      tasks: widget.tasks,
      year: heatmapMonth.year,
      month: heatmapMonth.month,
    );

    final FocusCalendarDay? selectedDayInfo = _selectedHeatmapDay != null &&
            _selectedHeatmapDay! >= 1 &&
            _selectedHeatmapDay! <= heatmapDays.length
        ? heatmapDays[_selectedHeatmapDay! - 1]
        : null;

    return CalmCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header + Weekly/Monthly switch
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'FOCUS & TASK SUMMARY',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summary.rangeLabel,
                      style: TextStyle(fontSize: 12, color: secondaryText),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: isDark
                      ? CalmColors.darkSurfaceInset
                      : CalmColors.lightSurfaceInset,
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.all(3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SegmentButton(
                      label: 'Weekly',
                      selected: _isWeekly,
                      primaryColor: primaryColor,
                      onTap: () => setState(() {
                        _isWeekly = true;
                        _periodOffset = 0;
                      }),
                    ),
                    _SegmentButton(
                      label: 'Monthly',
                      selected: !_isWeekly,
                      primaryColor: primaryColor,
                      onTap: () => setState(() {
                        _isWeekly = false;
                        _periodOffset = 0;
                        _heatmapMonthOffset = 0;
                        _selectedHeatmapDay = null;
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Period Prev / Next Navigation
          Row(
            children: [
              IconButton(
                tooltip: 'Previous period',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                onPressed: () => setState(() {
                  _periodOffset--;
                  if (!_isWeekly) {
                    _heatmapMonthOffset = _periodOffset;
                    _selectedHeatmapDay = null;
                  }
                }),
              ),
              Expanded(
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _periodOffset == 0
                          ? (_isWeekly ? 'This Week' : 'This Month')
                          : summary.rangeLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next period',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                onPressed: _periodOffset < 0
                    ? () => setState(() {
                          _periodOffset++;
                          if (!_isWeekly) {
                            _heatmapMonthOffset = _periodOffset;
                            _selectedHeatmapDay = null;
                          }
                        })
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 2x2 KPI Summary Tiles
          Row(
            children: [
              Expanded(
                child: _SummaryKpiBox(
                  label: 'Focus Time',
                  value: summary.formattedDuration,
                  subtext:
                      '${summary.sessionCount} sessions • ${summary.activeFocusDays}d active',
                  icon: Icons.timelapse_rounded,
                  accent: primaryColor,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryKpiBox(
                  label: 'Tasks Done',
                  value: summary.tasksPlanned > 0
                      ? '${summary.tasksCompleted}/${summary.tasksPlanned}'
                      : '${summary.tasksCompleted}',
                  subtext: summary.tasksPlanned > 0
                      ? '${(summary.taskCompletionRate * 100).round()}% completed'
                      : 'Completed in period',
                  icon: Icons.task_alt_rounded,
                  accent: CalmColors.success,
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _SummaryKpiBox(
                  label: 'Peak Focus Day',
                  value: summary.peakDay != null
                      ? DateFormat('MMM d').format(summary.peakDay!)
                      : '--',
                  subtext: summary.peakDay != null
                      ? '${_formatMins(summary.peakDayMinutes)} • Avg ${_formatMins(summary.avgFocusMinutesPerActiveDay)}/d'
                      : 'Log a session',
                  icon: Icons.local_fire_department_rounded,
                  accent: const Color(0xFFD97706),
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryKpiBox(
                  label: 'Top Domain',
                  value: summary.topCategory ?? '--',
                  subtext: summary.topCategory != null
                      ? '${_formatMins(summary.topCategoryMinutes)} • +${summary.totalXp} XP'
                      : '+${summary.totalXp} XP earned',
                  icon: Icons.category_rounded,
                  accent: CalmColors.priorityMedium,
                  isDark: isDark,
                ),
              ),
            ],
          ),

          // Category Breakdown Bars
          if (summary.categoryBreakdown.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'FOCUS BY CATEGORY',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                color: secondaryText,
              ),
            ),
            const SizedBox(height: 8),
            ...summary.categoryBreakdown.take(4).map((stat) {
              final pct = (stat.share * 100).round();
              return Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            stat.category,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${_formatMins(stat.minutes)} ($pct%)',
                          style: TextStyle(fontSize: 11, color: secondaryText),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: stat.share.clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: isDark
                            ? CalmColors.darkSurfaceInset
                            : CalmColors.lightSurfaceInset,
                        valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],

          // Flow Quality Breakdown (#1 Focus Quality Analytics)
          if (summary.ratedQualityCount > 0) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'FLOW QUALITY BREAKDOWN',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: secondaryText,
                    ),
                  ),
                ),
                Text(
                  '${(summary.deepFlowRate * 100).round()}% Locked In',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: CalmColors.success,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: [
                    if (summary.lockedInCount > 0)
                      Expanded(
                        flex: summary.lockedInCount,
                        child: Container(color: CalmColors.success),
                      ),
                    if (summary.steadyCount > 0)
                      Expanded(
                        flex: summary.steadyCount,
                        child: Container(color: const Color(0xFFD4A253)),
                      ),
                    if (summary.distractedCount > 0)
                      Expanded(
                        flex: summary.distractedCount,
                        child: Container(color: const Color(0xFFD97757)),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _QualityPill(
                  label: '🔥 Locked In (${summary.lockedInCount})',
                  color: CalmColors.success,
                ),
                _QualityPill(
                  label: '⚖️ Steady (${summary.steadyCount})',
                  color: const Color(0xFFD4A253),
                ),
                _QualityPill(
                  label: '⚡ Distracted (${summary.distractedCount})',
                  color: const Color(0xFFD97757),
                ),
              ],
            ),
          ],

          const Divider(height: 24),

          // Monthly Focus & Task Calendar Heatmap
          Row(
            children: [
              Expanded(
                child: Text(
                  'FOCUS & TASK CALENDAR',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    color: secondaryText,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left_rounded, size: 18),
                onPressed: () => setState(() {
                  _heatmapMonthOffset--;
                  _selectedHeatmapDay = null;
                }),
              ),
              Text(
                DateFormat('MMM yyyy').format(heatmapMonth),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                onPressed: _heatmapMonthOffset < 0
                    ? () => setState(() {
                          _heatmapMonthOffset++;
                          _selectedHeatmapDay = null;
                        })
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Weekday Header
          Row(
            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                .map(
                  (d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: secondaryText,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 6),

          _buildHeatmapGrid(
            heatmapMonth: heatmapMonth,
            days: heatmapDays,
            isDark: isDark,
            primaryColor: primaryColor,
          ),
          const SizedBox(height: 10),

          // Intensity legend
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('Less', style: TextStyle(fontSize: 10, color: secondaryText)),
              const SizedBox(width: 6),
              for (final alpha in [0.08, 0.25, 0.48, 0.72, 1.0])
                Container(
                  width: 11,
                  height: 11,
                  margin: const EdgeInsets.only(right: 3),
                  decoration: BoxDecoration(
                    color: alpha <= 0.1
                        ? (isDark
                            ? CalmColors.darkSurfaceInset
                            : CalmColors.lightSurfaceInset)
                        : primaryColor.withValues(alpha: alpha),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              const SizedBox(width: 3),
              Text('More (2h+)',
                  style: TextStyle(fontSize: 10, color: secondaryText)),
            ],
          ),

          if (selectedDayInfo != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark
                    ? CalmColors.darkSurfaceInset
                    : CalmColors.lightSurfaceInset,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${DateFormat('EEE, MMM d').format(selectedDayInfo.date)}: '
                '${_formatMins(selectedDayInfo.focusMinutes)} focus '
                '(${selectedDayInfo.sessionCount} sessions, +${selectedDayInfo.xpEarned} XP) • '
                '${selectedDayInfo.tasksCompleted}'
                '${selectedDayInfo.tasksPlanned > 0 ? '/${selectedDayInfo.tasksPlanned}' : ''} tasks done'
                '${selectedDayInfo.topCategory != null ? ' • Top: ${selectedDayInfo.topCategory}' : ''}',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeatmapGrid({
    required DateTime heatmapMonth,
    required List<FocusCalendarDay> days,
    required bool isDark,
    required Color primaryColor,
  }) {
    final firstWeekdayOffset = heatmapMonth.weekday - 1; // 0 = Mon .. 6 = Sun
    final totalCells = firstWeekdayOffset + days.length;
    final rows = (totalCells / 7).ceil();
    final today = DateTime(_refDate.year, _refDate.month, _refDate.day);

    return Column(
      children: List.generate(rows, (row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: List.generate(7, (col) {
              final cellIndex = row * 7 + col;
              final dayIndex = cellIndex - firstWeekdayOffset;
              if (dayIndex < 0 || dayIndex >= days.length) {
                return const Expanded(child: SizedBox(height: 30));
              }

              final info = days[dayIndex];
              final isSelected = _selectedHeatmapDay == info.date.day;
              final isToday = info.date == today;
              final mins = info.focusMinutes;

              Color cellColor;
              if (mins <= 0 && info.tasksCompleted == 0) {
                cellColor = isDark
                    ? CalmColors.darkSurfaceInset
                    : CalmColors.lightSurfaceInset;
              } else if (mins <= 0 && info.tasksCompleted > 0) {
                cellColor = CalmColors.success.withValues(alpha: 0.25);
              } else if (mins < 30) {
                cellColor = primaryColor.withValues(alpha: 0.28);
              } else if (mins < 60) {
                cellColor = primaryColor.withValues(alpha: 0.50);
              } else if (mins < 120) {
                cellColor = primaryColor.withValues(alpha: 0.74);
              } else {
                cellColor = primaryColor;
              }

              final useLightText = mins >= 60;

              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _selectedHeatmapDay =
                        isSelected ? null : info.date.day;
                  }),
                  child: Container(
                    height: 30,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: cellColor,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isSelected
                            ? primaryColor
                            : (isToday
                                ? CalmColors.success
                                : Colors.transparent),
                        width: isSelected ? 1.8 : (isToday ? 1.2 : 0),
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          '${info.date.day}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: useLightText
                                ? Colors.white
                                : (isDark ? Colors.white70 : Colors.black87),
                          ),
                        ),
                        if (info.tasksCompleted > 0)
                          Positioned(
                            right: 3,
                            bottom: 2,
                            child: Container(
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                color: useLightText
                                    ? Colors.white
                                    : CalmColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      }),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color primaryColor;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.primaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : Colors.grey,
          ),
        ),
      ),
    );
  }
}

class _SummaryKpiBox extends StatelessWidget {
  final String label;
  final String value;
  final String subtext;
  final IconData icon;
  final Color accent;
  final bool isDark;

  const _SummaryKpiBox({
    required this.label,
    required this.value,
    required this.subtext,
    required this.icon,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isDark
            ? CalmColors.darkSurfaceInset
            : CalmColors.lightSurfaceInset,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: accent),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtext,
            style: const TextStyle(fontSize: 10, color: Colors.grey),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _QualityPill extends StatelessWidget {
  final String label;
  final Color color;

  const _QualityPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
