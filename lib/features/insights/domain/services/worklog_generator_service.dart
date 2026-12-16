import 'package:intl/intl.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../focus/domain/models/focus_session.dart';
import '../../../goals/data/repositories/goal_repository.dart';
import '../../../goals/domain/models/goal.dart';
import '../../../habits/domain/models/habit.dart';
import '../../../habits/domain/models/habit_completion.dart';
import '../../../habits/domain/services/streak_calculator.dart';
import '../../../knowledge_base/domain/models/note.dart';
import '../../../planner/domain/models/task_item.dart';

enum WorklogRangePreset {
  today('Today'),
  yesterday('Yesterday'),
  thisWeek('This Week'),
  last7Days('Last 7 Days'),
  thisMonth('This Month'),
  custom('Custom');

  final String label;
  const WorklogRangePreset(this.label);
}

enum WorklogFormat {
  todayDone("Done List"),
  slackStandup('Slack / Teams'),
  markdownBrag('Brag Sheet (.md)'),
  plainText('Plain Text');

  final String label;
  const WorklogFormat(this.label);
}

class WorklogIncludeOptions {
  final bool includeTasks;
  final bool includeUpNext;
  final bool includeHabits;
  final bool includeFocus;
  final bool includeGoals;
  final bool includeNotes;

  const WorklogIncludeOptions({
    this.includeTasks = true,
    this.includeUpNext = true,
    this.includeHabits = true,
    this.includeFocus = true,
    this.includeGoals = true,
    this.includeNotes = true,
  });

  WorklogIncludeOptions copyWith({
    bool? includeTasks,
    bool? includeUpNext,
    bool? includeHabits,
    bool? includeFocus,
    bool? includeGoals,
    bool? includeNotes,
  }) {
    return WorklogIncludeOptions(
      includeTasks: includeTasks ?? this.includeTasks,
      includeUpNext: includeUpNext ?? this.includeUpNext,
      includeHabits: includeHabits ?? this.includeHabits,
      includeFocus: includeFocus ?? this.includeFocus,
      includeGoals: includeGoals ?? this.includeGoals,
      includeNotes: includeNotes ?? this.includeNotes,
    );
  }
}

class WorklogHabitEntry {
  final Habit habit;
  final int completionsInRange;
  final int currentStreak;

  const WorklogHabitEntry({
    required this.habit,
    required this.completionsInRange,
    required this.currentStreak,
  });
}

class WorklogGoalEntry {
  final Goal goal;
  final int progressPct;
  final int milestonesCompletedInRange;

  const WorklogGoalEntry({
    required this.goal,
    required this.progressPct,
    required this.milestonesCompletedInRange,
  });
}

class WorklogSnapshot {
  final String rangeLabel;
  final DateTime startDate;
  final DateTime endDate;
  final List<TaskItem> completedTasks;
  final List<TaskItem> upNextTasks;
  final List<WorklogHabitEntry> completedHabits;
  final List<FocusSession> focusSessions;
  final List<WorklogGoalEntry> goalEntries;
  final List<Note> touchedNotes;

  const WorklogSnapshot({
    required this.rangeLabel,
    required this.startDate,
    required this.endDate,
    required this.completedTasks,
    required this.upNextTasks,
    required this.completedHabits,
    required this.focusSessions,
    required this.goalEntries,
    required this.touchedNotes,
  });

  int get totalFocusMinutes =>
      focusSessions.fold<int>(0, (sum, s) => sum + (s.actualDurationSeconds / 60).round());

  Map<String, int> get focusMinutesByCategory {
    final map = <String, int>{};
    for (final s in focusSessions) {
      final mins = (s.actualDurationSeconds / 60).round().clamp(1, 1440);
      map[s.focusCategory] = (map[s.focusCategory] ?? 0) + mins;
    }
    return map;
  }
}

