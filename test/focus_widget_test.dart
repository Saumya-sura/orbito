import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/network/supabase_service.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/focus_alarm_service.dart';
import 'package:orbito/core/services/focus_session_controller.dart';
import 'package:orbito/core/services/home_widget_service.dart';
import 'package:orbito/core/services/os_reminder_service.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/core/sync/sync_manager.dart';
import 'package:orbito/features/focus/data/repositories/focus_repository.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/presentation/screens/focus_centre_screen.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_completion_alarm_dialog.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_reactor_dial.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_soundscape_strip.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_task_period_summary_card.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_zen_overlay.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/models/goal_milestone.dart';
import 'package:orbito/features/goals/presentation/widgets/goal_card.dart';
import 'package:orbito/features/goals/presentation/widgets/goal_form_dialog.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/habits/presentation/cubit/habits_state.dart';
import 'package:orbito/features/habits/presentation/widgets/calendar_habit_heatmap.dart';
import 'package:orbito/features/habits/presentation/widgets/habit_card.dart';
import 'package:orbito/features/habits/presentation/widgets/habit_heatmap.dart';
import 'package:orbito/features/habits/presentation/widgets/habit_period_summary_card.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/planner/presentation/widgets/morning_startup_dialog.dart';
import 'package:orbito/features/planner/presentation/widgets/task_tile.dart';
import 'package:orbito/features/settings/presentation/screens/settings_screen.dart';
import 'package:orbito/features/settings/presentation/widgets/android_widget_preview.dart';
import 'package:orbito/features/settings/presentation/widgets/cloud_auth_dialog.dart';
import 'package:orbito/features/settings/presentation/widgets/onboarding_dialog.dart';
import 'package:orbito/shared/models/common_enums.dart';
import 'package:orbito/shared/widgets/responsive_scaffold.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('orbito_focus_widget_test_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      return tempDir.path;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (call) async => 1);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('com.example.orbito/focus_alarm'), (call) async => true);

    await sl.reset();
    final storage = LocalStorageService();
    await storage.init();
    final supabase = SupabaseService();

    sl.registerSingleton<LocalStorageService>(storage);
    AppPreferencesController().loadFromStorage();
    sl.registerSingleton<SupabaseService>(supabase);
    sl.registerSingleton<SyncManager>(
      SyncManager(storage: storage, supabase: supabase),
    );
    sl.registerLazySingleton<FocusRepository>(
      () => FocusRepository(storage: storage, supabase: supabase),
    );
    sl.registerLazySingleton<PlannerRepository>(
      () => PlannerRepository(storage: storage, supabase: supabase),
    );
  });

  tearDownAll(() async {
    await FocusAlarmService().dismissAlarm();
    FocusSessionController().abandonSession();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  testWidgets('FocusReactorDial renders cleanly without overflow', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: Color(0xFF0C0F0D),
          body: Center(
            child: FocusReactorDial(
              progress: 0.45,
              formattedTime: '14:20',
              phaseLabel: 'POMODORO • ROUND 1/2',
              subLabel: 'Coding • Core Architecture',
              isRunning: true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('14:20'), findsOneWidget);
    expect(find.text('POMODORO • ROUND 1/2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('FocusCentreScreen renders both modes cleanly on 360px narrow mobile viewport', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(useMaterial3: true),
        home: const FocusCentreScreen(),
      ),
    );
    await tester.pump();

    expect(find.text('Focus Centre'), findsOneWidget);
    expect(find.text('Pomodoro'), findsOneWidget);
    expect(find.text('Focus On My Own'), findsOneWidget);
    expect(find.text('Initiate Pomodoro (25 min)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch to Focus On My Own
    await tester.tap(find.text('Focus On My Own'));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Custom Timer'), findsOneWidget);
    expect(find.text('Open Flow (Count Up)'), findsOneWidget);
    expect(find.text('Start Solo Focus (45 min)'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -1400));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Focus Quotas & Weekly Boss Quests'), findsOneWidget);
    expect(find.text('WEEKLY BOSS QUESTS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SettingsScreen theme chips and ritual schedule render cleanly at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.runAsync(() async {
      await AppPreferencesController().setThemeMode(ThemeMode.system);
      await AppPreferencesController().setDisplayName('Alex', notifyCloud: false);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(useMaterial3: true),
        home: const SettingsScreen(),
      ),
    );
    await tester.pump();

    expect(find.text('Alex'), findsOneWidget);
    expect(find.text('Cloud Sync & Live Multi-Device'), findsOneWidget);
    expect(find.text('Advanced / Self-Hosted Backend'), findsNothing);
    expect(find.text('Save Credentials'), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(0, -550));
    await tester.pump();
    expect(find.text('Appearance & Theme'), findsOneWidget);
    expect(find.text('Linen Light'), findsOneWidget);
    expect(find.text('Obsidian Dark'), findsOneWidget);

    await tester.runAsync(() async {
      await AppPreferencesController().setThemeMode(ThemeMode.dark);
    });
    await tester.pump();
    expect(AppPreferencesController().themeMode, ThemeMode.dark);

    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pump();
    expect(find.text('Morning Startup Routine'), findsOneWidget);
    expect(find.text('Evening Shutdown Routine'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('FocusAlarmHostOverlay keeps alarm locked until user taps off', (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await FocusAlarmService().dismissAlarm();

    await tester.pumpWidget(
      MaterialApp(
        home: FocusAlarmHostOverlay(
          currentLocation: '/',
          child: const Scaffold(body: Center(child: Text('Home Body'))),
        ),
      ),
    );

    expect(find.text('TAP TO TURN OFF ALARM'), findsNothing);

    final demoSession = FocusSession(
      id: 'overlay_1',
      mode: FocusMode.pomodoro,
      subMode: FocusSubMode.pomodoroCycle,
      focusCategory: 'Deep Work',
      taskTitle: 'Finish Focus Spec',
      plannedDurationSeconds: 1500,
      actualDurationSeconds: 1500,
      achievedTagId: 'pomodoro_striker',
      achievedTagName: 'Pomodoro Striker',
      xpEarned: 83,
      sessionDate: '2026-12-01',
      startedAt: DateTime(2026, 12, 1, 10, 0),
      completedAt: DateTime(2026, 12, 1, 10, 25),
    );

    await FocusAlarmService().triggerPersistentCompletionAlarm(
      session: demoSession,
      rhyme: 'Clock hit zero, calm and bright!',
      enableAudioLoop: false,
    );
    await tester.pump();

    expect(find.text('TAP TO TURN OFF ALARM'), findsOneWidget);
    expect(find.text('Pomodoro Striker (+83 XP)'), findsOneWidget);

    // Waiting without tapping keeps overlay locked!
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('TAP TO TURN OFF ALARM'), findsOneWidget);

    // User explicitly taps off -> alarm stops & overlay closes
    await tester.tap(find.text('TAP TO TURN OFF ALARM'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(FocusAlarmService().isRinging, isFalse);
    expect(find.text('TAP TO TURN OFF ALARM'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HabitHeatmap renders 70 days as a compact multi-week horizontal grid', (tester) async {
    final habit = Habit(
      id: 'h_grid',
      title: 'Daily Walk',
      createdAt: DateTime(2026, 10, 1),
      startDate: DateTime(2026, 10, 1),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: HabitHeatmap(
              key: const Key('habit_heatmap_test'),
              habit: habit,
              completions: const [],
              days: 70,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final size = tester.getSize(find.byKey(const Key('habit_heatmap_test')));
    // 7 rows * 16px + 6 * 5px gaps + header (~180px total), far less than 1400px 1-column stack
    expect(size.height, lessThan(250));
    expect(tester.takeException(), isNull);
  });

  testWidgets('SettingsScreen Android widget picker & ResponsiveScaffold Live Focus Mini-Bar work cleanly', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(useMaterial3: true),
        home: const SettingsScreen(),
      ),
    );
    await tester.pump();

    await tester.scrollUntilVisible(find.text('Add Home Widget'), 300);
    await tester.pump();
    expect(find.text('Android Home-Screen Widgets (10)'), findsOneWidget);

    await tester.tap(find.text('Add Home Widget'));
    await tester.pumpAndSettle();
    expect(find.text('Add Orbito Android Widget'), findsOneWidget);
    expect(find.text('Quick Capture & Ask J.A.R.V.I.S.'), findsOneWidget);
    expect(find.text('Ask JARVIS'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text("Today's Habits"), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    final focusCtrl = FocusSessionController();
    focusCtrl.startPomodoro(
      focusMinutes: 25,
      breakMinutes: 5,
      rounds: 2,
      category: 'Deep Work',
      taskTitle: 'Ship Release',
      enableAudioLoop: false,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: ResponsiveScaffold(
          currentIndex: 1,
          currentLocation: '/planner',
          child: Center(child: Text('Planner Body')),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Ship Release'), findsOneWidget);
    expect(find.text('FOCUSING'), findsOneWidget);

    focusCtrl.abandonSession();
    await tester.pump();
    expect(find.text('Ship Release'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HabitPeriodSummaryCard, CalendarHabitHeatmap, and HabitCard streaks render cleanly at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final now = DateTime.now();
    final todayStr = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final habit = Habit(
      id: 'h_ui_1',
      title: 'Morning Focus',
      startDate: now.subtract(const Duration(days: 10)),
      createdAt: now.subtract(const Duration(days: 10)),
    );
    final comps = [
      HabitCompletion(
        id: 'c_ui_1',
        habitId: 'h_ui_1',
        completionDate: todayStr,
        completedAt: now,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              HabitCard(
                item: HabitWithStats(
                  habit: habit,
                  isCompletedToday: true,
                  currentStreak: 3,
                  longestStreak: 7,
                  completionRate: 85.0,
                  completions: comps,
                ),
                onToggle: () {},
                onTap: () {},
              ),
              HabitPeriodSummaryCard(habits: [habit], allCompletions: comps),
              const SizedBox(height: 16),
              CalendarHabitHeatmap(habits: [habit], allCompletions: comps),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3d • Best 7d'), findsOneWidget);
    expect(find.text('TOP WEEKLY STREAK CHAMPION'), findsOneWidget);

    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();
    expect(find.text('TOP MONTHLY STREAK CHAMPION'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('FocusTaskPeriodSummaryCard, GoalCard pace badge, TaskTile & HabitCard DayPart badges render at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final ref = DateTime(2026, 12, 3, 14, 0);
    final sessions = [
      FocusSession(
        id: 'fs_w1',
        taskTitle: 'System Architecture',
        mode: FocusMode.pomodoro,
        subMode: FocusSubMode.pomodoroCycle,
        plannedDurationSeconds: 3600,
        actualDurationSeconds: 3600,
        focusCategory: 'Deep Work',
        achievedTagId: 'flow_sovereign',
        achievedTagName: 'Flow Sovereign',
        xpEarned: 150,
        sessionDate: '2026-12-03',
        startedAt: DateTime(2026, 12, 3, 9, 0),
        completedAt: DateTime(2026, 12, 3, 10, 0),
      ),
    ];
    final task = TaskItem(
      id: 't_w1',
      title: 'Afternoon Sprint Specs',
      plannedDate: '2026-12-03',
      dueTime: 'afternoon',
      status: TaskStatus.completed,
      createdAt: ref,
    );
    final habit = Habit(
      id: 'h_w1',
      title: 'Morning Walk',
      iconName: DayPart.morning.habitIconKey,
      startDate: DateTime(2026, 11, 20),
      createdAt: DateTime(2026, 11, 20),
    );
    final goal = Goal(
      id: 'g_w1',
      title: 'Ship Release v2',
      timeframe: GoalTimeframe.monthly,
      targetDate: DateTime.now().add(const Duration(days: 14)),
      milestones: const [
        GoalMilestone(id: 'm1', goalId: 'g_w1', title: 'Done 1', isCompleted: true),
        GoalMilestone(id: 'm2', goalId: 'g_w1', title: 'Done 2', isCompleted: true),
        GoalMilestone(id: 'm3', goalId: 'g_w1', title: 'Todo 3', isCompleted: false),
      ],
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
      updatedAt: DateTime.now(),
    );

    Widget wrapCard(Widget child) => MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: child,
            ),
          ),
        );

    await tester.pumpWidget(
      wrapCard(
        FocusTaskPeriodSummaryCard(
          sessions: sessions,
          tasks: [task],
          initialDate: ref,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'FocusTaskPeriodSummaryCard overflow');
    expect(find.text('FOCUS & TASK SUMMARY'), findsOneWidget);
    expect(find.text('1h 0m'), findsOneWidget);

    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'FocusTaskPeriodSummaryCard Monthly overflow');
    expect(find.text('This Month'), findsOneWidget);

    await tester.tap(find.text('3').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'FocusTaskPeriodSummaryCard heatmap tap overflow');
    expect(find.textContaining('1h focus'), findsOneWidget);

    await tester.pumpWidget(
      wrapCard(
        GoalCard(
          goal: goal,
          onToggleMilestone: (_) {},
          onEdit: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'GoalCard overflow');

    await tester.pumpWidget(
      wrapCard(
        TaskTile(
          task: task,
          onToggle: () {},
          onToggleSubtask: (_) {},
          onMoveToTomorrow: () {},
          onDelete: () {},
          onAssignDayPart: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'TaskTile overflow');
    expect(find.text('Afternoon'), findsOneWidget);

    await tester.pumpWidget(
      wrapCard(
        HabitCard(
          item: HabitWithStats(
            habit: habit,
            isCompletedToday: true,
            currentStreak: 4,
            longestStreak: 6,
            completionRate: 90,
            completions: const [],
          ),
          onToggle: () {},
          onTap: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'HabitCard overflow');
    expect(find.text('Morning'), findsOneWidget);
  });

  testWidgets('GoalFormDialog supports N-day custom goals & MorningStartupDialog assigns DayPart at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    Goal? savedGoal;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  savedGoal = await showDialog<Goal>(
                    context: ctx,
                    builder: (_) => const GoalFormDialog(
                      defaultTimeframe: GoalTimeframe.custom,
                    ),
                  );
                },
                child: const Text('Open Goal Form'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Goal Form'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('Custom Days'), findsOneWidget);
    expect(find.text('10d'), findsOneWidget);
    await tester.tap(find.text('10d'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '10-Day Fitness Reset');
    await tester.tap(find.text('Save Goal'));
    await tester.pumpAndSettle();

    expect(savedGoal, isNotNull);
    expect(savedGoal!.timeframe, GoalTimeframe.custom);
    expect(savedGoal!.totalSpanDays, 10);

    TaskItem? updatedStartupTask;
    final now = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        home: MorningStartupDialog(
          unfinishedYesterday: const [],
          todayTasks: [
            TaskItem(
              id: 'ms_t1',
              title: 'Finish Architecture',
              plannedDate: '2026-12-04',
              createdAt: now,
            ),
          ],
          onReschedule: (_, _) {},
          onUpdateTask: (t) => updatedStartupTask = t,
          onComplete: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Next Step'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Priorities & Day Blocks'), findsOneWidget);

    await tester.tap(find.text('Afternoon'));
    await tester.pumpAndSettle();
    expect(updatedStartupTask?.dayPart, DayPart.afternoon);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OnboardingDialog & CloudAuthDialog expose email sync cleanly at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: OnboardingDialog()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('Sync Mobile & Web with Email'), findsOneWidget);
    expect(find.text('Sign In / Create Sync Account'), findsOneWidget);

    await tester.tap(find.text('Sign In / Create Sync Account'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.byType(CloudAuthDialog), findsOneWidget);
    expect(find.text('Orbito Cloud Sync'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Sign In & Sync'), findsOneWidget);
  });

  testWidgets('AndroidWidgetPreviewCard renders all 10 widgets cleanly at 360px & routes JARVIS auto-listen',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    expect(
      HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://jarvis?listen=true')),
      '/?action=jarvis_listen',
    );
    expect(
      HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://jarvis')),
      '/?action=jarvis',
    );
    expect(
      HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://capture?mic=true')),
      '/?action=voice_capture',
    );
    expect(
      HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://capture')),
      '/?action=capture',
    );
    expect(
      HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://focus?mode=pomodoro')),
      '/focus?mode=pomodoro',
    );
    expect(
      HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://habits')),
      '/habits',
    );

    HomeWidgetService.triggerLaunchAction('jarvis_listen');
    expect(HomeWidgetService.pendingWidgetActionNotifier.value?.action, 'jarvis_listen');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: HomeWidgetService.androidWidgetCatalog
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AndroidWidgetPreviewCard(providerName: item.providerName),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AndroidWidgetPreviewCard), findsNWidgets(10));
    expect(find.text('Ask JARVIS'), findsOneWidget);
  });

  testWidgets('FocusZenOverlay, StandBy Clock, SoundscapeStrip & +5m work cleanly without overflow',
      (tester) async {
    final focusCtrl = FocusSessionController();
    focusCtrl.startPomodoro(
      focusMinutes: 25,
      breakMinutes: 5,
      rounds: 2,
      category: 'Coding',
      taskTitle: 'Deep Zen Architecture',
      enableAudioLoop: false,
    );
    focusCtrl.extendSessionMinutes(5);
    expect(focusCtrl.snapshot.totalPlannedSeconds, 30 * 60);

    // Portrait 360px
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const MaterialApp(home: FocusZenOverlay()));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Deep Zen Architecture'), findsOneWidget);
    expect(find.byType(FocusSoundscapeStrip), findsOneWidget);
    expect(find.text('Brown Noise'), findsOneWidget);

    // Toggle Brown Noise pill safely
    await tester.tap(find.text('Brown Noise'));
    await tester.pump();
    expect(find.text('AMBIENT SOUNDSCAPE ACTIVE'), findsOneWidget);
    await tester.tap(find.text('Off'));
    await tester.pump();

    // Landscape Desk StandBy Clock (760x380)
    tester.view.physicalSize = const Size(760, 380);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('DESK STANDBY'), findsOneWidget);

    focusCtrl.abandonSession();
  });

  testWidgets('Flow Quality Analytics, Android Background Health & Live Browser Tab Title work cleanly',
      (tester) async {
    // 1. Live browser tab title formatter
    expect(
      FocusSessionController.formatBrowserTabTitle(const FocusTimerSnapshot()),
      'Orbito — Personal Life OS',
    );
    expect(
      FocusSessionController.formatBrowserTabTitle(
        const FocusTimerSnapshot(
          hasActiveSession: true,
          mode: FocusMode.pomodoro,
          subMode: FocusSubMode.pomodoroCycle,
          isRunning: true,
          isBreakPhase: false,
          focusCategory: 'Coding',
          taskTitle: 'API Specs',
          displaySeconds: 125,
          totalPlannedSeconds: 1500,
        ),
      ),
      '🍅 02:05 • API Specs — Orbito',
    );
    expect(
      FocusSessionController.formatBrowserTabTitle(
        const FocusTimerSnapshot(
          hasActiveSession: true,
          mode: FocusMode.pomodoro,
          subMode: FocusSubMode.pomodoroCycle,
          isRunning: true,
          isBreakPhase: true,
          focusCategory: 'Coding',
          taskTitle: 'API Specs',
          displaySeconds: 240,
          totalPlannedSeconds: 300,
        ),
      ),
      '☕ 04:00 • Rest Break — Orbito',
    );
    expect(
      FocusSessionController.formatBrowserTabTitle(
        const FocusTimerSnapshot(
          hasActiveSession: true,
          mode: FocusMode.customOwn,
          subMode: FocusSubMode.openFlowStopwatch,
          isRunning: false,
          isBreakPhase: false,
          focusCategory: 'Deep Craft',
          taskTitle: 'Architecture',
          displaySeconds: 3665,
          totalPlannedSeconds: 0,
        ),
      ),
      '⏸ 1:01:05 • Architecture — Orbito',
    );

    // 2. FocusTaskPeriodSummaryCard Flow Quality Breakdown at 360px
    final now = DateTime.now();
    final todayIso = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final ratedSessions = [
      FocusSession(
        id: 'fq1',
        mode: FocusMode.pomodoro,
        subMode: FocusSubMode.pomodoroCycle,
        focusCategory: 'Deep Work',
        taskTitle: 'Design',
        plannedDurationSeconds: 1500,
        actualDurationSeconds: 1500,
        achievedTagId: 'pomodoro_striker',
        achievedTagName: 'Pomodoro Striker',
        xpEarned: 80,
        sessionDate: todayIso,
        startedAt: now,
        completedAt: now,
        focusQuality: 'locked_in',
      ),
      FocusSession(
        id: 'fq2',
        mode: FocusMode.customOwn,
        subMode: FocusSubMode.customCountdown,
        focusCategory: 'Deep Work',
        taskTitle: 'Tests',
        plannedDurationSeconds: 1800,
        actualDurationSeconds: 1800,
        achievedTagId: 'craft_sprint',
        achievedTagName: 'Craft Sprint',
        xpEarned: 60,
        sessionDate: todayIso,
        startedAt: now,
        completedAt: now,
        focusQuality: 'steady',
      ),
    ];

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: FocusTaskPeriodSummaryCard(
              sessions: ratedSessions,
              tasks: const [],
              initialDate: now,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('FLOW QUALITY BREAKDOWN'), findsOneWidget);
    expect(find.text('50% Locked In'), findsOneWidget);
    expect(find.text('🔥 Locked In (1)'), findsOneWidget);
    expect(find.text('⚖️ Steady (1)'), findsOneWidget);

    // 3. OsReminderService AndroidBackgroundHealth channel + SettingsScreen health section
    const channel = MethodChannel('com.example.orbito/focus_alarm');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getBackgroundHealthStatus') {
        return {
          'exactAlarmAllowed': true,
          'batteryUnrestricted': false,
          'notificationsAllowed': true,
        };
      }
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    final health = await OsReminderService.getBackgroundHealthStatus();
    expect(health.exactAlarmAllowed, isTrue);
    expect(health.batteryUnrestricted, isFalse);
    expect(health.allHealthy, isFalse);

    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.scrollUntilVisible(
      find.text('Background Alarm Health'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(find.text('Background Alarm Health'), findsOneWidget);
    expect(find.text('Exact Focus Alarms'), findsOneWidget);
    expect(find.text('Exempt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
