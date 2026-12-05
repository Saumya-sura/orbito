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

  const GoalCard({
    super.key,
    required this.goal,
    required this.onToggleMilestone,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends State<GoalCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final progress = goal.calculateEffectiveProgress();
    final forecast = goal.computePaceForecast();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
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
        paceColor = CalmColors.priorityMedium;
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CalmCard(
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
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              goal.category,
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                            ),
                          ),
                          PriorityChip(priority: goal.priority),
                          if (goal.timeframe == GoalTimeframe.custom)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: primaryColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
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
                          Text(
                            'Target: ${DateFormat('MMM d').format(goal.targetDate)}',
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        goal.title,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      if (goal.description != null && goal.description!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          goal.description!,
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 18),
                  onSelected: (val) {
                    if (val == 'edit') widget.onEdit();
                    if (val == 'delete') widget.onDelete();
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit Goal', style: TextStyle(fontSize: 12))),
                    const PopupMenuItem(value: 'delete', child: Text('Delete Goal', style: TextStyle(fontSize: 12, color: Colors.red))),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Progress Bar & Pace Forecast
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Progress', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey)),
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: paceColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(paceIcon, size: 11, color: paceColor),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  forecast.badgeLabel,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: paceColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('$progress%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: primaryColor)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress / 100,
                minHeight: 6,
                backgroundColor: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              forecast.detailLabel,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),

            // Milestones Expand Toggle
            if (goal.milestones.isNotEmpty) ...[
              const SizedBox(height: 10),
              InkWell(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Row(
                  children: [
                    Text(
                      '${goal.milestones.where((m) => m.isCompleted).length} of ${goal.milestones.length} Milestones',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primaryColor),
                    ),
                    Icon(_expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, size: 16, color: primaryColor),
                  ],
                ),
              ),
              if (_expanded) ...[
                const SizedBox(height: 8),
                ...goal.milestones.map((m) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Checkbox(
                            value: m.isCompleted,
                            activeColor: primaryColor,
                            onChanged: (_) => widget.onToggleMilestone(m.id),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            m.title,
                            style: TextStyle(
                              fontSize: 12,
                              decoration: m.isCompleted ? TextDecoration.lineThrough : null,
                              color: m.isCompleted ? Colors.grey : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