/// Deterministic Standup Worklog & Brag Sheet generator supporting easy copy & paste formats.
class WorklogGeneratorService {
  static ({DateTime start, DateTime end, String label}) resolveRange(
    WorklogRangePreset preset, {
    DateTime? referenceDate,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final ref = referenceDate ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final fmt = DateFormat('MMM d, yyyy');

    switch (preset) {
      case WorklogRangePreset.today:
        return (
          start: today,
          end: today,
          label: 'Today (${DateFormat('EEE, MMM d').format(today)})',
        );
      case WorklogRangePreset.yesterday:
        final yest = today.subtract(const Duration(days: 1));
        return (
          start: yest,
          end: yest,
          label: 'Yesterday (${DateFormat('EEE, MMM d').format(yest)})',
        );
      case WorklogRangePreset.thisWeek:
        final monday = today.subtract(Duration(days: today.weekday - 1));
        return (
          start: monday,
          end: today,
          label: 'This Week (${DateFormat('MMM d').format(monday)} – ${DateFormat('MMM d').format(today)})',
        );
      case WorklogRangePreset.last7Days:
        final weekAgo = today.subtract(const Duration(days: 6));
        return (
          start: weekAgo,
          end: today,
          label: 'Last 7 Days (${DateFormat('MMM d').format(weekAgo)} – ${DateFormat('MMM d').format(today)})',
        );
      case WorklogRangePreset.thisMonth:
        final first = DateTime(today.year, today.month, 1);
        return (
          start: first,
          end: today,
          label: '${DateFormat('MMMM yyyy').format(today)} Worklog',
        );
      case WorklogRangePreset.custom:
        final s = customStart != null
            ? DateTime(customStart.year, customStart.month, customStart.day)
            : today;
        final e = customEnd != null
            ? DateTime(customEnd.year, customEnd.month, customEnd.day)
            : s;
        final orderedStart = s.isAfter(e) ? e : s;
        final orderedEnd = s.isAfter(e) ? s : e;
        return (
          start: orderedStart,
          end: orderedEnd,
          label: orderedStart == orderedEnd
              ? fmt.format(orderedStart)
              : '${DateFormat('MMM d').format(orderedStart)} – ${fmt.format(orderedEnd)}',
        );
    }
  }

  static WorklogSnapshot collectFromApp({
    required WorklogRangePreset preset,
    DateTime? referenceDate,
    DateTime? customStart,
    DateTime? customEnd,
    LocalStorageService? storageOverride,
  }) {
    final storage = storageOverride ??
        (sl.isRegistered<LocalStorageService>() ? sl<LocalStorageService>() : null);
    if (storage == null) {
      final resolved = resolveRange(
        preset,
        referenceDate: referenceDate,
        customStart: customStart,
        customEnd: customEnd,
      );
      return WorklogSnapshot(
        rangeLabel: resolved.label,
        startDate: resolved.start,
        endDate: resolved.end,
        completedTasks: const [],
        upNextTasks: const [],
        completedHabits: const [],
        focusSessions: const [],
        goalEntries: const [],
        touchedNotes: const [],
      );
    }

    final tasks = storage.getAllTasks().map(TaskItem.fromMap).toList();
    final habits = storage.getAllHabits().map(Habit.fromMap).toList();
    final completions = storage.getAllCompletions().map(HabitCompletion.fromMap).toList();
    final sessions = storage.getAllFocusSessions().map(FocusSession.fromMap).toList();
    final notes = storage.getAllNotes().map(Note.fromMap).toList();
    final goals = sl.isRegistered<GoalRepository>()
        ? sl<GoalRepository>().getAllGoals()
        : storage.getAllGoals().map(Goal.fromMap).toList();

    return collect(
      preset: preset,
      referenceDate: referenceDate,
      customStart: customStart,
      customEnd: customEnd,
      tasks: tasks,
      habits: habits,
      completions: completions,
      sessions: sessions,
      goals: goals,
      notes: notes,
    );
  }

  static WorklogSnapshot collect({
    required WorklogRangePreset preset,
    DateTime? referenceDate,
    DateTime? customStart,
    DateTime? customEnd,
    required List<TaskItem> tasks,
    required List<Habit> habits,
    required List<HabitCompletion> completions,
    required List<FocusSession> sessions,
    required List<Goal> goals,
    required List<Note> notes,
  }) {
    final resolved = resolveRange(
      preset,
      referenceDate: referenceDate,
      customStart: customStart,
      customEnd: customEnd,
    );
    final start = resolved.start;
    final endInclusive = DateTime(resolved.end.year, resolved.end.month, resolved.end.day, 23, 59, 59);
    final ref = referenceDate ?? DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(ref);

    bool inDateRange(DateTime? dt) {
      if (dt == null) return false;
      return !dt.isBefore(start) && !dt.isAfter(endInclusive);
    }

    bool dateStrInRange(String dateStr) {
      final parsed = DateTime.tryParse(dateStr);
      if (parsed == null) return false;
      final normalized = DateTime(parsed.year, parsed.month, parsed.day);
      return !normalized.isBefore(start) && !normalized.isAfter(resolved.end);
    }

    final completedTasks = tasks.where((t) {
      if (!t.isCompleted) return false;
      if (t.completedAt != null) {
        return inDateRange(t.completedAt);
      }
      return dateStrInRange(t.plannedDate);
    }).toList()
      ..sort((a, b) {
        final ca = a.completedAt ?? a.createdAt;
        final cb = b.completedAt ?? b.createdAt;
        return cb.compareTo(ca);
      });

    final upNextTasks = tasks
        .where((t) => !t.isCompleted && t.plannedDate == todayStr)
        .toList()
      ..sort((a, b) => b.priority.index.compareTo(a.priority.index));

    // Habit completions in range
    final compByHabit = <String, List<HabitCompletion>>{};
    for (final c in completions) {
      compByHabit.putIfAbsent(c.habitId, () => []).add(c);
    }
    final completedHabits = <WorklogHabitEntry>[];
    for (final h in habits) {
      final hComps = compByHabit[h.id] ?? const [];
      final rangeDoneCount = hComps
          .where((c) => c.status == 'completed' && dateStrInRange(c.completionDate))
          .length;
      if (rangeDoneCount > 0) {
        final streak = StreakCalculator.calculateCurrentStreak(habit: h, completions: hComps);
        completedHabits.add(
          WorklogHabitEntry(
            habit: h,
            completionsInRange: rangeDoneCount,
            currentStreak: streak,
          ),
        );
      }
    }
    completedHabits.sort((a, b) => b.completionsInRange.compareTo(a.completionsInRange));

    final focusInRange = sessions
        .where((s) => s.isCompleted && (inDateRange(s.completedAt) || dateStrInRange(s.sessionDate)))
        .toList()
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));

