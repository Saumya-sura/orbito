import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/progress_snapshot.dart';
import 'progress_chart_theme.dart';

/// Concept #6: Concentric Progress Rings + 7-Day Closure Streak Strip ("Orbits").
class OrbitRingsCard extends StatefulWidget {
  final ProgressSnapshot snapshot;
  final VoidCallback? onOpenHub;

  const OrbitRingsCard({
    super.key,
    required this.snapshot,
    this.onOpenHub,
  });

  @override
  State<OrbitRingsCard> createState() => _OrbitRingsCardState();
}

class _OrbitRingsCardState extends State<OrbitRingsCard> {
  late int _selectedIdx;

  @override
  void initState() {
    super.initState();
    _selectedIdx = math.max(0, widget.snapshot.orbitRingsWeek.length - 1);
  }

  @override
  void didUpdateWidget(covariant OrbitRingsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final maxIdx = math.max(0, widget.snapshot.orbitRingsWeek.length - 1);
    if (_selectedIdx > maxIdx) {
      _selectedIdx = maxIdx;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final focusColor = ProgressChartColors.focusAccent(context, isDark);
    final habitsColor = ProgressChartColors.habitsAccent(isDark);
    final tasksColor = ProgressChartColors.tasksAccent(isDark);
    final muted = ProgressChartColors.muted(isDark);

    final week = widget.snapshot.orbitRingsWeek;
    if (week.isEmpty) return const SizedBox.shrink();
    final day = week[_selectedIdx.clamp(0, week.length - 1)];

    return CalmCard(
      elevatedGlow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ORBIT RINGS • ${day.dateLabel.toUpperCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.snapshot.closedDaysThisWeek} / 7 Full Orbits This Week',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: habitsColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: habitsColor.withValues(alpha: 0.38),
                  ),
                ),
                child: Text(
                  '${widget.snapshot.orbitRingsStreak}d streak',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: habitsColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 310;
              final ringsWidget = RepaintBoundary(
                child: CustomPaint(
                  size: Size(narrow ? 112 : 128, narrow ? 112 : 128),
                  painter: _ConcentricRingsPainter(
                    outerProgress: day.focusProgress,
                    middleProgress: day.habitsProgress,
                    innerProgress: day.tasksProgress,
                    outerColor: focusColor,
                    middleColor: habitsColor,
                    innerColor: tasksColor,
                    strokeWidth: narrow ? 9.5 : 11,
                  ),
                ),
              );

              final breakdownWidget = Column(
                children: [
                  _QuotaRow(
                    color: focusColor,
                    label: 'Focus Quota',
                    value: '${day.focusMinutes}m / ${day.focusQuotaMinutes}m',
                    done: day.isFocusClosed,
                  ),
                  const SizedBox(height: 7),
                  _QuotaRow(
                    color: habitsColor,
                    label: 'Daily Habits',
                    value: '${day.habitsDone} / ${day.habitsTotal}',
                    done: day.isHabitsClosed,
                  ),
                  const SizedBox(height: 7),
                  _QuotaRow(
                    color: tasksColor,
                    label: 'Priority Tasks',
                    value: '${day.tasksDone} / ${day.tasksTarget}',
                    done: day.isTasksClosed,
                  ),
                ],
              );

              if (narrow) {
                return Column(
                  children: [
                    ringsWidget,
                    const SizedBox(height: 12),
                    breakdownWidget,
                  ],
                );
              }
              return Row(
                children: [
                  ringsWidget,
                  const SizedBox(width: 14),
                  Expanded(child: breakdownWidget),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // 7-day interactive mini-ring selector strip
          Row(
            children: List.generate(week.length, (i) {
              final item = week[i];
              final selected = i == _selectedIdx;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < week.length - 1 ? 5 : 0),
                  child: InkWell(
                    onTap: () => setState(() => _selectedIdx = i),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: selected
                            ? focusColor.withValues(alpha: 0.14)
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.03)
                                : Colors.black.withValues(alpha: 0.03)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? focusColor.withValues(alpha: 0.65)
                              : Colors.transparent,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RepaintBoundary(
                            child: CustomPaint(
                              size: const Size(24, 24),
                              painter: _ConcentricRingsPainter(
                                outerProgress: item.focusProgress,
                                middleProgress: item.habitsProgress,
                                innerProgress: item.tasksProgress,
                                outerColor: focusColor,
                                middleColor: habitsColor,
                                innerColor: tasksColor,
                                strokeWidth: 2.3,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.dayInitial,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: item.allRingsClosed || selected
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: item.allRingsClosed
                                  ? habitsColor
                                  : (selected ? focusColor : muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),

          if (widget.onOpenHub != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: widget.onOpenHub,
                icon: const Icon(Icons.insights_rounded, size: 15),
                label: const Text('Open Full Progress Hub', style: TextStyle(fontSize: 11.5)),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuotaRow extends StatelessWidget {
  final Color color;
  final String label;
  final String value;
  final bool done;

  const _QuotaRow({
    required this.color,
    required this.label,
    required this.value,
    required this.done,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: done
              ? color.withValues(alpha: 0.45)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.07)
                  : Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConcentricRingsPainter extends CustomPainter {
  final double outerProgress;
  final double middleProgress;
  final double innerProgress;
  final Color outerColor;
  final Color middleColor;
  final Color innerColor;
  final double strokeWidth;

  const _ConcentricRingsPainter({
    required this.outerProgress,
    required this.middleProgress,
    required this.innerProgress,
    required this.outerColor,
    required this.middleColor,
    required this.innerColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = (math.min(size.width, size.height) / 2) - strokeWidth;
    final gap = strokeWidth * 1.24;

    void drawRing(double radius, double progress, Color color) {
      if (radius <= 2) return;
      final trackPaint = Paint()
        ..color = color.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawCircle(center, radius, trackPaint);

      final clamped = progress.clamp(0.0, 1.0);
      if (clamped <= 0) return;
      final sweep = 2 * math.pi * clamped;
      final arcPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweep,
        false,
        arcPaint,
      );
    }

    drawRing(maxR, outerProgress, outerColor);
    drawRing(maxR - gap, middleProgress, middleColor);
    drawRing(maxR - gap * 2, innerProgress, innerColor);
  }

  @override
  bool shouldRepaint(covariant _ConcentricRingsPainter old) =>
      old.outerProgress != outerProgress ||
      old.middleProgress != middleProgress ||
      old.innerProgress != innerProgress ||
      old.outerColor != outerColor ||
      old.middleColor != middleColor ||
      old.innerColor != innerColor ||
      old.strokeWidth != strokeWidth;
}
