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
                    child: _pill('+ Capture', _primary, Colors.white),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _pill(
                      'Ask JARVIS',
                      const Color(0xFF151D19),
                      _sage,
                      borderColor: _sage,
                      icon: Icons.mic,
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

      case HomeWidgetService.jarvisDockWidgetProvider:
        final pending = tasks.where((t) => !t.isCompleted).toList();
        final headline = pending.isNotEmpty
            ? 'Next: ${pending.first.title}'
            : 'Systems Online • Tap to Command';
        return _frame(
          dark: true,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(width: 6, height: 6, color: _sage),
                        const SizedBox(width: 5),
                        const Flexible(
                          child: Text(
                            'JARVIS • HUD',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _sage,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      headline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFEAECE9),
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 0,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _dockAction('LISTEN', 'JARVIS', highlighted: true),
                      const SizedBox(width: 4),
                      _dockAction('FOCUS', 'Sprint'),
                      const SizedBox(width: 4),
                      _dockAction('PLAN', 'Today'),
                    ],
                  ),
                ),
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
                      'JARVIS',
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

  Widget _dockAction(String top, String bottom, {bool highlighted = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: highlighted ? const Color(0xFF151D19) : const Color(0xFF1B231F),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: highlighted ? _sage : _darkBorder),
      ),
      child: Column(
        children: [
          Text(
            top,
            style: const TextStyle(color: _sage, fontSize: 9, fontWeight: FontWeight.bold),
          ),
          Text(
            bottom,
            style: const TextStyle(color: Color(0xFFEAECE9), fontSize: 8.5),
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