    final goalEntries = <WorklogGoalEntry>[];
    for (final g in goals) {
      final touchedInRange = inDateRange(g.updatedAt);
      final completedMilestones = g.milestones.where((m) => m.isCompleted).length;
      final pct = g.calculateEffectiveProgress();
      if (g.status == GoalStatus.active || (g.status == GoalStatus.completed && touchedInRange)) {
        goalEntries.add(
          WorklogGoalEntry(
            goal: g,
            progressPct: pct,
            milestonesCompletedInRange: touchedInRange ? completedMilestones : 0,
          ),
        );
      }
    }

    final touchedNotes = notes
        .where((n) => inDateRange(n.updatedAt) || inDateRange(n.createdAt))
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    return WorklogSnapshot(
      rangeLabel: resolved.label,
      startDate: start,
      endDate: resolved.end,
      completedTasks: completedTasks,
      upNextTasks: upNextTasks,
      completedHabits: completedHabits,
      focusSessions: focusInRange,
      goalEntries: goalEntries,
      touchedNotes: touchedNotes,
    );
  }

  /// Copies cleanly formatted completed tasks list only (bullet lines ready to paste).
  static String formatCompletedTasksOnly(WorklogSnapshot snap) {
    if (snap.completedTasks.isEmpty) {
      return 'No tasks completed for ${snap.rangeLabel}.';
    }
    final sb = StringBuffer();
    sb.writeln('Completed Tasks — ${snap.rangeLabel} (${snap.completedTasks.length})');
    for (final t in snap.completedTasks) {
      final mins = t.actualDurationMinutes ?? t.estimatedDurationMinutes;
      final prio = (t.priority == Priority.urgent || t.priority == Priority.high)
          ? ' [${t.priority.displayName.toUpperCase()}]'
          : '';
      final timeTag = mins > 0 ? ' (${mins}m)' : '';
      sb.writeln('• ${t.title}$prio [${t.category}]$timeTag');
    }
    return sb.toString().trimRight();
  }

  static String formatWorklog(
    WorklogSnapshot snap, {
    required WorklogFormat format,
    WorklogIncludeOptions options = const WorklogIncludeOptions(),
  }) {
    switch (format) {
      case WorklogFormat.todayDone:
        return _formatTodayDone(snap, options);
      case WorklogFormat.slackStandup:
        return _formatSlackStandup(snap, options);
      case WorklogFormat.markdownBrag:
        return _formatMarkdownBrag(snap, options);
      case WorklogFormat.plainText:
        return _formatPlainText(snap, options);
    }
  }

  static String _formatDuration(int minutes) {
    if (minutes <= 0) return '0m';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  static String _taskLine(TaskItem t, {String bullet = '✓', bool boldTitle = false}) {
    final title = boldTitle ? '**${t.title}**' : t.title;
    final meta = <String>[t.category];
    if (t.actualDurationMinutes != null && t.actualDurationMinutes! > 0) {
      meta.add('${t.actualDurationMinutes}m logged');
    } else if (t.estimatedDurationMinutes > 0) {
      meta.add('${t.estimatedDurationMinutes}m');
    }
    if (t.priority == Priority.urgent || t.priority == Priority.high) {
      meta.add(t.priority.displayName);
    }
    return '$bullet $title (${meta.join(' • ')})';
  }

  static String _formatTodayDone(WorklogSnapshot snap, WorklogIncludeOptions opts) {
    final sb = StringBuffer();
    sb.writeln('✅ Orbito Worklog — ${snap.rangeLabel}');
    sb.writeln();

    if (opts.includeTasks) {
      sb.writeln('Completed Tasks (${snap.completedTasks.length}):');
      if (snap.completedTasks.isEmpty) {
        sb.writeln('• None recorded in this range yet');
      } else {
        for (final t in snap.completedTasks) {
          sb.writeln(_taskLine(t, bullet: '✓'));
        }
      }
      sb.writeln();
    }

    if (opts.includeFocus && snap.focusSessions.isNotEmpty) {
      sb.writeln('Deep Focus (${snap.focusSessions.length} sessions • ${_formatDuration(snap.totalFocusMinutes)}):');
      for (final s in snap.focusSessions.take(8)) {
        final modeLabel = s.subMode == FocusSubMode.openFlowStopwatch ? 'Stopwatch' : s.mode.displayName;
        sb.writeln('• ${s.taskTitle} — ${s.focusedMinutes}m ($modeLabel • ${s.focusCategory})');
      }
      sb.writeln();
    }

    if (opts.includeHabits && snap.completedHabits.isNotEmpty) {
      sb.writeln('Habits Completed (${snap.completedHabits.length}):');
      for (final h in snap.completedHabits) {
        final streak = h.currentStreak > 0 ? ' • ${h.currentStreak}d streak' : '';
        sb.writeln('• ${h.habit.title} (${h.completionsInRange}×$streak)');
      }
      sb.writeln();
    }

    if (opts.includeGoals && snap.goalEntries.isNotEmpty) {
      sb.writeln('Goals Momentum:');
      for (final g in snap.goalEntries.take(5)) {
        final mLabel = g.milestonesCompletedInRange > 0
            ? ' (+${g.milestonesCompletedInRange} milestone)'
            : '';
        sb.writeln('• ${g.goal.title}: ${g.progressPct}%$mLabel');
      }
      sb.writeln();
    }

    if (opts.includeNotes && snap.touchedNotes.isNotEmpty) {
      sb.writeln('Notes Captured / Updated (${snap.touchedNotes.length}):');
      for (final n in snap.touchedNotes.take(6)) {
        sb.writeln('• ${n.title}');
      }
      sb.writeln();
    }

    return sb.toString().trim();
  }

  static String _formatSlackStandup(WorklogSnapshot snap, WorklogIncludeOptions opts) {
    final sb = StringBuffer();
    sb.writeln('*Daily Update — ${snap.rangeLabel}*');
    sb.writeln();

    if (opts.includeTasks || opts.includeFocus) {
      sb.writeln('*Done:*');
      if (opts.includeTasks) {
        if (snap.completedTasks.isEmpty) {
          sb.writeln('• No tasks marked completed yet');
        } else {
          for (final t in snap.completedTasks) {
            sb.writeln(_taskLine(t, bullet: '•'));
          }
        }
      }
      if (opts.includeFocus && snap.totalFocusMinutes > 0) {
        sb.writeln('• Logged ${_formatDuration(snap.totalFocusMinutes)} across ${snap.focusSessions.length} deep focus blocks');
      }
      sb.writeln();
    }

    if (opts.includeUpNext) {
      sb.writeln('*Up Next:*');
      if (snap.upNextTasks.isEmpty) {
        sb.writeln('• All queued priorities cleared for today');
      } else {
        for (final t in snap.upNextTasks.take(5)) {
          sb.writeln('• ${t.title} (${t.priority.displayName})');
        }
      }
      sb.writeln();
    }

    if (opts.includeHabits && snap.completedHabits.isNotEmpty) {
      sb.writeln('*Routines & Habits:* ${snap.completedHabits.map((h) => h.habit.title).join(', ')}');
    }
    if (opts.includeGoals && snap.goalEntries.isNotEmpty) {
      sb.writeln('*Goals Active:* ${snap.goalEntries.take(3).map((g) => '${g.goal.title} (${g.progressPct}%)').join(' • ')}');
    }

    return sb.toString().trim();
  }

  static String _formatMarkdownBrag(WorklogSnapshot snap, WorklogIncludeOptions opts) {
    final sb = StringBuffer();
    sb.writeln('# Brag Sheet & Worklog — ${snap.rangeLabel}');
    sb.writeln();
    sb.writeln(
      '> **Summary:** ${snap.completedTasks.length} tasks shipped • '
      '${_formatDuration(snap.totalFocusMinutes)} deep focus • '
      '${snap.completedHabits.length} habits reinforced • '
      '${snap.touchedNotes.length} knowledge notes',
    );
    sb.writeln();

    if (opts.includeTasks) {
      sb.writeln('## Key Deliverables & Completed Tasks');
      if (snap.completedTasks.isEmpty) {
        sb.writeln('- _No completed tasks logged in this range._');
      } else {
        for (final t in snap.completedTasks) {
          sb.writeln(_taskLine(t, bullet: '-', boldTitle: true));
        }
      }
      sb.writeln();
    }

    if (opts.includeFocus) {
      sb.writeln('## Deep Work & Focus Breakdown');
      if (snap.focusSessions.isEmpty) {
        sb.writeln('- _No completed focus sessions in this range._');
      } else {
        final byCat = snap.focusMinutesByCategory.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        if (byCat.isNotEmpty) {
          sb.writeln('- **By Category:** ${byCat.map((e) => '${e.key} (${_formatDuration(e.value)})').join(' • ')}');
        }
        for (final s in snap.focusSessions.take(10)) {
          sb.writeln('- **${s.taskTitle}** — ${s.focusedMinutes}m (${s.focusCategory}, ${s.achievedTagName})');
        }
      }
      sb.writeln();
    }

    if (opts.includeGoals && snap.goalEntries.isNotEmpty) {
      sb.writeln('## Strategic Goals & Milestones');
      for (final g in snap.goalEntries) {
        final mNote = g.milestonesCompletedInRange > 0
            ? ' • ${g.milestonesCompletedInRange} milestone(s) checked off'
            : '';
        sb.writeln('- **${g.goal.title}** — ${g.progressPct}%$mNote');
      }
      sb.writeln();
    }

    if (opts.includeHabits && snap.completedHabits.isNotEmpty) {
      sb.writeln('## Habits & Consistency');
      for (final h in snap.completedHabits) {
        sb.writeln('- **${h.habit.title}** — ${h.completionsInRange} completion(s) (${h.currentStreak}d current streak)');
      }
      sb.writeln();
    }

    if (opts.includeNotes && snap.touchedNotes.isNotEmpty) {
      sb.writeln('## Second Brain Notes');
      for (final n in snap.touchedNotes.take(8)) {
        sb.writeln('- [[${n.title}]] (${n.noteType.displayName})');
      }
      sb.writeln();
    }

    if (opts.includeUpNext && snap.upNextTasks.isNotEmpty) {
      sb.writeln('## Next Up');
      for (final t in snap.upNextTasks.take(5)) {
        sb.writeln('- [ ] ${t.title}');
      }
    }

    return sb.toString().trim();
  }

  static String _formatPlainText(WorklogSnapshot snap, WorklogIncludeOptions opts) {
    final sb = StringBuffer();
    sb.writeln('ORBITO WORKLOG - ${snap.rangeLabel}');
    sb.writeln('=' * 42);

    if (opts.includeTasks) {
      sb.writeln('COMPLETED TASKS (${snap.completedTasks.length}):');
      if (snap.completedTasks.isEmpty) {
        sb.writeln('  None recorded.');
      } else {
        for (final t in snap.completedTasks) {
          sb.writeln('  ${_taskLine(t, bullet: '-')}');
        }
      }
      sb.writeln();
    }

    if (opts.includeFocus && snap.focusSessions.isNotEmpty) {
      sb.writeln('DEEP FOCUS (${_formatDuration(snap.totalFocusMinutes)} across ${snap.focusSessions.length} sessions):');
      for (final s in snap.focusSessions.take(8)) {
        sb.writeln('  - ${s.taskTitle}: ${s.focusedMinutes}m [${s.focusCategory}]');
      }
      sb.writeln();
    }

    if (opts.includeHabits && snap.completedHabits.isNotEmpty) {
      sb.writeln('HABITS DONE (${snap.completedHabits.length}):');
      for (final h in snap.completedHabits) {
        sb.writeln('  - ${h.habit.title} (${h.completionsInRange}x)');
      }
      sb.writeln();
    }

    if (opts.includeGoals && snap.goalEntries.isNotEmpty) {
      sb.writeln('GOALS:');
      for (final g in snap.goalEntries.take(5)) {
        sb.writeln('  - ${g.goal.title}: ${g.progressPct}%');
      }
      sb.writeln();
    }

    if (opts.includeNotes && snap.touchedNotes.isNotEmpty) {
      sb.writeln('NOTES UPDATED:');
      for (final n in snap.touchedNotes.take(6)) {
        sb.writeln('  - ${n.title}');
      }
      sb.writeln();
    }

    if (opts.includeUpNext && snap.upNextTasks.isNotEmpty) {
      sb.writeln('UP NEXT:');
      for (final t in snap.upNextTasks.take(5)) {
        sb.writeln('  [ ] ${t.title}');
      }
    }

    return sb.toString().trim();
  }
}
