import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/home_widget_service.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/domain/services/focus_gamification_engine.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/progress/domain/models/progress_snapshot.dart';
import 'package:orbito/features/progress/domain/services/progress_tracker_engine.dart';
import 'package:orbito/shared/models/common_enums.dart';

/// Live visual preview matching Orbito's Android home-screen widget layouts.
class AndroidWidgetPreviewCard extends StatelessWidget {
  final String providerName;

  const AndroidWidgetPreviewCard({super.key, required this.providerName});

  static const Color _lightBg = Color(0xFFFAF8F5);
  static const Color _lightBorder = Color(0xFFE2DDD3);
  static const Color _lightText = Color(0xFF1C1F1D);
  static const Color _lightMuted = Color(0xFF646B66);
  static const Color _primary = Color(0xFF3D5A45);
  static const Color _darkBg = Color(0xFF121514);
  static const Color _darkBorder = Color(0xFF2C3831);
  static const Color _sage = Color(0xFF8EAA97);
  static const Color _amber = Color(0xFFD4A253);

  @override
  Widget build(BuildContext context) {
    final storage =
        sl.isRegistered<LocalStorageService>() ? sl<LocalStorageService>() : null;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final tasks = storage == null
        ? <TaskItem>[]
        : storage.getTasksForDate(today).map((t) => TaskItem.fromMap(t)).toList();
    final habits = storage == null
        ? <Habit>[]
        : storage
            .getAllHabits()
            .map((h) => Habit.fromMap(h))
            .where((h) => h.isActive)
            .toList();
    final completions = storage == null
        ? <HabitCompletion>[]
        : storage
            .getCompletionsForDate(today)
            .map((c) => HabitCompletion.fromMap(c))
            .toList();

    switch (providerName) {
      case HomeWidgetService.quickCaptureWidgetProvider:
        final dateLabel = DateFormat('EEE, MMM d').format(DateTime.now()).toUpperCase();
        final morningDone = storage?.getMorningStartup(today)?['is_completed'] == true;
        final eveningDone = storage?.getEveningShutdown(today)?['is_completed'] == true;
        return _frame(
          dark: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header('ORBITO • QUICK ACTION', dateLabel, dark: false),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _pill(
                      '+ Capture Task / Thought',
                      _primary,
                      Colors.white,
                      icon: Icons.add,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _pill(
                      morningDone ? 'Morning ✓' : 'Morning ○',
                      const Color(0xFFEFECE5),
                      _lightText,
                      borderColor: const Color(0xFFDDD7CB),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _pill(
                      eveningDone ? 'Evening ✓' : 'Evening ○',
                      const Color(0xFFEFECE5),
                      _lightText,
                      borderColor: const Color(0xFFDDD7CB),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _pill(
                      'Voice Mic',
                      const Color(0xFFEFECE5),
                      _primary,
                      borderColor: const Color(0xFFDDD7CB),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

      case HomeWidgetService.habitWidgetProvider:
        final doneIds = completions.where((c) => c.isCompleted).map((c) => c.habitId).toSet();
        final doneCount = habits.where((h) => doneIds.contains(h.id)).length;
        final items = habits.isNotEmpty
            ? habits.take(3).map((h) => '${doneIds.contains(h.id) ? "✓" : "○"}  ${h.title}').toList()
            : ['✓  Morning Walk [Morning]', '○  Deep Work Block [Morning]', '○  Evening Reflection [Evening]'];
        final countLabel = habits.isNotEmpty ? '$doneCount of ${habits.length} Done' : '1 of 3 Done';
        final ratio = habits.isNotEmpty ? (doneCount / habits.length) : 0.33;
        return _listPreview(
          header: 'ORBITO • HABITS',
          rightLabel: countLabel,
          progress: ratio,
          rows: items,
        );

      case HomeWidgetService.tasksWidgetProvider:
        final doneCount = tasks.where((t) => t.isCompleted).length;
        final items = tasks.isNotEmpty
            ? List.generate(
                tasks.take(3).length,
                (i) => '${tasks[i].isCompleted ? "✓" : "○"}  ${i + 1}. ${tasks[i].title}',
              )
            : [
                '○  1. Review system design [Morning]',
                '○  2. Ship sprint milestone [Afternoon]',
                '✓  3. Sync daily goals [Morning]',
              ];
        final countLabel = tasks.isNotEmpty ? '$doneCount/${tasks.length} Done' : '1/3 Done';
        final ratio = tasks.isNotEmpty ? (doneCount / tasks.length) : 0.33;
        return _listPreview(
          header: 'ORBITO • PRIORITIES',
          rightLabel: countLabel,
          progress: ratio,
          rows: items,
        );

      case HomeWidgetService.focusWidgetProvider:
        final sessions = storage == null
            ? <FocusSession>[]
            : storage.getAllFocusSessions().map((m) => FocusSession.fromMap(m)).toList();
        final summary = FocusAnalyticsEngine.summarize(sessions: sessions);
        final quota = AppPreferencesController().dailyFocusQuotaMinutes;
        final mins = sessions.isNotEmpty ? summary.today.totalMinutes : 50;
        final pct = ((mins / quota) * 100).round().clamp(0, 999);
        return _frame(
          dark: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(
                'FOCUS CENTRE',
                'Lv.${summary.rankProfile.level} ${summary.rankProfile.rankTitle}',
                dark: true,
                rightColor: _amber,
                showRefresh: true,
              ),
              const SizedBox(height: 4),
              Text(
                sessions.isNotEmpty ? 'Today ${summary.today.formattedDuration}' : 'Today 50m',
                style: const TextStyle(
                  color: Color(0xFFEAECE9),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Week ${summary.thisWeek.formattedDuration} • ${summary.currentDayStreak}d streak',
                style: const TextStyle(color: Color(0xFF9AA69E), fontSize: 10.5),
              ),
              Text(
                '$pct% of ${quota}m quota',
                style: const TextStyle(color: _sage, fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _pill('Pomodoro', _sage, const Color(0xFF0C100D))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _pill(
                      'Focus Own',
                      const Color(0xFF1B231F),
                      const Color(0xFFEAECE9),
                      borderColor: _darkBorder,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

      case HomeWidgetService.readinessWidgetProvider:
        final doneTasks = tasks.where((t) => t.isCompleted).length;
        final doneHabits = habits.where((h) => completions.any((c) => c.habitId == h.id && c.isCompleted)).length;
        final scoreText = (tasks.isEmpty && habits.isEmpty) ? '84%' : '${(((doneTasks + doneHabits) / ((tasks.length + habits.length).clamp(1, 99))) * 100).round()}%';
        final nextLine = tasks.any((t) => !t.isCompleted)
            ? 'Next: ${tasks.firstWhere((t) => !t.isCompleted).title}'
            : 'Next: Deep focus sprint';
        return _frame(
          dark: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'ORBITO • TELEMETRY',
                      style: TextStyle(color: _sage, fontSize: 9.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Text(
                    'READY',
                    style: TextStyle(color: _amber, fontSize: 9.5, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF151D19),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _sage),
                    ),
                    child: const Text(
                      'FOCUS',
                      style: TextStyle(color: _sage, fontSize: 9, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    scoreText,
                    style: const TextStyle(
                      color: Color(0xFFEAECE9),
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      nextLine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFEAECE9),
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Tasks $doneTasks/${tasks.length} • Habits $doneHabits/${habits.length} • Focus 0m',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF9AA69E), fontSize: 10.5),
              ),
            ],
          ),
        );

      case HomeWidgetService.goalsWidgetProvider:
        final goals = storage == null
            ? <Goal>[]
            : storage.getAllGoals().map((g) => Goal.fromMap(g)).toList();
        final g1 = goals.isNotEmpty ? goals[0] : null;
        final g2 = goals.length > 1 ? goals[1] : null;
        return _frame(
          dark: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(
                'ORBITO • STRATEGIC GOALS',
                goals.isNotEmpty ? '${goals.length} Active Trajectory' : '2 Active Trajectory',
                dark: false,
              ),
              const Divider(height: 12, color: Color(0xFFE8E3DA)),
              _goalRow(
                g1?.title ?? 'Ship Mobile Release',
                g1 != null ? '${g1.calculateEffectiveProgress()}%' : '65%',
                g1 != null ? '${g1.timeframe.displayName} trajectory' : 'Next: Verify production build',
                _primary,
              ),
              const SizedBox(height: 6),
              _goalRow(
                g2?.title ?? 'Deep Focus Consistency',
                g2 != null ? '${g2.calculateEffectiveProgress()}%' : '40%',
                g2 != null ? '${g2.timeframe.displayName} trajectory' : 'Next: Complete 10h this week',
                const Color(0xFFC47B2B),
              ),
            ],
          ),
        );

      case HomeWidgetService.consistencyWidgetProvider:
        const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
        return _frame(
          dark: false,
          child: Column(
            children: [
              _header(
                'ORBITO • CONSISTENCY',
                '6 DAYS STREAK',
                dark: false,
                rightColor: const Color(0xFFC47B2B),
              ),
              const SizedBox(height: 8),
              Row(
                children: List.generate(7, (idx) {
                  final filled = idx < 6;
                  return Expanded(
                    child: Column(
                      children: [
                        Text(days[idx], style: const TextStyle(color: _lightMuted, fontSize: 9.5)),
                        const SizedBox(height: 2),
                        Text(
                          filled ? '●' : '○',
                          style: TextStyle(
                            color: filled ? _primary : _lightMuted,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
              const SizedBox(height: 6),
              const Text(
                '6 of 7 days completed this week',
                style: TextStyle(color: _lightMuted, fontSize: 10.5),
              ),
            ],
          ),
        );

      case HomeWidgetService.noteWidgetProvider:
        final notes = storage == null
            ? <Note>[]
            : storage.getAllNotes().map((n) => Note.fromMap(n)).toList();
        final latest = notes.isNotEmpty ? notes.first : null;
        return _frame(
          dark: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(
                'ORBITO • SECOND BRAIN',
                latest != null && latest.tags.isNotEmpty ? '#${latest.tags.first}' : '#architecture',
                dark: false,
                rightColor: const Color(0xFF5B6A82),
              ),
              const Divider(height: 12, color: Color(0xFFE8E3DA)),
              Text(
                latest?.title ?? 'System Architecture Notes',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _lightText,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                latest?.content ?? 'Tap to open and capture your second brain notes and architectures.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _lightMuted, fontSize: 11),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tap to open Notes',
                style: TextStyle(color: Color(0xFF959C97), fontSize: 9.5),
              ),
            ],
          ),
        );

      case HomeWidgetService.momentumWidgetProvider:
      case HomeWidgetService.radarWidgetProvider:
      case HomeWidgetService.goalBurnupWidgetProvider:
      case HomeWidgetService.workloadWidgetProvider:
      case HomeWidgetService.dayFlowWidgetProvider:
      case HomeWidgetService.orbitRingsWidgetProvider:
      case HomeWidgetService.progressHubWidgetProvider:
        final snapshot = storage != null
            ? ProgressTrackerEngine.computeFromStorage(storage)
            : ProgressTrackerEngine.compute(
                tasks: tasks,
                habits: habits,
                completions: completions,
                focusSessions: const [],
                goals: const [],
                notes: const [],
              );
        return _SpatialProgressWidgetPreview(
          providerName: providerName,
          snapshot: snapshot,
        );

      case HomeWidgetService.readLaterWidgetProvider:
      default:
        return _frame(
          dark: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(
                'ORBITO • READ LATER',
                '5-min read',
                dark: false,
                rightColor: const Color(0xFF4C759A),
              ),
              const Divider(height: 12, color: Color(0xFFE8E3DA)),
              const Text(
                '#reading_list #engineering',
                style: TextStyle(color: Color(0xFF5B6A82), fontSize: 10.5),
              ),
              const SizedBox(height: 2),
              const Text(
                'Kubernetes Ingress Architectures',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _lightText,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Saved earlier • Tap to open and read',
                style: TextStyle(color: _lightMuted, fontSize: 10.5),
              ),
            ],
          ),
        );
    }
  }

  Widget _frame({required bool dark, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? _darkBg : _lightBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: dark ? _darkBorder : _lightBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.28 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _header(
    String title,
    String rightLabel, {
    required bool dark,
    Color? rightColor,
    bool showRefresh = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: dark ? _sage : _primary,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          flex: 0,
          child: Text(
            rightLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: rightColor ?? (dark ? const Color(0xFF9AA69E) : _lightMuted),
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (showRefresh) ...[
          const SizedBox(width: 6),
          Text(
            '↻',
            style: TextStyle(
              color: dark ? _sage : _primary,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ],
    );
  }

  Widget _pill(
    String text,
    Color bg,
    Color fg, {
    Color? borderColor,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: borderColor != null ? Border.all(color: borderColor) : null,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _listPreview({
    required String header,
    required String rightLabel,
    required double progress,
    required List<String> rows,
  }) {
    return _frame(
      dark: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(header, rightLabel, dark: false, showRefresh: true),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: const Color(0xFFE8E3DA),
              valueColor: const AlwaysStoppedAnimation<Color>(_primary),
            ),
          ),
          const SizedBox(height: 6),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                r,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _lightText, fontSize: 11.5),
              ),
            ),
        ],
      ),
    );
  }

  Widget _goalRow(String title, String pct, String milestone, Color pctColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _lightText,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              pct,
              style: TextStyle(color: pctColor, fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        Text(
          milestone,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _lightMuted, fontSize: 10),
        ),
      ],
    );
  }
}

class _SpatialProgressWidgetPreview extends StatelessWidget {
  final String providerName;
  final ProgressSnapshot snapshot;

  const _SpatialProgressWidgetPreview({
    required this.providerName,
    required this.snapshot,
  });

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final todayRing = s.orbitRingsWeek.last;

    String tag = 'ORBITO • PROGRESS';
    String badge = 'LIVE';
    Color badgeColor = const Color(0xFF34D399);
    String title = 'Momentum Curve';
    String metric = '${s.currentMomentumScore}/100';
    Color metricColor = const Color(0xFF38BDF8);
    String footer = 'Tap to open Insights Progress Hub';

    switch (providerName) {
      case HomeWidgetService.momentumWidgetProvider:
        tag = 'ORBITO • MOMENTUM';
        badge =
            '${s.momentumDeltaPercent >= 0 ? '+' : ''}${s.momentumDeltaPercent}%';
        badgeColor = s.momentumDeltaPercent >= 0
            ? const Color(0xFF34D399)
            : const Color(0xFFFBBF24);
        title = 'Unified Momentum (30D)';
        metric = '${s.currentMomentumScore}/100';
        footer = '30D curve across Focus, Habits & Tasks';
        break;
      case HomeWidgetService.radarWidgetProvider:
        tag = 'ORBITO • BALANCE RADAR';
        badge = '${s.balanceDelta >= 0 ? '+' : ''}${s.balanceDelta} vs prev';
        title = '6-Axis Life Orbit';
        metric = '${s.balanceScore}%';
        metricColor = const Color(0xFF818CF8);
        footer = 'Focus • Habits • Tasks • Goals • Routines • Notes';
        break;
      case HomeWidgetService.goalBurnupWidgetProvider:
        final g = s.goalBurnups.isNotEmpty ? s.goalBurnups.first : null;
        tag = 'ORBITO • GOAL BURNUP';
        badge = g?.statusLabel ?? 'Ready';
        badgeColor = (g?.isAheadOrOnTrack ?? true)
            ? const Color(0xFF34D399)
            : const Color(0xFFFBBF24);
        title = g?.title ?? 'Strategic Goal Burnup';
        metric = '${g?.actualPercent ?? 0}%';
        metricColor = badgeColor;
        footer = g != null
            ? '${g.horizonLabel} • Ideal ${g.idealPercent}%'
            : 'Add a Goal in Planner to track burnup';
        break;
      case HomeWidgetService.workloadWidgetProvider:
        tag = 'ORBITO • WORKLOAD REALITY';
        badge = '7 DAYS';
        badgeColor = const Color(0xFF38BDF8);
        title = 'Planned vs. Completed';
        metric = '${s.workloadRealityPercent}%';
        footer = 'Grey = Planned • Cyan = Done • Amber = Heavy';
        break;
      case HomeWidgetService.dayFlowWidgetProvider:
        final pct = s.dayFlowFocusShares[s.peakFocusWindow] ?? 0;
        tag = 'ORBITO • DAY-FLOW';
        badge = '14D STREAM';
        badgeColor = const Color(0xFFFBBF24);
        title = 'Energy by Time of Day';
        metric = '${s.peakFocusWindow.displayName} ($pct%)';
        metricColor = const Color(0xFFFBBF24);
        footer = 'Morning • Afternoon • Evening • Night';
        break;
      case HomeWidgetService.orbitRingsWidgetProvider:
        tag = 'ORBITO • ORBIT RINGS';
        badge = '${s.orbitRingsStreak}d streak';
        title = '${s.closedDaysThisWeek}/7 Full Orbits';
        metric = '${todayRing.focusMinutes}m/${todayRing.focusQuotaMinutes}m';
        footer =
            'Habits ${todayRing.habitsDone}/${todayRing.habitsTotal} • Tasks ${todayRing.tasksDone}/${todayRing.tasksTarget}';
        break;
      case HomeWidgetService.progressHubWidgetProvider:
        tag = 'ORBITO • PROGRESS HUB';
        badge =
            '${s.momentumDeltaPercent >= 0 ? '+' : ''}${s.momentumDeltaPercent}% • ${s.orbitRingsStreak}d';
        title = 'Rings + Momentum + Balance';
        metric = '${s.currentMomentumScore}';
        footer = 'Balance ${s.balanceScore}% • Goal: ${s.goalLeadLabel}';
        break;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1422),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF283548)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tag,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF38BDF8),
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              Text(
                badge,
                style: TextStyle(
                  color: badgeColor,
                  fontSize: 9.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                '↻',
                style: TextStyle(
                  color: Color(0xFF38BDF8),
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFF8FAFC),
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                metric,
                style: TextStyle(
                  color: metricColor,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 68,
            width: double.infinity,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _MiniProgressChartPainter(
                  providerName: providerName,
                  snapshot: s,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            footer,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 9.5),
          ),
        ],
      ),
    );
  }
}

class _MiniProgressChartPainter extends CustomPainter {
  final String providerName;
  final ProgressSnapshot snapshot;

  const _MiniProgressChartPainter({
    required this.providerName,
    required this.snapshot,
  });

  @override
  void paint(Canvas canvas, Size size) {
    switch (providerName) {
      case HomeWidgetService.momentumWidgetProvider:
        final pts = snapshot
            .momentumForRange(30)
            .map((e) => e.momentumScore.toDouble())
            .toList();
        _drawSpark(canvas, size, pts, const Color(0xFF38BDF8));
        break;
      case HomeWidgetService.radarWidgetProvider:
        _drawMiniRadar(canvas, size);
        break;
      case HomeWidgetService.goalBurnupWidgetProvider:
        final g = snapshot.goalBurnups.isNotEmpty
            ? snapshot.goalBurnups.first
            : null;
        final pts = g?.actualSteps ?? [0, 12, 24, 38, 52, 64, 72];
        final col = (g?.isAheadOrOnTrack ?? true)
            ? const Color(0xFF34D399)
            : const Color(0xFFFBBF24);
        canvas.drawLine(
          Offset(4, size.height - 4),
          Offset(size.width - 4, size.height - ((g?.idealPercent ?? 60) / 100) * (size.height - 8) - 4),
          Paint()
            ..color = const Color(0xFF94A3B8)
            ..strokeWidth = 1.4,
        );
        _drawSpark(canvas, size, pts, col);
        break;
      case HomeWidgetService.workloadWidgetProvider:
        _drawMiniWorkload(canvas, size);
        break;
      case HomeWidgetService.dayFlowWidgetProvider:
        _drawMiniDayFlow(canvas, size);
        break;
      case HomeWidgetService.orbitRingsWidgetProvider:
        _drawMiniRingsStrip(canvas, size);
        break;
      case HomeWidgetService.progressHubWidgetProvider:
      default:
        final ringArea = Size(size.height, size.height);
        _drawRingsOnly(canvas, ringArea, snapshot.orbitRingsWeek.last);
        canvas.save();
        canvas.translate(size.height + 10, 0);
        _drawSpark(
          canvas,
          Size(math.max(20, size.width - size.height - 10), size.height),
          snapshot.momentumForRange(14).map((e) => e.momentumScore.toDouble()).toList(),
          const Color(0xFF38BDF8),
        );
        canvas.restore();
        break;
    }
  }

  void _drawSpark(Canvas canvas, Size size, List<double> pts, Color col) {
    final values = pts.any((v) => v > 0) ? pts : [38.0, 48.0, 45.0, 62.0, 74.0];
    final maxV = values.fold<double>(100, math.max);
    final path = Path();
    for (int i = 0; i < values.length; i++) {
      final x = 4 + (i / math.max(1, values.length - 1)) * (size.width - 8);
      final y = size.height - 4 - (values[i] / maxV) * (size.height - 8);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = col
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawMiniRadar(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.25, size.height / 2);
    final r = (size.height / 2) - 4;
    final n = snapshot.balanceAxes.length;
    if (n < 3) return;
    final path = Path();
    for (int i = 0; i < n; i++) {
      final ang = -math.pi / 2 + (i * 2 * math.pi / n);
      final v = snapshot.balanceAxes[i].currentScore.clamp(15.0, 100.0) / 100.0;
      final pt = Offset(
        center.dx + math.cos(ang) * r * v,
        center.dy + math.sin(ang) * r * v,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.25),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF38BDF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _drawMiniWorkload(Canvas canvas, Size size) {
    final days = snapshot.workloadWeek;
    final step = size.width / math.max(1, days.length);
    for (int i = 0; i < days.length; i++) {
      final d = days[i];
      final cx = i * step + step / 2;
      final pH = (d.plannedMinutes / 240.0).clamp(0.1, 1.0) * (size.height - 8);
      final cH = (d.completedMinutes / 240.0).clamp(0.08, 1.0) * (size.height - 8);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - 8, size.height - 4 - pH, 7, pH),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFF94A3B8).withValues(alpha: 0.35),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx + 1, size.height - 4 - cH, 7, cH),
          const Radius.circular(2),
        ),
        Paint()
          ..color = d.isOverloaded
              ? const Color(0xFFFBBF24)
              : const Color(0xFF38BDF8),
      );
    }
  }

  void _drawMiniDayFlow(Canvas canvas, Size size) {
    final days = snapshot.dayFlow14d;
    final step = size.width / math.max(1, days.length);
    const cols = [
      Color(0xFFFBBF24),
      Color(0xFF38BDF8),
      Color(0xFF818CF8),
      Color(0xFFC084FC),
    ];
    for (int i = 0; i < days.length; i++) {
      final d = days[i];
      final vals = [
        d.focusMinutesByPart[DayPart.morning] ?? 0,
        d.focusMinutesByPart[DayPart.afternoon] ?? 0,
        d.focusMinutesByPart[DayPart.evening] ?? 0,
        d.focusMinutesByPart[DayPart.night] ?? 0,
      ];
      double y = size.height - 4;
      final x = i * step + 2;
      final w = math.max(4.0, step - 4);
      for (int s = 0; s < 4; s++) {
        final h = (vals[s] / 120.0).clamp(0.03, 0.5) * (size.height - 8);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y - h, w, math.max(1, h - 1)),
            const Radius.circular(1.5),
          ),
          Paint()..color = cols[s],
        );
        y -= h;
      }
    }
  }

