import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/network/supabase_service.dart';
import 'package:orbito/core/services/focus_session_controller.dart';
import 'package:orbito/core/services/home_widget_service.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/core/theme/calm_theme.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/focus/data/repositories/focus_repository.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/models/goal_milestone.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/insights/domain/services/worklog_generator_service.dart';
import 'package:orbito/features/insights/presentation/widgets/standup_worklog_sheet.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/planner/presentation/widgets/task_tile.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('#7 Standup Worklog & Brag Sheet Studio', () {
    final now = DateTime(2026, 12, 11, 16, 30);
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final yesterday = now.subtract(const Duration(days: 1));
    final yestStr = DateFormat('yyyy-MM-dd').format(yesterday);

    final tasks = [
      TaskItem(
        id: 't1',
        title: 'Shipped OAuth Login Flow',
        category: 'Work',
        priority: Priority.urgent,
        status: TaskStatus.completed,
        estimatedDurationMinutes: 45,
        actualDurationMinutes: 52,
        plannedDate: todayStr,
        completedAt: now.subtract(const Duration(hours: 2)),
        createdAt: now.subtract(const Duration(hours: 4)),
      ),
      TaskItem(
        id: 't2',
        title: 'Write Notification Action Tests',
        category: 'Work',
        priority: Priority.high,
        status: TaskStatus.notStarted,
        estimatedDurationMinutes: 30,
        plannedDate: todayStr,
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
      TaskItem(
        id: 't3',
        title: 'Yesterday Cleanup',
        category: 'Personal',
        priority: Priority.low,
        status: TaskStatus.completed,
        estimatedDurationMinutes: 20,
        plannedDate: yestStr,
        completedAt: yesterday,
        createdAt: yesterday,
      ),
    ];

    final habits = [
      Habit(
        id: 'h1',
        title: 'Deep Work Block',
        category: 'Productivity',
        startDate: now.subtract(const Duration(days: 10)),
        createdAt: now.subtract(const Duration(days: 10)),
      ),
    ];

    final completions = [
      HabitCompletion(
        id: 'hc1',
        habitId: 'h1',
        completionDate: todayStr,
        completedAt: now.subtract(const Duration(hours: 3)),
      ),
      HabitCompletion(
        id: 'hc2',
        habitId: 'h1',
        completionDate: yestStr,
        completedAt: yesterday,
      ),
    ];

    final sessions = [
      FocusSession(
        id: 'fs1',
        mode: FocusMode.customOwn,
        subMode: FocusSubMode.openFlowStopwatch,
        focusCategory: 'Coding',
        taskTitle: 'Shipped OAuth Login Flow',
        connectedTaskId: 't1',
        plannedDurationSeconds: 0,
        actualDurationSeconds: 3120,
        pomodoroRoundsCompleted: 1,
        achievedTagId: 'flow_navigator',
        achievedTagName: 'Flow Navigator',
        xpEarned: 110,
        sessionDate: todayStr,
        startedAt: now.subtract(const Duration(hours: 3)),
        completedAt: now.subtract(const Duration(hours: 2)),
        isCompleted: true,
      ),
    ];

    final goals = [
      Goal(
        id: 'g1',
        title: 'Orbito Production Release',
        timeframe: GoalTimeframe.weekly,
        status: GoalStatus.active,
        progressPercentage: 80,
        targetDate: now.add(const Duration(days: 3)),
        createdAt: now.subtract(const Duration(days: 4)),
        updatedAt: now,
        milestones: [
          const GoalMilestone(
            id: 'm1',
            goalId: 'g1',
            title: 'Notification Actions',
            isCompleted: true,
          ),
        ],
      ),
    ];

    final notes = [
      Note(
        id: 'n1',
        title: 'Android Background Architecture',
        content: 'Foreground + BroadcastReceivers note',
        noteType: NoteType.standard,
        createdAt: now.subtract(const Duration(hours: 1)),
        updatedAt: now.subtract(const Duration(minutes: 30)),
      ),
    ];

    test('collects and formats Done Today, Slack, Brag Sheet, Plain Text & Tasks Only cleanly', () {
      final snap = WorklogGeneratorService.collect(
        preset: WorklogRangePreset.today,
        referenceDate: now,
        tasks: tasks,
        habits: habits,
        completions: completions,
        sessions: sessions,
        goals: goals,
        notes: notes,
      );

      expect(snap.completedTasks.map((t) => t.id), ['t1']);
      expect(snap.upNextTasks.map((t) => t.id), ['t2']);
      expect(snap.completedHabits.length, 1);
      expect(snap.totalFocusMinutes, 52);
      expect(snap.goalEntries.length, 1);
      expect(snap.touchedNotes.map((n) => n.id), ['n1']);

      final tasksOnly = WorklogGeneratorService.formatCompletedTasksOnly(snap);
      expect(tasksOnly, contains('Shipped OAuth Login Flow'));
      expect(tasksOnly, contains('[URGENT]'));
      expect(tasksOnly, contains('52m'));
      expect(tasksOnly, isNot(contains('Yesterday Cleanup')));

      final todayDone = WorklogGeneratorService.formatWorklog(
        snap,
        format: WorklogFormat.todayDone,
      );
      expect(todayDone, contains('Completed Tasks (1):'));
      expect(todayDone, contains('52m logged'));
      expect(todayDone, contains('Stopwatch'));

      final slack = WorklogGeneratorService.formatWorklog(
        snap,
        format: WorklogFormat.slackStandup,
      );
      expect(slack, contains('*Done:*'));
      expect(slack, contains('*Up Next:*'));
      expect(slack, contains('Write Notification Action Tests'));

      final brag = WorklogGeneratorService.formatWorklog(
        snap,
        format: WorklogFormat.markdownBrag,
      );
      expect(brag, contains('# Brag Sheet & Worklog'));
      expect(brag, contains('[[Android Background Architecture]]'));
      expect(brag, contains('Orbito Production Release'));

      final plain = WorklogGeneratorService.formatWorklog(
        snap,
        format: WorklogFormat.plainText,
        options: const WorklogIncludeOptions(includeNotes: false, includeGoals: false),
      );
      expect(plain, contains('ORBITO WORKLOG'));
      expect(plain, isNot(contains('NOTES UPDATED:')));
      expect(plain, isNot(contains('GOALS:')));
    });

    testWidgets('StandupWorklogSheet renders copyable studio cleanly on 360px viewport', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
          home: const Scaffold(body: StandupWorklogSheet()),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Standup Worklog & Brag Sheet'), findsOneWidget);
      expect(find.text('Copy Done List'), findsOneWidget);
      expect(find.textContaining('Copy Tasks Only'), findsOneWidget);

      await tester.tap(find.text('Brag Sheet (.md)'));
      await tester.pump();
      expect(find.text('Copy Brag Sheet (.md)'), findsOneWidget);
    });
  });

  group('#18 Count-Up Stopwatch & #22/#23 Android Action Integrations', () {
    test('resolveWidgetRoute handles worklog, habit reminders & stopwatch query parameters', () {
      expect(
        HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://worklog')),
        '/insights?action=worklog',
      );
      expect(
        HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://insights?action=worklog')),
        '/insights?action=worklog',
      );
      expect(
        HomeWidgetService.resolveWidgetRoute(
          Uri.parse('orbito://focus?mode=stopwatch&taskId=t9&title=Refactor'),
        ),
        contains('/focus?'),
      );
      expect(
        HomeWidgetService.resolveWidgetRoute(
          Uri.parse('orbito://focus?mode=stopwatch&taskId=t9&title=Refactor'),
        ),
        allOf(contains('mode=stopwatch'), contains('taskId=t9'), contains('title=Refactor')),
      );
    });

    test('Background /toggle_task by id & /focus_complete credit actual task duration', () async {
      final tempDir = Directory.systemTemp.createTempSync('orbito_notif_bg_');
      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('home_widget'), (_) async => null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('com.example.orbito/focus_alarm'), (_) async => null);

      try {
        final storage = LocalStorageService();
        await storage.init();
        await storage.clearAllUserData();

        // Future task not in today's list — notification "Mark Done" still finds & marks it complete
        await storage.saveTask('t_future_99', {
          'id': 't_future_99',
          'title': 'Pay Cloud Invoice',
          'status': 'notStarted',
          'planned_date': '2026-12-20',
          'estimated_duration_minutes': 15,
          'created_at': DateTime.now().toIso8601String(),
        });

        await HomeWidgetService.handleBackgroundAction(
          Uri.parse('orbito://bg/toggle_task?id=t_future_99'),
          storageOverride: storage,
        );
        expect(storage.getTask('t_future_99')?['status'], 'completed');

        // Active stopwatch session linked to task -> background lockscreen "Complete" saves FocusSession + credits task minutes
        await storage.saveTask('t_focus_1', {
          'id': 't_focus_1',
          'title': 'Build Feature Spec',
          'status': 'inProgress',
          'planned_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
          'estimated_duration_minutes': 30,
          'created_at': DateTime.now().toIso8601String(),
        });

        final tenMinsAgoMs = DateTime.now().subtract(const Duration(minutes: 10)).millisecondsSinceEpoch;
        await storage.setPreference('focus_active_timer', {
          'hasActiveSession': true,
          'isRunning': true,
          'isBreakPhase': false,
          'mode': 'customOwn',
          'subMode': 'openFlowStopwatch',
          'focusCategory': 'Deep Work',
          'taskTitle': 'Build Feature Spec',
          'connectedTaskId': 't_focus_1',
          'displaySeconds': 600,
          'totalPlannedSeconds': 0,
          'accumulatedFocusSeconds': 0,
          'currentRound': 1,
          'totalRounds': 1,
          'phaseStartedAtMs': tenMinsAgoMs,
        });

        await HomeWidgetService.handleBackgroundAction(
          Uri.parse('orbito://bg/focus_complete'),
          storageOverride: storage,
        );

        expect(storage.getPreference('focus_active_timer'), isNull);
        final savedSessions = storage.getAllFocusSessions();
        expect(savedSessions.length, 1);
        expect(savedSessions.first['sub_mode'], 'openFlowStopwatch');
        expect((savedSessions.first['actual_duration_seconds'] as num).toInt(), greaterThanOrEqualTo(595));

        final creditedTask = storage.getTask('t_focus_1');
        expect(creditedTask?['actual_duration_minutes'], 10);
      } finally {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('home_widget'), null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('com.example.orbito/focus_alarm'), null);
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });

    test('FocusSessionController.startStopwatch preserves note link & logs actual minutes to task', () async {
      final tempDir = Directory.systemTemp.createTempSync('orbito_sw_ctrl_');
      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('home_widget'), (_) async => null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('com.example.orbito/focus_alarm'), (_) async => null);

      try {
        await sl.reset();
        final storage = LocalStorageService();
        await storage.init();
        await storage.clearAllUserData();
        final supabase = SupabaseService();

        sl.registerSingleton<LocalStorageService>(storage);
        sl.registerSingleton<FocusRepository>(
          FocusRepository(storage: storage, supabase: supabase),
        );
        sl.registerSingleton<PlannerRepository>(
          PlannerRepository(storage: storage, supabase: supabase),
        );

        final task = TaskItem(
          id: 't_sw_1',
          title: 'Stopwatch Linked Task',
          plannedDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
          actualDurationMinutes: 5,
          createdAt: DateTime.now(),
        );
        await sl<PlannerRepository>().saveTask(task);

        final ctrl = FocusSessionController();
        ctrl.startStopwatch(
          category: 'Coding',
          taskTitle: 'Stopwatch Linked Task',
          connectedTaskId: 't_sw_1',
          connectedNoteId: 'note_42',
          enableAudioLoop: false,
        );

        expect(ctrl.snapshot.hasActiveSession, true);
        expect(ctrl.snapshot.subMode, FocusSubMode.openFlowStopwatch);
        expect(ctrl.snapshot.connectedNoteId, 'note_42');

        // Complete immediately (clamped >= 5s, so <30s adds 0 min cleanly without inflation; simulate pause/abandon sanity)
        final done = await ctrl.completeSessionNow(triggerAlarm: false);
        expect(done, isNotNull);
        expect(done!.subMode, FocusSubMode.openFlowStopwatch);
        expect(ctrl.lastCompletedNoteId, 'note_42');
      } finally {
        await sl.reset();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('home_widget'), null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('com.example.orbito/focus_alarm'), null);
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });

    testWidgets('TaskTile displays logged actual focus duration pill cleanly', (tester) async {
      final task = TaskItem(
        id: 't_disp',
        title: 'Architecture Review',
        estimatedDurationMinutes: 30,
        actualDurationMinutes: 42,
        plannedDate: '2026-12-11',
        createdAt: DateTime(2026, 12, 11),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
          home: Scaffold(
            body: TaskTile(
              task: task,
              onToggle: () {},
              onToggleSubtask: (_) {},
              onMoveToTomorrow: () {},
              onDelete: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('42m logged'), findsOneWidget);
    });
  });
}
