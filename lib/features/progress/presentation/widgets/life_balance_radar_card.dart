import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/progress_snapshot.dart';
import 'progress_chart_theme.dart';

/// Concept #2: 6-Axis Life Balance Orbit Radar (This Week vs Last Week dashed overlay).
class LifeBalanceRadarCard extends StatefulWidget {
  final ProgressSnapshot snapshot;

  const LifeBalanceRadarCard({super.key, required this.snapshot});

  @override
  State<LifeBalanceRadarCard> createState() => _LifeBalanceRadarCardState();
}

class _LifeBalanceRadarCardState extends State<LifeBalanceRadarCard> {
  bool _compareLastWeek = true;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currColor = ProgressChartColors.focusAccent(context, isDark);
    final prevColor = ProgressChartColors.tasksAccent(isDark);
    final positiveColor = ProgressChartColors.habitsAccent(isDark);
    final muted = ProgressChartColors.muted(isDark);
    final axes = widget.snapshot.balanceAxes;
    final delta = widget.snapshot.balanceDelta;

    return CalmCard(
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
                      'LIFE BALANCE ORBIT',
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
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${widget.snapshot.balanceScore} / 100',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: currColor,
                          ),
                        ),
                        Text(
                          '(${delta >= 0 ? '+' : ''}$delta vs last wk)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: delta >= 0 ? positiveColor : Colors.amber,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ProgressChipButton(
                label: _compareLastWeek ? 'vs Last Wk' : 'This Wk Only',
                selected: _compareLastWeek,
                accentColor: prevColor,
                onTap: () =>
                    setState(() => _compareLastWeek = !_compareLastWeek),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackVert = constraints.maxWidth < 340;
              final radar = RepaintBoundary(
                child: SizedBox(
                  height: 210,
                  width: stackVert ? constraints.maxWidth : 220,
                  child: CustomPaint(
                    painter: _BalanceRadarPainter(
                      axes: axes,
                      showPrevious: _compareLastWeek,
                      currentColor: currColor,
                      previousColor: prevColor,
                      gridColor: (isDark ? Colors.white : Colors.black)
                          .withValues(alpha: 0.14),
                      labelColor: isDark
                          ? const Color(0xFFCBD5E1)
                          : const Color(0xFF334155),
                    ),
                  ),
                ),
              );

              final rows = Column(
                children: axes.map((a) {
                  final d = a.delta;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.04)
                            : Colors.black.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              a.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${a.currentScore.round()}%',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${d >= 0 ? '+' : ''}$d',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: d >= 0 ? positiveColor : Colors.amber,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );

              if (stackVert) {
                return Column(
                  children: [radar, const SizedBox(height: 10), rows],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  radar,
                  const SizedBox(width: 10),
                  Expanded(child: rows),
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              ProgressLegendDot(color: currColor, label: 'This Week'),
              if (_compareLastWeek)
                ProgressLegendDot(
                  color: prevColor,
                  label: 'Last Week',
                  dashed: true,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BalanceRadarPainter extends CustomPainter {
  final List<LifeBalanceAxis> axes;
  final bool showPrevious;
  final Color currentColor;
  final Color previousColor;
  final Color gridColor;
  final Color labelColor;

  const _BalanceRadarPainter({
    required this.axes,
    required this.showPrevious,
    required this.currentColor,
    required this.previousColor,
    required this.gridColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (axes.length < 3) return;
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = (math.min(size.width, size.height) / 2) - 34;
    if (maxR <= 12) return;
    final n = axes.length;

    Offset pointAt(int i, double pct) {
      final angle = (-math.pi / 2) + (i * 2 * math.pi / n);
      final r = (pct.clamp(0.0, 100.0) / 100.0) * maxR;
      return Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );
    }

    final gridPaint = Paint()
      ..color = gridColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // 4 concentric hexagonal guide rings
    for (final level in [25.0, 50.0, 75.0, 100.0]) {
      final path = Path();
      for (int i = 0; i < n; i++) {
        final p = pointAt(i, level);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }

    // Spokes + axis labels
    for (int i = 0; i < n; i++) {
      final outer = pointAt(i, 100);
      canvas.drawLine(center, outer, gridPaint);

      final labelPos = pointAt(i, 125);
      final tp = TextPainter(
        text: TextSpan(
          text: axes[i].label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(labelPos.dx - tp.width / 2, labelPos.dy - tp.height / 2),
      );
    }

    Path buildPolygon(double Function(LifeBalanceAxis) selector) {
      final path = Path();
      for (int i = 0; i < n; i++) {
        final p = pointAt(i, selector(axes[i]));
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      return path;
    }

    if (showPrevious) {
      final prevPath = buildPolygon((a) => a.previousScore);
      canvas.drawPath(
        prevPath,
        Paint()
          ..color = previousColor.withValues(alpha: 0.08)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        prevPath,
        Paint()
          ..color = previousColor.withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    final currPath = buildPolygon((a) => a.currentScore);
    canvas.drawPath(
      currPath,
      Paint()
        ..color = currentColor.withValues(alpha: 0.24)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      currPath,
      Paint()
        ..color = currentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3,
    );

    final dotPaint = Paint()..color = currentColor;
    for (int i = 0; i < n; i++) {
      canvas.drawCircle(pointAt(i, axes[i].currentScore), 3.3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BalanceRadarPainter old) =>
      old.axes != axes ||
      old.showPrevious != showPrevious ||
      old.currentColor != currentColor ||
      old.previousColor != previousColor;
}