  void _drawRingsOnly(Canvas canvas, Size size, OrbitDayRings day) {
    final c = Offset(size.width / 2, size.height / 2);
    final maxR = (math.min(size.width, size.height) / 2) - 4;
    final defs = [
      (maxR, day.focusProgress, const Color(0xFF38BDF8)),
      (maxR - 8, day.habitsProgress, const Color(0xFF34D399)),
      (maxR - 16, day.tasksProgress, const Color(0xFF818CF8)),
    ];
    for (final (r, p, col) in defs) {
      if (r <= 2) continue;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = col.withValues(alpha: 0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5,
      );
      if (p > 0) {
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          -math.pi / 2,
          2 * math.pi * p,
          false,
          Paint()
            ..color = col
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5.5
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  void _drawMiniRingsStrip(Canvas canvas, Size size) {
    _drawRingsOnly(
      canvas,
      Size(size.height, size.height),
      snapshot.orbitRingsWeek.last,
    );
    final week = snapshot.orbitRingsWeek;
    final startX = size.height + 16;
    final stepX = (size.width - startX - 8) / math.max(1, week.length);
    for (int i = 0; i < week.length; i++) {
      final cx = startX + i * stepX + stepX / 2;
      final cy = size.height / 2;
      canvas.drawCircle(
        Offset(cx, cy),
        8,
        Paint()
          ..color = week[i].allRingsClosed
              ? const Color(0xFF34D399)
              : const Color(0xFF38BDF8).withValues(alpha: 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniProgressChartPainter old) =>
      old.providerName != providerName || old.snapshot != snapshot;
}

