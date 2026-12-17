import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../../domain/models/goal.dart';
import '../../domain/services/goal_progress_linker.dart';

class GoalCard extends StatefulWidget {
  final Goal goal;
  final GoalExecutionSummary? executionSummary;
  final Function(String milestoneId) onToggleMilestone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onAddMilestone;
  final ValueChanged<String>? onToggleLinkedHabit;
  final ValueChanged<double>? onIncrementNumeric;
  final ValueChanged<int>? onSetManualProgress;
  final VoidCallback? onToggleCheckInToday;
  final VoidCallback? onAddLinkedTask;

  const GoalCard({
    super.key,
    required this.goal,
    this.executionSummary,
    required this.onToggleMilestone,
    required this.onEdit,
    required this.onDelete,
    this.onAddMilestone,
    this.onToggleLinkedHabit,
    this.onIncrementNumeric,
    this.onSetManualProgress,
    this.onToggleCheckInToday,
    this.onAddLinkedTask,
  });

  @override
  State<GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends State<GoalCard> {
  bool _expanded = false;
  double? _draggingSliderPct;

  String _countdownLabel(GoalForecastInfo info) {
    if (info.progress >= 100 || widget.goal.status == GoalStatus.completed) {
      return 'Completed';
    }
    if (info.daysRemaining == 0) return 'Due today';
    if (info.daysRemaining > 0) return '${info.daysRemaining}d left';
    return '+${-info.daysRemaining}d late';
  }

  String _formatNum(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final summary = widget.executionSummary ??
        GoalProgressLinker.computeExecutionSummaryFromStorage(goal);
    final progress = summary.effectiveProgressPercent.clamp(0, 100);
    final forecast = summary.paceForecast;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCompact = AppPreferencesController().isCompactDensity;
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
    final countdownText =
        _countdownLabel((progress: progress, daysRemaining: forecast.daysRemaining));
    final hasAnyExecution = summary.linkedHabits.isNotEmpty ||
        summary.linkedTasks.isNotEmpty ||
        summary.focusMinutesInvested > 0 ||
        goal.checkInDates.isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: isCompact ? 8 : 12),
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
                  padding: EdgeInsets.fromLTRB(
                    14,
                    isCompact ? 10 : 14,
                    10,
                    isCompact ? 10 : 14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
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
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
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
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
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
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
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
                                  style: TextStyle(
                                    fontSize: isCompact ? 14.5 : 15.5,
                                    fontWeight: FontWeight.bold,
                                    height: 1.25,
                                  ),
                                ),
                                if (goal.description != null &&
                                    goal.description!.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    goal.description!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: mutedText,
                                      height: 1.35,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Circular Completion Gauge + Menu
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
                                    if (val == 'done' && widget.onSetManualProgress != null) {
                                      widget.onSetManualProgress!(100);
                                    }
                                    if (val == 'delete') widget.onDelete();
                                  },
                                  itemBuilder: (ctx) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Edit / Link Habits', style: TextStyle(fontSize: 12)),
                                    ),
                                    if (progress < 100 && widget.onSetManualProgress != null)
                                      const PopupMenuItem(
                                        value: 'done',
                                        child: Text('Mark 100% Achieved', style: TextStyle(fontSize: 12)),
                                      ),
                                    const PopupMenuItem(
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
                      const SizedBox(height: 10),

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

                      // Progress Bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: progress / 100,
                          minHeight: 6,
                          backgroundColor: insetColor,
                          valueColor: AlwaysStoppedAnimation<Color>(paceColor),
                        ),
                      ),

                      // #37 Goal Progress Attribution Breakdown Bar
                      if (summary.attribution.hasActivity) ...[
                        const SizedBox(height: 8),
                        _AttributionBar(attribution: summary.attribution),
                      ],

                      // Pace Trajectory Sparkline
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 20,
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
                      const SizedBox(height: 4),
                      Text(
                        forecast.detailLabel,
                        style: TextStyle(fontSize: 11, color: mutedText),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      // Live Execution Proof Pills (Habits / Tasks / Focus Hours / Check-ins)
                      if (hasAnyExecution) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 5,
                          children: [
                            if (summary.linkedHabits.isNotEmpty)
                              _ProofChip(
                                icon: Icons.repeat_rounded,
                                label:
                                    'Habits ${summary.totalHabitHits}/${summary.totalHabitScheduledElapsed}d',
                                color: const Color(0xFF34D399),
                              ),
                            if (summary.linkedTasks.isNotEmpty)
                              _ProofChip(
                                icon: Icons.task_alt_rounded,
                                label:
                                    'Tasks ${summary.completedTasksCount}/${summary.linkedTasks.length}',
                                color: const Color(0xFF38BDF8),
                              ),
                            if (summary.focusMinutesInvested > 0)
                              _ProofChip(
                                icon: Icons.center_focus_strong_outlined,
                                label: 'Focus ${summary.formattedFocusDuration}',
                                color: const Color(0xFFC084FC),
                              ),
                            if (goal.checkInDates.isNotEmpty)
                              _ProofChip(
                                icon: Icons.verified_outlined,
                                label: '${goal.checkInDates.length} check-ins',
                                color: primaryColor,
                              ),
                          ],
                        ),
                      ],

                      // Linked Habits Interactive Quick-Toggle Chips
                      if (summary.linkedHabits.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: summary.linkedHabits.map((hs) {
                            return InkWell(
                              borderRadius: BorderRadius.circular(9),
                              onTap: widget.onToggleLinkedHabit != null
                                  ? () => widget.onToggleLinkedHabit!(hs.habit.id)
                                  : null,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: hs.isDoneToday
                                      ? const Color(0xFF34D399).withValues(alpha: 0.16)
                                      : insetColor,
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(
                                    color: hs.isDoneToday
                                        ? const Color(0xFF34D399)
                                        : Colors.grey.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      hs.isDoneToday
                                          ? Icons.check_circle_rounded
                                          : Icons.radio_button_unchecked,
                                      size: 14,
                                      color: hs.isDoneToday
                                          ? const Color(0xFF16A34A)
                                          : mutedText,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        '${hs.habit.title} • ${hs.completedDaysInWindow}/${hs.scheduledDaysElapsed}d (${hs.currentStreak}🔥)',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: hs.isDoneToday ? const Color(0xFF16A34A) : null,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],

                      // Numeric Counter Controls (-1 / +1)
                      if (goal.hasNumericTarget && widget.onIncrementNumeric != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: insetColor,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_formatNum(goal.currentValue)} / ${_formatNum(goal.targetValue!)} ${goal.targetUnit}'.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: goal.currentValue <= 0
                                    ? null
                                    : () => widget.onIncrementNumeric!(-1),
                                icon: const Icon(Icons.remove_circle_outline, size: 20),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              ),
                              IconButton(
                                onPressed: () => widget.onIncrementNumeric!(1),
                                icon: Icon(Icons.add_circle_rounded, size: 22, color: paceColor),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              ),
                            ],
                          ),
                        ),
                      ] else if (summary.isStandaloneUnlinked &&
                          goal.status != GoalStatus.completed) ...[
                        // Direct Progress Slider + Daily Check-In + Link Nudge for Unlinked Goals
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                          decoration: BoxDecoration(
                            color: insetColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: primaryColor.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.touch_app_outlined, size: 14, color: primaryColor),
                                  const SizedBox(width: 5),
                                  const Expanded(
                                    child: Text(
                                      'No linked habit or milestones yet — track directly:',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  Text(
                                    '${(_draggingSliderPct ?? progress.toDouble()).round()}%',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                              if (widget.onSetManualProgress != null)
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 4,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 7,
                                    ),
                                    overlayShape: const RoundSliderOverlayShape(
                                      overlayRadius: 14,
                                    ),
                                  ),
                                  child: Slider(
                                    value: (_draggingSliderPct ?? progress.toDouble()).clamp(0, 100),
                                    min: 0,
                                    max: 100,
                                    divisions: 20,
                                    activeColor: paceColor,
                                    onChanged: (v) => setState(() => _draggingSliderPct = v),
                                    onChangeEnd: (v) {
                                      setState(() => _draggingSliderPct = null);
                                      widget.onSetManualProgress!(v.round());
                                    },
                                  ),
                                ),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (widget.onToggleCheckInToday != null)
                                    ActionChip(
                                      avatar: Icon(
                                        summary.isCheckedInToday
                                            ? Icons.check_circle_rounded
                                            : Icons.bolt_rounded,
                                        size: 14,
                                        color: summary.isCheckedInToday
                                            ? const Color(0xFF16A34A)
                                            : primaryColor,
                                      ),
                                      label: Text(
                                        summary.isCheckedInToday
                                            ? 'Checked in today'
                                            : 'Worked on today (+10%)',
                                        style: const TextStyle(fontSize: 10.5),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: widget.onToggleCheckInToday,
                                    ),
                                  ActionChip(
                                    avatar: const Icon(Icons.link_rounded, size: 14),
                                    label: const Text('Link Habit', style: TextStyle(fontSize: 10.5)),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: widget.onEdit,
                                  ),
                                  if (widget.onAddLinkedTask != null)
                                    ActionChip(
                                      avatar: const Icon(Icons.add_task_rounded, size: 14),
                                      label: const Text('+ Task', style: TextStyle(fontSize: 10.5)),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: widget.onAddLinkedTask,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],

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

class _AttributionBar extends StatelessWidget {
  final GoalAttributionBreakdown attribution;

  const _AttributionBar({required this.attribution});

  @override
  Widget build(BuildContext context) {
    final segments = <({String label, int pct, Color color})>[
      if (attribution.tasksPercent > 0)
        (label: 'Tasks', pct: attribution.tasksPercent, color: const Color(0xFF38BDF8)),
      if (attribution.habitsPercent > 0)
        (label: 'Habits', pct: attribution.habitsPercent, color: const Color(0xFF34D399)),
      if (attribution.focusPercent > 0)
        (label: 'Focus', pct: attribution.focusPercent, color: const Color(0xFFC084FC)),
      if (attribution.directPercent > 0)
        (label: 'Direct', pct: attribution.directPercent, color: const Color(0xFFFBBF24)),
    ];
    if (segments.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 5,
            child: Row(
              children: segments
                  .map(
                    (s) => Expanded(
                      flex: s.pct.clamp(1, 100),
                      child: Container(color: s.color),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 2,
          children: segments
              .map(
                (s) => Text(
                  '${s.label} ${s.pct}%',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: s.color,
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _ProofChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _ProofChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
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
