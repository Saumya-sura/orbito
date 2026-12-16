import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../../domain/models/goal.dart';

class GoalCard extends StatefulWidget {
  final Goal goal;
  final Function(String milestoneId) onToggleMilestone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onAddMilestone;

  const GoalCard({
    super.key,
    required this.goal,
    required this.onToggleMilestone,
    required this.onEdit,
    required this.onDelete,
    this.onAddMilestone,
  });

  @override
  State<GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends State<GoalCard> {
  bool _expanded = false;

  String _countdownLabel(GoalForecastInfo info) {
    if (info.progress >= 100 || widget.goal.status == GoalStatus.completed) {
      return 'Completed';
    }
    if (info.daysRemaining == 0) return 'Due today';
    if (info.daysRemaining > 0) return '${info.daysRemaining}d left';
    return '+${-info.daysRemaining}d late';
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final progress = goal.calculateEffectiveProgress().clamp(0, 100);
    final forecast = goal.computePaceForecast();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final mutedText = isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted;
    final insetColor = isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset;

    final Color paceColor;
    final IconData paceIcon;
    switch (forecast.status) {
      case GoalPaceStatus.completed:
        paceColor = CalmColors.success;
        paceIcon = Icons.verified_rounded;
        break;
      case GoalPaceStatus.ahead:
        paceColor = const Color(0xFF16A34A);
        paceIcon = Icons.trending_up_rounded;
        break;
      case GoalPaceStatus.onTrack:
        paceColor = primaryColor;
        paceIcon = Icons.speed_rounded;
        break;
      case GoalPaceStatus.behind:
        paceColor = CalmColors.warning;
        paceIcon = Icons.schedule_send_rounded;
        break;
      case GoalPaceStatus.overdue:
        paceColor = CalmColors.error;
        paceIcon = Icons.warning_amber_rounded;
        break;
    }

    final completedCount = goal.milestones.where((m) => m.isCompleted).length;
    final countdownText = _countdownLabel((progress: progress, daysRemaining: forecast.daysRemaining));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CalmCard(
        padding: EdgeInsets.zero,
        borderColor: progress >= 100 ? CalmColors.success.withValues(alpha: 0.45) : null,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Dynamic pace-colored left spine
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: paceColor,
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row: Metadata + Title on left, Progress Gauge Ring + Menu on right
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: insetColor,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        goal.category,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: mutedText,
                                        ),
                                      ),
                                    ),
                                    PriorityChip(priority: goal.priority),
                                    if (goal.timeframe == GoalTimeframe.custom)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: primaryColor.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${goal.totalSpanDays}d Sprint',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: primaryColor,
                                          ),
                                        ),
                                      ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: paceColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '$countdownText • ${DateFormat('MMM d').format(goal.targetDate)}',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: paceColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  goal.title,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    height: 1.25,
                                  ),
                                ),
                                if (goal.description != null && goal.description!.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    goal.description!,
                                    style: TextStyle(fontSize: 12, color: mutedText, height: 1.35),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Circular Completion Gauge + Menu
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        CircularProgressIndicator(
                                          value: progress / 100,
                                          strokeWidth: 4,
                                          backgroundColor: insetColor,
                                          valueColor: AlwaysStoppedAnimation<Color>(paceColor),
                                        ),
                                        Text(
                                          '$progress%',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: paceColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 26,
                                    height: 32,
                                    child: PopupMenuButton<String>(
                                      padding: EdgeInsets.zero,
                                      icon: Icon(Icons.more_vert, size: 17, color: mutedText),
                                      onSelected: (val) {
                                        if (val == 'edit') widget.onEdit();
                                        if (val == 'delete') widget.onDelete();
                                      },
                                      itemBuilder: (ctx) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Edit Goal', style: TextStyle(fontSize: 12)),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text(
                                            'Delete Goal',
                                            style: TextStyle(fontSize: 12, color: Colors.red),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Pace Badge + Milestone Step Dots
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: paceColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(paceIcon, size: 11.5, color: paceColor),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      forecast.badgeLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: paceColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (goal.milestones.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final m in goal.milestones.take(8))
                                  Container(
                                    width: 7,
                                    height: 7,
                                    margin: const EdgeInsets.only(left: 3),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: m.isCompleted
                                          ? paceColor
                                          : paceColor.withValues(alpha: 0.2),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Gradient / Color-Coded Progress Bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: progress / 100,
                          minHeight: 6,
                          backgroundColor: insetColor,
                          valueColor: AlwaysStoppedAnimation<Color>(paceColor),
                        ),
                      ),
                      // Pace Trajectory Sparkline (Target vs Actual progress over span)
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 22,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _GoalTrajectorySparklinePainter(
                            actualFraction: progress / 100.0,
                            expectedFraction: forecast.expectedProgress / 100.0,
                            paceColor: paceColor,
                            trackColor: insetColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        forecast.detailLabel,
                        style: TextStyle(fontSize: 11, color: mutedText),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      // Expandable Milestones Drawer + Inline Quick Add
                      if (goal.milestones.isNotEmpty || widget.onAddMilestone != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: goal.milestones.isNotEmpty
                                  ? InkWell(
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: () => setState(() => _expanded = !_expanded),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 2),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                '$completedCount of ${goal.milestones.length} Milestones',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: primaryColor,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                            Icon(
                                              _expanded
                                                  ? Icons.keyboard_arrow_up_rounded
                                                  : Icons.keyboard_arrow_down_rounded,
                                              size: 16,
                                              color: primaryColor,
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  : Text(
                                      'No milestones yet',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 11, color: mutedText),
                                    ),
                            ),
                            if (widget.onAddMilestone != null) ...[
                              const SizedBox(width: 6),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  foregroundColor: primaryColor,
                                ),
                                onPressed: widget.onAddMilestone,
                                icon: const Icon(Icons.add_rounded, size: 14),
                                label: const Text(
                                  'Add Step',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (_expanded && goal.milestones.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: insetColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: goal.milestones.map((m) {
                                return InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => widget.onToggleMilestone(m.id),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 4),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: Checkbox(
                                            value: m.isCompleted,
                                            activeColor: paceColor,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(5),
                                            ),
                                            onChanged: (_) => widget.onToggleMilestone(m.id),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            m.title,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: m.isCompleted
                                                  ? FontWeight.normal
                                                  : FontWeight.w500,
                                              decoration: m.isCompleted
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: m.isCompleted ? Colors.grey : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef GoalForecastInfo = ({int progress, int daysRemaining});

class _GoalTrajectorySparklinePainter extends CustomPainter {
  final double actualFraction;
  final double expectedFraction;
  final Color paceColor;
  final Color trackColor;

  const _GoalTrajectorySparklinePainter({
    required this.actualFraction,
    required this.expectedFraction,
    required this.paceColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final basePaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.28)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    // Linear target ramp from bottom-left to top-right
    canvas.drawLine(Offset(0, h - 3), Offset(w, 3), basePaint);

    final clampedExp = expectedFraction.clamp(0.05, 1.0);
    final curX = w * clampedExp;
    final actY = (h - 3) - (actualFraction.clamp(0.0, 1.0) * (h - 6));

    final curvePaint = Paint()
      ..color = paceColor
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(0, h - 3)
      ..quadraticBezierTo(curX * 0.5, (h - 3 + actY) / 2, curX, actY);
    canvas.drawPath(path, curvePaint);

    canvas.drawCircle(Offset(curX, actY), 3.4, Paint()..color = paceColor);
  }

  @override
  bool shouldRepaint(covariant _GoalTrajectorySparklinePainter oldDelegate) {
    return oldDelegate.actualFraction != actualFraction ||
        oldDelegate.expectedFraction != expectedFraction ||
        oldDelegate.paceColor != paceColor;
  }
}
