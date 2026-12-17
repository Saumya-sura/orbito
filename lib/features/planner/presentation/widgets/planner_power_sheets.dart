import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/services/web_focus_bridge.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../goals/domain/models/goal.dart';
import '../../../goals/domain/services/goal_progress_linker.dart';
import '../../../knowledge_base/data/repositories/note_repository.dart';
import '../../../knowledge_base/domain/models/note.dart';
import '../../../knowledge_base/domain/services/note_formatting_helper.dart';
import '../../../vault/data/services/vault_platform_service.dart';
import '../../data/repositories/planner_repository.dart';
import '../../domain/models/task_item.dart';

/// Compact active Goal Check-In Strip surfaced on Daily Plan (Tab 1) so
/// users can see & advance weekly/monthly goals directly from Today.
class DailyGoalsPulseStrip extends StatelessWidget {
  final List<Goal> goals;
  final VoidCallback onOpenGoalsTab;
  final ValueChanged<Goal> onQuickCheckInOrStep;

  const DailyGoalsPulseStrip({
    super.key,
    required this.goals,
    required this.onOpenGoalsTab,
    required this.onQuickCheckInOrStep,
  });

  @override
  Widget build(BuildContext context) {
    final active = goals.where((g) => g.status == GoalStatus.active).toList();
    if (active.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final summaries = active
        .map((g) => GoalProgressLinker.computeExecutionSummaryFromStorage(g))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'GOAL PULSE (${active.length} ACTIVE)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: Colors.grey,
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: onOpenGoalsTab,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'View all goals',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: summaries.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final s = summaries[idx];
              final pct = s.effectiveProgressPercent.clamp(0, 100);
              final isBehind = s.paceForecast.status == GoalPaceStatus.behind ||
                  s.paceForecast.status == GoalPaceStatus.overdue;
              final accent = isBehind ? CalmColors.warning : primary;
              final todayBadge = s.todayPendingTasksCount > 0
                  ? '${s.todayPendingTasksCount} due today'
                  : (s.linkedHabits.isNotEmpty
                      ? '${s.linkedHabits.where((h) => h.isDoneToday).length}/${s.linkedHabits.length} habits'
                      : (s.isCheckedInToday ? 'Checked in ✓' : 'Check in'));

              return Container(
                width: 210,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.28)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.goal.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$pct%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: pct / 100.0,
                        minHeight: 4.5,
                        backgroundColor: isDark
                            ? CalmColors.darkSurfaceInset
                            : CalmColors.lightSurfaceInset,
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            todayBadge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: Colors.grey),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => onQuickCheckInOrStep(s.goal),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              s.goal.hasNumericTarget ? '+1' : (s.isCheckedInToday ? '✓ Done' : '+ Step'),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// #23 Stale Backlog Decay Helper + Spring Clean Broom Dialog.
class StaleBacklogHelper {
  static int staleAgeDaysForTask(TaskItem task, [DateTime? reference]) {
    final now = reference ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (task.isCompleted) return 0;
    if (task.plannedDate == 'someday') {
      return today.difference(task.createdAt).inDays;
    }
    final planned = DateTime.tryParse(task.plannedDate);
    if (planned == null) return 0;
    final diff = today.difference(planned).inDays;
    return diff > 0 ? diff : 0;
  }

  static String? badgeLabelForAgeDays(int days) {
    if (days >= 30) return 'Stale ${days}d+';
    if (days >= 14) return 'Aging ${days}d+';
    return null;
  }
}

class SpringCleanBroomDialog extends StatefulWidget {
  final VoidCallback onChanged;

  const SpringCleanBroomDialog({super.key, required this.onChanged});

  @override
  State<SpringCleanBroomDialog> createState() => _SpringCleanBroomDialogState();
}

class _SpringCleanBroomDialogState extends State<SpringCleanBroomDialog> {
  List<({TaskItem task, int ageDays})> _staleTasks = [];
  List<({Note note, int ageDays})> _staleNotes = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final now = DateTime.now();
    final taskRepo = sl<PlannerRepository>();
    final noteRepo = sl<NoteRepository>();
    _staleTasks = taskRepo
        .getAllTasks()
        .map((t) => (task: t, ageDays: StaleBacklogHelper.staleAgeDaysForTask(t, now)))
        .where((e) => !e.task.isCompleted && e.ageDays >= 7)
        .toList()
      ..sort((a, b) => b.ageDays.compareTo(a.ageDays));

    _staleNotes = noteRepo
        .getAllNotes()
        .where((n) => !n.isDeleted && !n.isArchived && n.noteType == NoteType.quickCapture)
        .map((n) => (note: n, ageDays: now.difference(n.updatedAt).inDays))
        .where((e) => e.ageDays >= 14)
        .toList()
      ..sort((a, b) => b.ageDays.compareTo(a.ageDays));
  }

  Future<void> _moveToToday(TaskItem t) async {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await sl<PlannerRepository>().rescheduleTask(t.id, todayStr);
    _reload();
    widget.onChanged();
    if (mounted) setState(() {});
  }

  Future<void> _parkSomeday(TaskItem t) async {
    await sl<PlannerRepository>().rescheduleTask(t.id, 'someday');
    _reload();
    widget.onChanged();
    if (mounted) setState(() {});
  }

  Future<void> _deleteTask(TaskItem t) async {
    await sl<PlannerRepository>().deleteTask(t.id);
    _reload();
    widget.onChanged();
    if (mounted) setState(() {});
  }

  Future<void> _archiveNote(Note n) async {
    await sl<NoteRepository>().saveNote(n.copyWith(isArchived: true));
    _reload();
    widget.onChanged();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final totalCount = _staleTasks.length + _staleNotes.length;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      title: Row(
        children: [
          Icon(Icons.cleaning_services_rounded, color: primary, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Spring Clean Broom ($totalCount)',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: totalCount == 0
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Backlog is spotless! No stale tasks (>=7d overdue) or forgotten quick drafts (>=14d) found.',
                  style: TextStyle(color: Colors.grey),
                ),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_staleTasks.isNotEmpty) ...[
                      const Text(
                        'AGING & STALE TASKS',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      ..._staleTasks.take(15).map((e) {
                        final isVeryStale = e.ageDays >= 30;
                        final badgeColor = isVeryStale ? CalmColors.error : CalmColors.warning;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${e.ageDays}d old',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      e.task.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  ActionChip(
                                    label: const Text('Today', style: TextStyle(fontSize: 10.5)),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _moveToToday(e.task),
                                  ),
                                  if (e.task.plannedDate != 'someday')
                                    ActionChip(
                                      label: const Text('Someday', style: TextStyle(fontSize: 10.5)),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => _parkSomeday(e.task),
                                    ),
                                  ActionChip(
                                    label: const Text('Drop', style: TextStyle(fontSize: 10.5, color: Colors.redAccent)),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _deleteTask(e.task),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                    if (_staleNotes.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'STALE QUICK DRAFTS (14D+)',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      ..._staleNotes.take(8).map((e) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(e.note.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text('Untouched ${e.ageDays}d', style: const TextStyle(fontSize: 11)),
                            trailing: TextButton(
                              onPressed: () => _archiveNote(e.note),
                              child: const Text('Archive'),
                            ),
                          )),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

/// #C Print-Clean Daily Agenda Card & Sheet.
class PrintableDailyAgendaDialog extends StatelessWidget {
  final DateTime date;
  final List<TaskItem> tasks;
  final List<Goal> activeGoals;

  const PrintableDailyAgendaDialog({
    super.key,
    required this.date,
    required this.tasks,
    required this.activeGoals,
  });

  String _buildMarkdownAgenda() {
    final label = DateFormat('EEEE, MMM d, yyyy').format(date);
    final buf = StringBuffer()
      ..writeln('# Orbito Daily Agenda — $label')
      ..writeln();

    final top3 = tasks.where((t) => t.isTopPriority).toList();
    if (top3.isNotEmpty) {
      buf.writeln('## Top Priorities');
      for (final t in top3) {
        buf.writeln('- [${t.isCompleted ? 'x' : ' '}] ${t.title} (${t.estimatedDurationMinutes}m)');
      }
      buf.writeln();
    }

    for (final part in DayPart.ordered) {
      final list = tasks.where((t) => !t.isTopPriority && t.dayPart == part).toList();
      if (list.isEmpty) continue;
      buf.writeln('## ${part.displayName} (${part.timeRangeLabel})');
      for (final t in list) {
        buf.writeln('- [${t.isCompleted ? 'x' : ' '}] ${t.title} — ${t.estimatedDurationMinutes}m');
      }
      buf.writeln();
    }

    if (activeGoals.isNotEmpty) {
      buf.writeln('## Active Goal Targets');
      for (final g in activeGoals.take(5)) {
        final summary = GoalProgressLinker.computeExecutionSummaryFromStorage(g);
        buf.writeln('- ${g.title}: ${summary.effectiveProgressPercent}% (${summary.paceForecast.badgeLabel})');
      }
    }
    return buf.toString();
  }

  String _buildPrintableHtml() {
    final label = DateFormat('EEEE, MMM d, yyyy').format(date);
    final escape = const HtmlEscape();
    final rows = StringBuffer();
    for (final part in DayPart.ordered) {
      final list = tasks.where((t) => t.dayPart == part).toList();
      if (list.isEmpty) continue;
      rows.writeln('<h3>${escape.convert(part.displayName)} (${escape.convert(part.timeRangeLabel)})</h3><ul>');
      for (final t in list) {
        final box = t.isCompleted ? '&#9745;' : '&#9744;';
        rows.writeln(
          '<li>$box <strong>${escape.convert(t.title)}</strong> <span>(${t.estimatedDurationMinutes}m • ${escape.convert(t.priority.displayName)})</span></li>',
        );
      }
      rows.writeln('</ul>');
    }
    return '''<!doctype html><html><head><meta charset="utf-8"><title>Orbito Agenda - $label</title>
<style>body{font-family:Arial,sans-serif;max-width:720px;margin:28px auto;color:#111;line-height:1.5;}
h1{border-bottom:2px solid #111;padding-bottom:8px;font-size:20px;} h3{margin-top:18px;font-size:14px;text-transform:uppercase;color:#333;}
li{margin:6px 0;list-style:none;} span{color:#555;font-size:12px;}</style></head>
<body><h1>Orbito Daily Agenda — ${escape.convert(label)}</h1>${rows.toString()}</body></html>''';
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('EEEE, MMM d, yyyy').format(date);
    return AlertDialog(
      backgroundColor: Colors.white,
      titleTextStyle: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold),
      contentTextStyle: const TextStyle(color: Colors.black87, fontSize: 13),
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      title: Row(
        children: [
          const Icon(Icons.print_outlined, color: Colors.black87),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Print-Clean Daily Agenda',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.black26),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dateLabel.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: Colors.black,
                  ),
                ),
                const Divider(color: Colors.black26, height: 16),
                if (tasks.isEmpty)
                  const Text('No tasks scheduled for this date.', style: TextStyle(color: Colors.black54))
                else
                  ...DayPart.ordered.map((part) {
                    final list = tasks.where((t) => t.dayPart == part).toList();
                    if (list.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${part.displayName.toUpperCase()} • ${part.timeRangeLabel}',
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.black54),
                          ),
                          const SizedBox(height: 4),
                          ...list.map(
                            (t) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                '${t.isCompleted ? '☑' : '☐'}  ${t.title}  (${t.estimatedDurationMinutes}m)',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.black87,
                                  decoration: t.isCompleted ? TextDecoration.lineThrough : null,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: _buildMarkdownAgenda()));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Daily Agenda copied to clipboard!')),
              );
            }
          },
          icon: const Icon(Icons.copy_all_outlined, size: 16, color: Colors.black87),
          label: const Text('Copy Text', style: TextStyle(color: Colors.black87)),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final html = _buildPrintableHtml();
            await openOrDownloadPlatformDocument(
              bytes: Uint8List.fromList(utf8.encode(html)),
              fileName: 'orbito_agenda_${DateFormat('yyyy-MM-dd').format(date)}.html',
              mimeType: 'text/html',
              forceDownload: false,
            );
            WebFocusBridge.triggerPrint();
          },
          icon: const Icon(Icons.print_rounded, size: 16, color: Colors.black87),
          label: const Text('Print / Save Sheet', style: TextStyle(color: Colors.black87)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

/// #29 Desktop/Web Split Workspace Dock (Pinned Goal or Second Brain Note alongside Planner).
class SplitWorkspaceDock extends StatefulWidget {
  final List<Goal> goals;
  final VoidCallback onClose;

  const SplitWorkspaceDock({
    super.key,
    required this.goals,
    required this.onClose,
  });

  @override
  State<SplitWorkspaceDock> createState() => _SplitWorkspaceDockState();
}

class _SplitWorkspaceDockState extends State<SplitWorkspaceDock> {
  String _mode = 'goal'; // 'goal' | 'note'
  String? _selectedGoalId;
  String? _selectedNoteId;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final notes = sl.isRegistered<NoteRepository>()
        ? sl<NoteRepository>().getAllNotes().where((n) => !n.isDeleted).toList()
        : <Note>[];

    final activeGoals = widget.goals;
    final chosenGoal = activeGoals.where((g) => g.id == _selectedGoalId).firstOrNull ??
        (activeGoals.isNotEmpty ? activeGoals.first : null);
    final chosenNote = notes.where((n) => n.id == _selectedNoteId).firstOrNull ??
        (notes.isNotEmpty ? notes.first : null);

    return Container(
      width: 340,
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
        border: Border(
          left: BorderSide(color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
            child: Row(
              children: [
                Icon(Icons.vertical_split_rounded, size: 16, color: primary),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'SPLIT REFERENCE',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.0),
                  ),
                ),
                ChoiceChip(
                  label: const Text('Goal', style: TextStyle(fontSize: 10.5)),
                  selected: _mode == 'goal',
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _mode = 'goal'),
                ),
                const SizedBox(width: 4),
                ChoiceChip(
                  label: const Text('Note', style: TextStyle(fontSize: 10.5)),
                  selected: _mode == 'note',
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _mode = 'note'),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 17),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (_mode == 'goal') ...[
                  if (chosenGoal == null)
                    const Text('No goals available to pin yet.', style: TextStyle(color: Colors.grey))
                  else ...[
                    DropdownButtonFormField<String>(
                      initialValue: chosenGoal.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pinned Goal',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: activeGoals
                          .map((g) => DropdownMenuItem(value: g.id, child: Text(g.title, overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedGoalId = v),
                    ),
                    const SizedBox(height: 12),
                    Builder(
                      builder: (_) {
                        final sum = GoalProgressLinker.computeExecutionSummaryFromStorage(chosenGoal);
                        return CalmCard(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(chosenGoal.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 4),
                              Text('${sum.effectiveProgressPercent}% • ${sum.paceForecast.badgeLabel}',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: primary)),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(value: sum.effectiveProgressPercent / 100.0),
                              const SizedBox(height: 10),
                              Text(
                                'Habits: ${sum.totalHabitHits}/${sum.totalHabitScheduledElapsed}d\nTasks: ${sum.completedTasksCount}/${sum.linkedTasks.length}\nFocus: ${sum.formattedFocusDuration}',
                                style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                              ),
                              if (chosenGoal.milestones.isNotEmpty) ...[
                                const Divider(height: 16),
                                ...chosenGoal.milestones.map((m) => Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Row(
                                        children: [
                                          Icon(
                                            m.isCompleted ? Icons.check_circle_rounded : Icons.circle_outlined,
                                            size: 14,
                                            color: m.isCompleted ? primary : Colors.grey,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              m.title,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                decoration: m.isCompleted ? TextDecoration.lineThrough : null,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ] else ...[
                  if (chosenNote == null)
                    const Text('No Second Brain notes yet.', style: TextStyle(color: Colors.grey))
                  else ...[
                    DropdownButtonFormField<String>(
                      initialValue: chosenNote.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pinned Reference Note',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: notes
                          .map((n) => DropdownMenuItem(value: n.id, child: Text(n.title, overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedNoteId = v),
                    ),
                    const SizedBox(height: 12),
                    CalmCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(chosenNote.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          SelectableText(
                            NoteFormattingHelper.stripMarkdown(chosenNote.content).isEmpty
                                ? chosenNote.content
                                : chosenNote.content,
                            style: const TextStyle(fontSize: 12, height: 1.45),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
