import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/network/supabase_service.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/focus_alarm_service.dart';
import 'package:orbito/core/services/focus_session_controller.dart';
import 'package:orbito/core/services/global_undo_service.dart';
import 'package:orbito/core/services/home_widget_service.dart';
import 'package:orbito/core/services/os_reminder_service.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/core/sync/sync_manager.dart';
import 'package:orbito/core/theme/calm_theme.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/assistant/domain/services/voice_briefing_generator.dart';
import 'package:orbito/features/focus/data/repositories/focus_repository.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/presentation/screens/focus_centre_screen.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_completion_alarm_dialog.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_note_scratchpad_sheet.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_reactor_dial.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_soundscape_strip.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_task_period_summary_card.dart';
import 'package:orbito/features/focus/presentation/widgets/focus_zen_overlay.dart';
import 'package:orbito/features/goals/data/repositories/goal_repository.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/models/goal_milestone.dart';
import 'package:orbito/features/goals/domain/services/goal_progress_linker.dart';
import 'package:orbito/features/goals/presentation/widgets/goal_card.dart';
import 'package:orbito/features/goals/presentation/widgets/goal_form_dialog.dart';
import 'package:orbito/features/goals/presentation/widgets/goals_momentum_banner.dart';
import 'package:orbito/features/habits/data/repositories/habit_repository.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/habits/domain/services/streak_calculator.dart';
import 'package:orbito/features/habits/presentation/cubit/habits_state.dart';
import 'package:orbito/features/habits/presentation/widgets/calendar_habit_heatmap.dart';
import 'package:orbito/features/habits/presentation/widgets/habit_card.dart';
import 'package:orbito/features/habits/presentation/widgets/habit_form_dialog.dart';
import 'package:orbito/features/habits/presentation/widgets/habit_heatmap.dart';
import 'package:orbito/features/habits/presentation/widgets/habit_period_summary_card.dart';
import 'package:orbito/features/insights/presentation/widgets/orbital_weekly_review_sheet.dart';
import 'package:orbito/features/insights/presentation/widgets/peak_focus_heat_clock.dart';
import 'package:orbito/features/knowledge_base/data/repositories/note_repository.dart';
import 'package:orbito/features/knowledge_base/domain/models/folder.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/knowledge_base/domain/services/note_formatting_helper.dart';
import 'package:orbito/features/knowledge_base/presentation/screens/knowledge_base_screen.dart';
import 'package:orbito/features/knowledge_base/presentation/widgets/knowledge_constellation_view.dart';
import 'package:orbito/features/knowledge_base/presentation/widgets/note_card.dart';
import 'package:orbito/features/knowledge_base/presentation/widgets/note_editor_view.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/planner/presentation/cubit/planner_state.dart';
import 'package:orbito/features/planner/presentation/widgets/morning_startup_dialog.dart';
import 'package:orbito/features/planner/presentation/widgets/planner_jira_and_timeline_views.dart';
import 'package:orbito/features/planner/presentation/widgets/task_edit_sheet.dart';
import 'package:orbito/features/planner/presentation/widgets/task_tile.dart';
import 'package:orbito/features/settings/presentation/screens/keyboard_shortcuts_screen.dart';
import 'package:orbito/features/settings/presentation/screens/settings_screen.dart';
import 'package:orbito/features/settings/presentation/widgets/sync_queue_inspector_sheet.dart';
import 'package:orbito/features/settings/presentation/widgets/android_widget_preview.dart';
import 'package:orbito/features/settings/presentation/widgets/cloud_auth_dialog.dart';
import 'package:orbito/features/settings/presentation/widgets/onboarding_dialog.dart';
import 'package:orbito/shared/models/common_enums.dart';
import 'package:orbito/shared/widgets/calm_card.dart';
import 'package:orbito/shared/widgets/orbito_command_palette.dart';
import 'package:orbito/shared/widgets/responsive_scaffold.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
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
    sl.registerLazySingleton<GoalRepository>(
      () => GoalRepository(storage: storage, supabase: supabase),
    );
    sl.registerLazySingleton<NoteRepository>(
      () => NoteRepository(storage: storage, supabase: supabase),
    );
    sl.registerLazySingleton<HabitRepository>(
      () => HabitRepository(storage: storage, supabase: supabase),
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

    await tester.scrollUntilVisible(
      find.text('Focus Quotas & Weekly Boss Quests'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Focus Quotas & Weekly Boss Quests'), findsOneWidget);
    expect(find.text('WEEKLY BOSS QUESTS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SettingsScreen theme chips, Options 3-12 preset studio & ritual schedule render cleanly at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.runAsync(() async {
      await AppPreferencesController().setThemeMode(ThemeMode.dark, notifyCloud: false);
      await AppPreferencesController().setVisualTheme(OrbitoVisualTheme.spatial, notifyCloud: false);
      await AppPreferencesController().setDisplayName('Alex', notifyCloud: false);
    });

    await tester.pumpWidget(
      AnimatedBuilder(
        animation: AppPreferencesController(),
        builder: (context, _) {
          final prefs = AppPreferencesController();
          return MaterialApp(
            theme: CalmTheme.lightThemeFor(prefs.visualTheme),
            darkTheme: CalmTheme.darkThemeFor(prefs.visualTheme),
            themeMode: prefs.themeMode,
            home: const SettingsScreen(),
          );
        },
      ),
    );
    await tester.pump();

    expect(find.text('Alex'), findsOneWidget);
    expect(find.text('Cloud Sync & Live Multi-Device'), findsOneWidget);
    expect(find.text('Advanced / Self-Hosted Backend'), findsNothing);
    expect(find.text('Save Credentials'), findsNothing);

    await tester.scrollUntilVisible(find.text('Appearance & Theme'), 250);
    await tester.pump();
    expect(find.text('Appearance & Theme'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('OPT 3'), findsOneWidget);
    expect(find.text('Vision Spatial Glass'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('OPT 12'), 250);
    await tester.pump();
    for (int opt = 4; opt <= 12; opt++) {
      expect(find.text('OPT $opt'), findsOneWidget);
    }

    await tester.scrollUntilVisible(find.text('OPT 8'), -250);
    await tester.pump();
    final opt8InkWell = tester.widget<InkWell>(
      find.ancestor(of: find.text('OPT 8'), matching: find.byType(InkWell)),
    );
    expect(opt8InkWell.onTap, isNotNull);
    await tester.runAsync(() async {
      await AppPreferencesController().setVisualTheme(
        OrbitoVisualTheme.nordic,
        notifyCloud: false,
      );
    });
    await tester.pump();
    expect(AppPreferencesController().visualTheme, OrbitoVisualTheme.nordic);

    await tester.scrollUntilVisible(find.text('OPT 3'), -250);
    await tester.pump();
    await tester.runAsync(() async {
      await AppPreferencesController().setVisualTheme(
        OrbitoVisualTheme.spatial,
        notifyCloud: false,
      );
    });
    await tester.pump();
    expect(AppPreferencesController().visualTheme, OrbitoVisualTheme.spatial);

    await tester.scrollUntilVisible(find.text('Evening Shutdown Routine'), 250);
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
    expect(
      find.text(
        'Android Home-Screen Widgets (${HomeWidgetService.androidWidgetCatalog.length})',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Add Home Widget'));
    await tester.pumpAndSettle();
    expect(find.text('Add Orbito Android Widget'), findsOneWidget);
    expect(find.text('Quick Capture & Daily Rituals'), findsOneWidget);
    expect(find.text('+ Capture Task / Thought'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text("Today's Habits"), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    final focusCtrl = FocusSessionController();
    await tester.runAsync(() async {
      focusCtrl.startPomodoro(
        focusMinutes: 25,
        breakMinutes: 5,
        rounds: 2,
        category: 'Deep Work',
        taskTitle: 'Ship Release',
        enableAudioLoop: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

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
    expect(find.text('Ship Release'), findsWidgets);
    expect(find.text('FOCUSING'), findsOneWidget);

    await tester.runAsync(() async {
      focusCtrl.abandonSession();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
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

  testWidgets('AndroidWidgetPreviewCard renders all widgets cleanly at 360px & routes widget deep links',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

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

    HomeWidgetService.triggerLaunchAction('voice_capture');
    expect(HomeWidgetService.pendingWidgetActionNotifier.value?.action, 'voice_capture');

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
    expect(
      find.byType(AndroidWidgetPreviewCard),
      findsNWidgets(HomeWidgetService.androidWidgetCatalog.length),
    );
    expect(find.text('+ Capture Task / Thought'), findsOneWidget);
  });

  testWidgets('FocusZenOverlay, StandBy Clock, SoundscapeStrip & +5m work cleanly without overflow',
      (tester) async {
    final focusCtrl = FocusSessionController();
    await tester.runAsync(() async {
      focusCtrl.startPomodoro(
        focusMinutes: 25,
        breakMinutes: 5,
        rounds: 2,
        category: 'Coding',
        taskTitle: 'Deep Zen Architecture',
        enableAudioLoop: false,
      );
      focusCtrl.extendSessionMinutes(5);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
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

    await tester.runAsync(() async {
      focusCtrl.abandonSession();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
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

  testWidgets('Knowledge Base, NoteEditor & GoalsMomentumBanner/GoalCard render cleanly at 360px',
      (tester) async {
    expect(
      NoteFormattingHelper.stripMarkdown('## **Key**\n> Finding\n- [x] Done'),
      'Key Finding • Done',
    );
    final noteStats = NoteFormattingHelper.computeStats('Hello world\n- [x] A\n- [ ] B');
    expect(noteStats.words, 9);
    expect(noteStats.totalCheckboxes, 2);
    expect(noteStats.checkedCheckboxes, 1);

    final sampleNote = Note(
      id: 'n_ui_1',
      title: 'System Design Vault',
      content: '## Core Architecture\n- [x] Offline sync\n- [ ] Cloud check',
      noteType: NoteType.research,
      tags: const ['architecture', 'q4'],
      isPinned: true,
      connectedGoalIds: const ['g1'],
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 10),
    );
    await tester.runAsync(() => sl<NoteRepository>().saveNote(sampleNote));

    final sampleGoals = [
      Goal(
        id: 'g_ui_1',
        title: 'Launch Orbito v2',
        description: 'Deliver refined widgets and second brain UX',
        timeframe: GoalTimeframe.weekly,
        targetDate: DateTime.now().add(const Duration(days: 3)),
        priority: Priority.high,
        milestones: const [
          GoalMilestone(id: 'm1', goalId: 'g_ui_1', title: 'Polish Notes', isCompleted: true),
          GoalMilestone(id: 'm2', goalId: 'g_ui_1', title: 'Ship Release', isCompleted: false),
        ],
        createdAt: DateTime.now().subtract(const Duration(days: 4)),
        updatedAt: DateTime.now(),
      ),
    ];

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    // 1. Upgraded KnowledgeBaseScreen + Grid NoteCard
    await tester.pumpWidget(const MaterialApp(home: KnowledgeBaseScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    expect(find.text('SECOND BRAIN VAULT'), findsOneWidget);
    expect(find.text('System Design Vault'), findsWidgets);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 170,
            child: NoteCard(
              note: sampleNote,
              compactGrid: true,
              onTap: () {},
              onTogglePin: () {},
              onDelete: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('1/2'), findsOneWidget);

    // 2. Upgraded NoteEditorView
    await tester.pumpWidget(
      MaterialApp(
        home: NoteEditorView(note: sampleNote, onSave: (_) {}),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Research'), findsOneWidget);
    expect(find.text('#architecture'), findsOneWidget);
    expect(find.text('Tag'), findsOneWidget);

    // 3. Upgraded GoalsMomentumBanner + GoalCard
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              GoalsMomentumBanner(
                title: 'WEEKLY TRAJECTORY',
                subtitle: 'Pace forecast',
                goals: sampleGoals,
                daysRemainingInPeriod: 3,
                periodUnitLabel: 'week',
              ),
              const SizedBox(height: 12),
              GoalCard(
                goal: sampleGoals.first,
                onToggleMilestone: (_) {},
                onEdit: () {},
                onDelete: () {},
                onAddMilestone: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('WEEKLY TRAJECTORY'), findsOneWidget);
    expect(find.text('50%'), findsWidgets);
    expect(find.text('Add Step'), findsOneWidget);
  });

  testWidgets('Knowledge Base folders, wiki-links, checkboxes, URL cards & wide split view work cleanly', (
    WidgetTester tester,
  ) async {
    final folder = NoteFolder(
      id: 'folder-kb-1',
      name: 'Systems',
      colorHex: '#6366F1',
      createdAt: DateTime.now(),
    );
    final repo = sl<NoteRepository>();
    await tester.runAsync(() async {
      await repo.saveFolder(folder);
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        await repo.deleteFolder(folder.id);
      });
    });

    final loadedFolders = repo.getAllFolders();
    expect(loadedFolders.any((f) => f.id == folder.id && f.name == 'Systems'), isTrue);

    // Formatting & Graph helper checks
    expect(
      NoteFormattingHelper.extractWikiLinkTitles('See [[System Design]] and [[Weekly Review]]'),
      equals(['System Design', 'Weekly Review']),
    );
    final linkedTarget = Note(
      id: 'note-target',
      title: 'System Design',
      content: 'Core architecture',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await tester.runAsync(() async {
      await repo.saveNote(linkedTarget);
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        await repo.deleteNote(linkedTarget.id);
      });
    });
    final referencingNote = Note(
      id: 'note-ref',
      title: 'Sprint Notes',
      content: 'Referencing [[System Design]]\n- [ ] Ship v1\nhttps://docs.flutter.dev/ui',
      folderId: folder.id,
      connectedHabitIds: const ['habit-1'],
      backlinkNoteIds: const ['note-target'],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    expect(
      NoteFormattingHelper.resolveBacklinkIds(
        referencingNote.content,
        [linkedTarget, referencingNote],
        excludeNoteId: referencingNote.id,
      ),
      equals(['note-target']),
    );
    final graph = NoteFormattingHelper.resolveGraphConnections(
      referencingNote,
      [linkedTarget, referencingNote],
    );
    expect(graph.outgoing.map((n) => n.id), equals(['note-target']));
    expect(
      NoteFormattingHelper.toggleCheckboxAtIndex('- [ ] Ship v1\n- [x] Done', 0),
      equals('- [x] Ship v1\n- [x] Done'),
    );
    expect(
      NoteFormattingHelper.extractUrls(referencingNote.content),
      equals(['https://docs.flutter.dev/ui']),
    );

    // NoteCard renders folder badge, habit pill & backlinks pill cleanly
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 340,
            child: NoteCard(
              note: referencingNote,
              folder: folder,
              onTap: () {},
              onTogglePin: () {},
              onDelete: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Systems'), findsOneWidget);
    expect(find.text('1 links'), findsOneWidget);

    // Wide NoteEditorView renders folder chip, dictation mic, split-view toggle & saved links
    tester.view.physicalSize = const Size(960, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Note? savedNote;
    await tester.pumpWidget(
      MaterialApp(
        home: NoteEditorView(
          note: referencingNote,
          onSave: (n) => savedNote = n,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Dictate into Note'), findsOneWidget);
    expect(find.byTooltip('Split Edit & Preview'), findsOneWidget);
    expect(find.text('SAVED LINKS (1)'), findsOneWidget);
    expect(find.text('WIKI LINKS & BACKLINKS'), findsOneWidget);

    // Toggle wide Split Edit & Preview and verify interactive checkbox toggling
    await tester.tap(find.byTooltip('Split Edit & Preview'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Single Pane'), findsOneWidget);
    final checkboxFinder = find.byIcon(Icons.check_box_outline_blank_rounded);
    expect(checkboxFinder, findsOneWidget);
    await tester.tap(checkboxFinder);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(savedNote?.content, contains('- [x] Ship v1'));
  });

  testWidgets('Knowledge Base Constellation Graph, Slash Commands & Callouts/Toggles work cleanly', (
    WidgetTester tester,
  ) async {
    // 1. Structured Callout + Collapsible Toggle parsing & checkbox indexing
    const structuredMarkdown = '''
Intro line
- [ ] First check

> [!TIP] Focus Insight
> - [ ] Tip check

>>> Architecture Specs
Hidden detail paragraph
- [x] Nested done
<<<
''';
    final blocks = NoteFormattingHelper.parseStructuredBlocks(structuredMarkdown);
    expect(blocks.length, equals(3));
    expect(blocks[0].kind, equals(NoteContentBlockKind.markdown));
    expect(blocks[0].checkboxOffset, equals(0));
    expect(blocks[1].kind, equals(NoteContentBlockKind.callout));
    expect(blocks[1].calloutType, equals(NoteCalloutType.tip));
    expect(blocks[1].title, equals('Focus Insight'));
    expect(blocks[1].checkboxOffset, equals(1));
    expect(blocks[2].kind, equals(NoteContentBlockKind.toggle));
    expect(blocks[2].title, equals('Architecture Specs'));
    expect(blocks[2].checkboxOffset, equals(2));

    expect(
      NoteFormattingHelper.toggleCheckboxAtIndex(structuredMarkdown, 1),
      contains('> - [x] Tip check'),
    );
    expect(
      NoteFormattingHelper.stripMarkdown('> [!TIP] Focus Insight\n>>> Section\n<<<'),
      isNot(contains('[!TIP]')),
    );

    // 2. Render Callouts, Toggles & live /slash command bar inside NoteEditorView
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final richNote = Note(
      id: 'rich-note-1',
      title: 'Deep Design',
      content: '> [!WARNING] Careful\n> Watch latency\n\n>>> Hidden Checklist\nDeep detail\n<<<',
      folderId: 'f-1',
      connectedGoalIds: const ['g-1'],
      connectedHabitIds: const ['h-1'],
      connectedTaskIds: const ['t-1'],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    Note? editedNote;
    await tester.pumpWidget(
      MaterialApp(
        home: NoteEditorView(
          note: richNote,
          onSave: (n) => editedNote = n,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Slash Commands (/)'), findsOneWidget);
    expect(find.byTooltip('Insert Smart Template'), findsOneWidget);

    // Open Slash Commands palette via toolbar button & insert /tip block
    await tester.tap(find.byTooltip('Slash Commands (/)'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('/tip · Tip callout box'), findsOneWidget);
    await tester.tap(find.textContaining('/tip · Tip callout box'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(editedNote?.content, contains('> [!TIP] Pro Tip'));

    // Switch to Preview mode and expand Collapsible Toggle
    await tester.tap(find.byTooltip('Preview Note'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Careful'), findsOneWidget);
    expect(find.text('Hidden Checklist'), findsOneWidget);
    expect(find.text('Deep detail', findRichText: true), findsNothing);
    await tester.tap(find.text('Hidden Checklist'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Deep detail', findRichText: true), findsOneWidget);

    // 3. Knowledge Constellation deterministic graph & interactive rendering at 360px
    final folder = NoteFolder(
      id: 'f-1',
      name: 'Engineering',
      colorHex: '#6366F1',
      createdAt: DateTime.now(),
    );
    final goal = Goal(
      id: 'g-1',
      title: 'Launch Orbito v2',
      timeframe: GoalTimeframe.monthly,
      targetDate: DateTime(2026, 12, 31),
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 1),
    );
    final habit = Habit(
      id: 'h-1',
      title: 'Daily Architecture Review',
      startDate: DateTime(2026, 12, 1),
      createdAt: DateTime(2026, 12, 1),
    );
    final task = TaskItem(
      id: 't-1',
      title: 'Ship Constellation',
      plannedDate: '2026-12-10',
      createdAt: DateTime(2026, 12, 1),
    );

    final layout = buildKnowledgeConstellationLayout(
      notes: [richNote],
      folders: [folder],
      tasks: [task],
      goals: [goal],
      habits: [habit],
      primaryColor: const Color(0xFF3D5A45),
    );
    expect(layout.nodes.length, equals(5));
    expect(layout.edges.length, equals(4));

    Note? openedFromMap;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: KnowledgeConstellationView(
              notes: [richNote],
              folders: [folder],
              tasks: [task],
              goals: [goal],
              habits: [habit],
              onOpenNote: (n) => openedFromMap = n,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Deep Design'), findsOneWidget);
    expect(find.text('Engineering'), findsOneWidget);
    expect(find.text('Launch Orbito v2'), findsOneWidget);

    // Select a note node to open the inspector and jump into the note
    await tester.tap(find.text('Deep Design'));
    await tester.pump();
    expect(find.text('Open Note'), findsOneWidget);
    await tester.tap(find.text('Open Note'));
    await tester.pump();
    expect(openedFromMap?.id, equals(richNote.id));
  });

  testWidgets('Jira Day Board, Auto-Scheduler, Recurring Tasks, Goal Linker & Streak Freeze work cleanly', (
    WidgetTester tester,
  ) async {
    // 1. Recurring Task date calculation & spawning
    expect(
      PlannerRepository.computeNextRecurrenceDate('2026-12-11', 'weekdays'), // Friday -> Monday
      equals('2026-12-14'),
    );
    expect(
      PlannerRepository.computeNextRecurrenceDate('2026-12-10', 'weekly'),
      equals('2026-12-17'),
    );

    final plannerRepo = sl<PlannerRepository>();
    final recurringTask = TaskItem(
      id: 'rec-task-1',
      title: 'Daily Standup Brief',
      plannedDate: '2026-12-10',
      dueTime: 'morning',
      createdAt: DateTime(2026, 12, 10),
    );
    await tester.runAsync(() async {
      await plannerRepo.saveTask(recurringTask);
      await plannerRepo.setTaskRecurrence(recurringTask.id, 'daily');
      final spawned = await plannerRepo.scheduleNextRecurrenceIfNeeded(
        recurringTask.copyWith(status: TaskStatus.completed),
      );
      expect(spawned?.plannedDate, equals('2026-12-11'));
      expect(plannerRepo.getTaskRecurrence(spawned!.id), equals('daily'));
      await plannerRepo.deleteTask(recurringTask.id);
      await plannerRepo.deleteTask(spawned.id);
    });

    // 2. Hourly Auto-Scheduler respects occupied slots and DayPart windows
    final tBlocked = TaskItem(
      id: 'tb-1',
      title: 'Blocked 9AM',
      plannedDate: '2026-12-10',
      dueTime: '09:00',
      createdAt: DateTime(2026, 12, 10),
    );
    final tMorning = TaskItem(
      id: 'tb-2',
      title: 'Deep Morning Craft',
      plannedDate: '2026-12-10',
      dueTime: 'morning',
      createdAt: DateTime(2026, 12, 10),
    );
    final scheduledUpdates = PlannerScheduleHelper.autoScheduleTasksIntoFreeHours([tBlocked, tMorning]);
    expect(scheduledUpdates.length, equals(1));
    expect(scheduledUpdates.first.dueTime, equals('08:00'));

    // 3. Streak Freeze Shield preserves current streak without faking completion rate
    final shieldHabit = Habit(
      id: 'shield-h1',
      title: 'Read 20 Pages',
      startDate: DateTime(2026, 12, 1),
      createdAt: DateTime(2026, 12, 1),
    );
    final streakWithFreeze = StreakCalculator.calculateCurrentStreak(
      habit: shieldHabit,
      referenceDate: DateTime(2026, 12, 10),
      completions: [
        HabitCompletion(
          id: 'c1',
          habitId: 'shield-h1',
          completionDate: '2026-12-08',
          status: 'completed',
          completedAt: DateTime(2026, 12, 8),
        ),
        HabitCompletion(
          id: 'c2',
          habitId: 'shield-h1',
          completionDate: '2026-12-09',
          status: 'frozen',
          completedValue: 0,
          completedAt: DateTime(2026, 12, 9),
        ),
        HabitCompletion(
          id: 'c3',
          habitId: 'shield-h1',
          completionDate: '2026-12-10',
          status: 'completed',
          completedAt: DateTime(2026, 12, 10),
        ),
      ],
    );
    expect(streakWithFreeze, equals(3));

    // 4. GoalProgressLinker advances Goal progress when linked Task or Habit completes
    final goalRepo = sl<GoalRepository>();
    final linkedGoal = Goal(
      id: 'goal-auto-1',
      title: 'Finish System Overhaul',
      timeframe: GoalTimeframe.weekly,
      targetDate: DateTime(2026, 12, 20),
      progressPercentage: 20,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 1),
    );
    await tester.runAsync(() async {
      await goalRepo.saveGoal(linkedGoal);
      await GoalProgressLinker.setLinkedHabitIds(linkedGoal.id, ['shield-h1']);
      final afterHabit = await GoalProgressLinker.advanceGoalsForCompletedHabit('shield-h1');
      expect(afterHabit.single.progressPercentage, equals(30));

      final afterTask = await GoalProgressLinker.advanceGoalForCompletedTask(
        TaskItem(
          id: 'task-goal-1',
          title: 'Milestone Step',
          plannedDate: '2026-12-10',
          status: TaskStatus.completed,
          connectedGoalId: linkedGoal.id,
          createdAt: DateTime(2026, 12, 10),
        ),
      );
      expect(afterTask?.progressPercentage, equals(45));
      await goalRepo.deleteGoal(linkedGoal.id);
    });

    // 5. PlannerDayBoardView renders all 5 Jira DayPart lanes cleanly at 360px
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: PlannerDayBoardView(
              tasks: [tBlocked, tMorning],
              onMoveTaskToDayPart: (_, _) {},
              onToggleTask: (_) {},
              onFocusTask: (_) {},
              onAddTaskInDayPart: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Morning'), findsOneWidget);
    expect(find.text('Afternoon'), findsOneWidget);
    expect(find.text('Deep Morning Craft'), findsOneWidget);
  });

  testWidgets('Web Shortcuts, Command Palette, Focus Debrief, Habit Shield Card, Audio Brief & Orbital Review work cleanly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 1. FocusNoteDebriefHelper creates/appends Focus Scratchpad & Debrief note cleanly
    await tester.runAsync(() async {
      final savedFocusNote = await FocusNoteDebriefHelper.appendEntryToNote(
        entryText: 'Shipped command palette tests',
        sessionTitle: 'Architecture Sprint',
        focusedMinutes: 25,
      );
      expect(savedFocusNote, isNotNull);
      expect(savedFocusNote!.content, contains('Shipped command palette tests'));
      await sl<NoteRepository>().deleteNote(savedFocusNote.id);
    });

    // 2. VoiceBriefingGenerator includes Behind-Pace Goals in Morning Audio Briefing
    final behindGoal = Goal(
      id: 'g-behind',
      title: 'Publish Orbito Web',
      timeframe: GoalTimeframe.weekly,
      targetDate: DateTime(2026, 12, 11),
      progressPercentage: 10,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 1),
    );
    final brief = VoiceBriefingGenerator.generateMorningBriefing(
      userName: 'Saumya',
      date: DateTime(2026, 12, 10),
      todayTasks: const [],
      scheduledHabits: const [],
      todayCompletions: const [],
      activeGoals: [behindGoal],
    );
    expect(brief.fullSpeechText, contains('Publish Orbito Web'));

    // 3. KeyboardShortcutsScreen renders cleanly at 360px
    await tester.pumpWidget(
      const MaterialApp(
        home: KeyboardShortcutsScreen(),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Web Keyboard Shortcuts'), findsOneWidget);
    expect(find.text('Universal Command Palette'), findsOneWidget);

    // 4. OrbitoCommandPalette filters & renders commands cleanly
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: OrbitoCommandPalette(hostContext: ctx),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Brief My Day (Audio Briefing)'), findsOneWidget);
    expect(find.text('View All Keyboard Shortcuts'), findsOneWidget);

    // 5. HabitCard displays Shielded badge & shield/micro-journal triggers cleanly
    final shieldedItem = HabitWithStats(
      habit: Habit(
        id: 'h-shield-ui',
        title: 'Meditation',
        startDate: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      ),
      isCompletedToday: false,
      isFrozenToday: true,
      shieldsRemaining: 1,
      todayJournalNote: 'Calm focus breathing',
      currentStreak: 12,
      longestStreak: 14,
      completionRate: 90,
      completions: const [],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: HabitCard(
              item: shieldedItem,
              onToggle: () {},
              onTap: () {},
              onUseShield: () {},
              onLogJournal: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('SHIELDED'), findsOneWidget);
    expect(find.textContaining('Calm focus breathing'), findsOneWidget);

    // 6. OrbitalWeeklyReviewSheet renders 4-slide story cleanly at 360px
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: OrbitalWeeklyReviewSheet(),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Weekly Orbital Review'), findsOneWidget);
    expect(find.text('SLIDE 1 / 4 • FOCUS & FLOW'), findsOneWidget);
  });

  test('GlobalUndoService, DayProfile capacity, Someday shelf, Blueprints, Freeze reasons & Heat clock calculations work accurately', () async {
    // 1. GlobalUndoService (#17)
    var restored = false;
    final undoSvc = GlobalUndoService();
    undoSvc.record(
      label: 'Deleted task "Verify"',
      autoHide: false,
      undoAction: () async {
        restored = true;
      },
    );
    expect(undoSvc.hasUndoableAction, isTrue);
    expect(undoSvc.activeToastEntry?.label, contains('Verify'));
    final didUndo = await undoSvc.undoLatest();
    expect(didUndo, isTrue);
    expect(restored, isTrue);
    expect(undoSvc.activeToastEntry, isNull);

    // 2. Weekday Focus vs Weekend Recharge capacity (#36)
    final prefs = AppPreferencesController();
    await prefs.setDayProfileConfiguration(
      weekdayHours: 6.0,
      weekendHours: 2.0,
      weekendRechargeMode: true,
    );
    final wednesday = DateTime(2026, 12, 9); // Weekday (Wed)
    final sunday = DateTime(2026, 12, 13); // Weekend (Sun)
    expect(prefs.effectiveDailyCapacityHours(wednesday), 6.0);
    expect(prefs.effectiveDailyCapacityHours(sunday), 2.0);
    await prefs.setDayProfileConfiguration(weekendRechargeMode: false);
    expect(prefs.effectiveDailyCapacityHours(sunday), 6.0);

    // 3. Planner Someday Parking Lot (#3) & Day Blueprints (#22)
    final plannerRepo = sl<PlannerRepository>();
    final task = TaskItem(
      id: 't-someday-1',
      title: 'Research acoustic panels',
      plannedDate: '2026-12-10',
      priority: Priority.medium,
      estimatedDurationMinutes: 45,
      createdAt: DateTime(2026, 12, 10),
    );
    await plannerRepo.saveTask(task);
    await plannerRepo.moveTaskToSomeday(task);
    expect(
      plannerRepo.getSomedayTasks().any((t) => t.id == 't-someday-1'),
      isTrue,
    );
    await plannerRepo.pullTaskFromSomeday(
      plannerRepo.getSomedayTasks().firstWhere((t) => t.id == 't-someday-1'),
      '2026-12-10',
    );
    expect(
      plannerRepo.getSomedayTasks().any((t) => t.id == 't-someday-1'),
      isFalse,
    );

    await plannerRepo.saveBlueprintFromTasks('Deep Writing Block', [task]);
    final customBp = plannerRepo
        .getDayBlueprints()
        .where((b) => b['name'] == 'Deep Writing Block')
        .firstOrNull;
    expect(customBp, isNotNull);
    final stamped = await plannerRepo.applyBlueprintToDate(
      customBp!['id'].toString(),
      '2026-12-15',
    );
    expect(stamped.length, 1);
    expect(stamped.first.title, 'Research acoustic panels');
    expect(stamped.first.plannedDate, '2026-12-15');

    // 4. Streak Shield Freeze Reason breakdown (#28)
    final completions = [
      HabitCompletion(
        id: 'c1',
        habitId: 'h1',
        completionDate: '2026-12-08',
        status: 'frozen',
        notes: '[Freeze Reason: Travel]',
        completedAt: DateTime(2026, 12, 8),
      ),
      HabitCompletion(
        id: 'c2',
        habitId: 'h1',
        completionDate: '2026-12-09',
        status: 'frozen',
        notes: '[Freeze Reason: Travel] flight delay',
        completedAt: DateTime(2026, 12, 9),
      ),
      HabitCompletion(
        id: 'c3',
        habitId: 'h2',
        completionDate: '2026-12-10',
        status: 'frozen',
        notes: '[Freeze Reason: Low Energy]',
        completedAt: DateTime(2026, 12, 10),
      ),
    ];
    final patterns = StreakCalculator.summarizeFreezePatterns(completions);
    expect(patterns.first.reason, 'Travel');
    expect(patterns.first.count, 2);
    expect(patterns.last.reason, 'Low Energy');
    expect(patterns.last.count, 1);

    // 5. PeakFocusHeatClock hourly rollup (#34)
    final sessions = [
      FocusSession(
        id: 'fs-9am',
        mode: FocusMode.pomodoro,
        subMode: FocusSubMode.pomodoroCycle,
        taskTitle: 'Morning Deep Focus',
        plannedDurationSeconds: 1800,
        actualDurationSeconds: 2700, // 45m
        achievedTagId: 'deep_starter',
        achievedTagName: 'Deep Starter',
        xpEarned: 50,
        sessionDate: '2026-12-10',
        startedAt: DateTime(2026, 12, 10, 9, 15),
        completedAt: DateTime(2026, 12, 10, 10, 0),
        isCompleted: true,
      ),
      FocusSession(
        id: 'fs-2pm',
        mode: FocusMode.pomodoro,
        subMode: FocusSubMode.pomodoroCycle,
        taskTitle: 'Afternoon Deep Focus',
        plannedDurationSeconds: 1500,
        actualDurationSeconds: 1500, // 25m
        achievedTagId: 'deep_starter',
        achievedTagName: 'Deep Starter',
        xpEarned: 40,
        sessionDate: '2026-12-10',
        startedAt: DateTime(2026, 12, 10, 14, 0),
        completedAt: DateTime(2026, 12, 10, 14, 25),
        isCompleted: true,
      ),
    ];
    final heat = PeakFocusHeatClock.computeHourlyFocusMap(sessions);
    expect(heat.peakHour, 9);
    expect(heat.peakMinutes, 45);
    expect(heat.hourlyMinutes[14], 25);
  });

  testWidgets('Week Matrix, Someday Shelf, Multi-Track Mixer, Heat Clock, Sync Queue Inspector & Dual-Note Reference render cleanly', (tester) async {
    tester.view.physicalSize = const Size(360, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final sampleTask = TaskItem(
      id: 'w-task-1',
      title: 'Draft roadmap',
      plannedDate: '2026-12-07',
      priority: Priority.high,
      estimatedDurationMinutes: 30,
      createdAt: DateTime(2026, 12, 7),
    );

    // 1. PlannerWeekMatrixView (#13) at 360px
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: PlannerWeekMatrixView(
              referenceDate: DateTime(2026, 12, 10),
              allTasks: [sampleTask],
              onMoveTaskToDate: (_, _) {},
              onToggleTask: (_) {},
              onFocusTask: (_) {},
              onAddTaskOnDate: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('7-DAY WEEK MATRIX'), findsOneWidget);
    expect(find.text('Draft roadmap'), findsOneWidget);

    // 2. PlannerSomedayShelfView (#3) at 360px
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: PlannerSomedayShelfView(
              somedayTasks: [sampleTask],
              onAddSomedayTask: (_) async {},
              onPullToToday: (_) {},
              onDeleteSomeday: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('SOMEDAY / WAITING FOR SHELF'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);

    // 3. PeakFocusHeatClock (#34) at 360px
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: PeakFocusHeatClock(
              sessions: [
                FocusSession(
                  id: 'fs-clock',
                  mode: FocusMode.pomodoro,
                  subMode: FocusSubMode.pomodoroCycle,
                  taskTitle: 'Clock Session',
                  plannedDurationSeconds: 1800,
                  actualDurationSeconds: 1800,
                  achievedTagId: 'deep_starter',
                  achievedTagName: 'Deep Starter',
                  xpEarned: 50,
                  sessionDate: '2026-12-10',
                  startedAt: DateTime(2026, 12, 10, 10, 0),
                  completedAt: DateTime(2026, 12, 10, 10, 30),
                  isCompleted: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('24-HOUR PEAK FOCUS HEAT CLOCK'), findsOneWidget);
    expect(find.textContaining('Peak: 10 AM'), findsOneWidget);

    // 4. FocusSoundscapeStrip (#5) multi-track Mix drawer toggle
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(12),
            child: FocusSoundscapeStrip(),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Mix'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    expect(find.byType(Slider), findsAtLeastNWidgets(4));
    expect(find.text('0%'), findsNWidgets(4));

    // 5. SyncQueueInspectorSheet (#10) at 360px
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SyncQueueInspectorSheet(),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Offline Sync Queue & Conflict Guard'), findsOneWidget);
    expect(find.text('CONFLICT RESOLUTION GUARD'), findsOneWidget);

    // 6. Dual-Note Side-by-Side Reference (#33) on wide viewport (>= 850px)
    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1.0;
    final noteA = Note(
      id: 'n-ref-a',
      title: 'Primary Draft',
      content: '# Working Note',
      createdAt: DateTime(2026, 12, 10),
      updatedAt: DateTime(2026, 12, 10),
    );
    final noteB = Note(
      id: 'n-ref-b',
      title: 'Architecture Spec',
      content: 'Core constraints and latency budget.',
      createdAt: DateTime(2026, 12, 10),
      updatedAt: DateTime(2026, 12, 10),
    );
    await tester.runAsync(() async {
      await sl<NoteRepository>().saveNote(noteA);
      await sl<NoteRepository>().saveNote(noteB);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: NoteEditorView(
          note: noteA,
          onSave: (_) async {},
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final refBtn = find.byKey(const ValueKey('dual_note_reference_button'));
    expect(refBtn, findsOneWidget);
    await tester.tap(refBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Architecture Spec').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    expect(find.text('REFERENCE'), findsOneWidget);
    expect(find.text('Cite'), findsOneWidget);
  });

  test('Priority/Status, Attachments, Optional Pomodoro & Completed-Bottom/Remaining-Top sorting work for Tasks and Habits', () {
    final att = const EmbeddedAttachment(
      label: 'Design Spec PDF',
      url: 'https://example.com/spec.pdf',
      type: 'doc',
    );
    final habitRaw = Habit(
      id: 'h-meta-1',
      title: 'Deep Research Reading',
      priority: Priority.urgent,
      status: TaskStatus.inProgress,
      pomodoroMinutes: 45,
      attachments: [att],
      connectedNoteIds: const ['n-ref-b'],
      stackOrder: -2,
      startDate: DateTime(2026, 12, 1),
      createdAt: DateTime(2026, 12, 1),
    );
    final habitRoundTrip = Habit.fromMap(habitRaw.toMap());
    expect(habitRoundTrip.priority, Priority.urgent);
    expect(habitRoundTrip.status, TaskStatus.inProgress);
    expect(habitRoundTrip.pomodoroMinutes, 45);
    expect(habitRoundTrip.attachments, [att]);
    expect(habitRoundTrip.connectedNoteIds, ['n-ref-b']);
    expect(habitRoundTrip.stackOrder, -2);

    final habitCompleted = HabitWithStats(
      habit: habitRaw.copyWith(title: 'Done Habit'),
      isCompletedToday: true,
      currentStreak: 3,
      longestStreak: 5,
      completionRate: 80,
      completions: const [],
    );
    final habitBlocked = HabitWithStats(
      habit: Habit(
        id: 'h-blocked',
        title: 'Blocked Habit',
        priority: Priority.high,
        status: TaskStatus.blocked,
        startDate: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      ),
      isCompletedToday: false,
      currentStreak: 1,
      longestStreak: 1,
      completionRate: 50,
      completions: const [],
    );
    final habitActiveUrgent = HabitWithStats(
      habit: habitRaw,
      isCompletedToday: false,
      currentStreak: 4,
      longestStreak: 4,
      completionRate: 90,
      completions: const [],
    );
    final loadedHabits = HabitsLoaded(
      habitsWithStats: [habitCompleted, habitBlocked, habitActiveUrgent],
    );
    final orderedHabits = loadedHabits.filteredHabits;
    expect(orderedHabits[0].habit.id, 'h-meta-1'); // InProgress Urgent at top
    expect(orderedHabits[1].habit.id, 'h-blocked'); // Remaining Blocked second
    expect(orderedHabits[2].habit.title, 'Done Habit'); // Completed sinks to bottom

    // Tasks sorting: Completed sinks down, remaining bubbles up by Top/Status/Priority/StackOrder
    final doneTask = TaskItem(
      id: 't-done',
      title: 'Already Done Top Priority',
      plannedDate: '2026-12-10',
      priority: Priority.urgent,
      status: TaskStatus.completed,
      isTopPriority: true,
      createdAt: DateTime(2026, 12, 10),
    );
    final pendingLow = TaskItem(
      id: 't-low',
      title: 'Low Priority Active',
      plannedDate: '2026-12-10',
      priority: Priority.low,
      status: TaskStatus.notStarted,
      createdAt: DateTime(2026, 12, 10),
    );
    final pendingUrgent = TaskItem(
      id: 't-urg',
      title: 'Urgent Active With Research',
      plannedDate: '2026-12-10',
      priority: Priority.urgent,
      status: TaskStatus.inProgress,
      pomodoroMinutes: 50,
      attachments: [att],
      connectedNoteIds: const ['n-ref-b'],
      stackOrder: -5,
      createdAt: DateTime(2026, 12, 10),
    );
    final taskRoundTrip = TaskItem.fromMap(pendingUrgent.toMap());
    expect(taskRoundTrip.effectivePomodoroMinutes, 50);
    expect(taskRoundTrip.attachments, [att]);
    expect(taskRoundTrip.stackOrder, -5);

    final plannerState = PlannerLoaded(
      selectedDate: DateTime(2026, 12, 10),
      tasksForDate: [doneTask, pendingLow, pendingUrgent],
      unfinishedYesterdayTasks: const [],
    );
    final orderedTasks = plannerState.orderedTasks;
    expect(orderedTasks[0].id, 't-urg');
    expect(orderedTasks[1].id, 't-low');
    expect(orderedTasks[2].id, 't-done');

    expect(
      SupabaseService.optionalColumnsByTable['habits'],
      containsAll(['priority', 'status', 'pomodoro_minutes', 'attachments', 'connected_note_ids', 'stack_order']),
    );
    expect(
      SupabaseService.optionalColumnsByTable['tasks'],
      containsAll(['attachments', 'pomodoro_minutes', 'stack_order']),
    );
  });

  testWidgets('HabitCard, TaskTile, TaskEditSheet, HabitFormDialog & Sunsama Weekly Plan + Calendar Dock render cleanly', (tester) async {
    tester.view.physicalSize = const Size(360, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final refNote = Note(
      id: 'n-sunsama-res',
      title: 'Sunsama Paper',
      content: 'Research summary.',
      createdAt: DateTime(2026, 12, 7),
      updatedAt: DateTime(2026, 12, 7),
    );
    await tester.runAsync(() async {
      await sl<NoteRepository>().saveNote(refNote);
    });

    const att = EmbeddedAttachment(
      label: 'Architecture PDF',
      url: 'https://example.com/arch.pdf',
      type: 'doc',
    );

    // 1. HabitCard with Priority, Status, Optional Pomodoro, Attachment & Research Note at 360px
    final habitItem = HabitWithStats(
      habit: Habit(
        id: 'h-ui-prio',
        title: 'Algorithms Practice',
        priority: Priority.urgent,
        status: TaskStatus.inProgress,
        pomodoroMinutes: 45,
        attachments: const [att],
        connectedNoteIds: const ['n-sunsama-res'],
        startDate: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      ),
      isCompletedToday: false,
      currentStreak: 5,
      longestStreak: 8,
      completionRate: 85,
      completions: const [],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: HabitCard(
              item: habitItem,
              onToggle: () {},
              onTap: () {},
              onFocusHabit: () {},
              onCycleStatus: () {},
              onMoveUpStack: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Urgent'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Pomodoro 45m'), findsOneWidget);
    expect(find.text('Architecture PDF'), findsOneWidget);
    expect(find.text('Sunsama Paper'), findsOneWidget);

    // 2. TaskTile with Status, Optional Pomodoro & Research Note at 360px
    final mondayTask = TaskItem(
      id: 't-sunsama-1',
      title: 'Build weekly planning view',
      plannedDate: '2026-12-07',
      dueTime: '10:30',
      priority: Priority.high,
      status: TaskStatus.blocked,
      estimatedDurationMinutes: 60,
      pomodoroMinutes: 30,
      category: 'Product',
      subtasks: const [
        TaskSubtask(id: 's1', title: 'Mockups', isCompleted: true),
        TaskSubtask(id: 's2', title: 'Data model', isCompleted: false),
      ],
      attachments: const [att],
      connectedNoteIds: const ['n-sunsama-res'],
      createdAt: DateTime(2026, 12, 7),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: TaskTile(
              task: mondayTask,
              onToggle: () {},
              onToggleSubtask: (_) {},
              onMoveToTomorrow: () {},
              onDelete: () {},
              onFocusTask: () {},
              onCycleStatus: () {},
              onEditDetails: () {},
              onMoveUpStack: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Blocked'), findsOneWidget);
    expect(find.text('30m'), findsOneWidget);
    expect(find.text('Sunsama Paper'), findsOneWidget);

    // 3. TaskEditSheet & HabitFormDialog render attachment/research editors at 360px
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskEditSheet(
            task: mondayTask,
            onSave: (_) async {},
            onLaunchPomodoro: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('TASK DETAILS, STACK & RESEARCH'), findsOneWidget);
    expect(find.text('Embed Attachments & Research Links'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HabitFormDialog(habit: habitItem.habit),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Edit Habit'), findsOneWidget);
    expect(find.text('Optional Pomodoro Timer'), findsOneWidget);

    // 4. Sunsama-Style Weekly Plan + Docked Hourly Calendar at 1100px desktop width
    tester.view.physicalSize = const Size(1100, 780);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: PlannerWeekMatrixView(
              referenceDate: DateTime(2026, 12, 7),
              allTasks: [mondayTask],
              onMoveTaskToDate: (_, _) {},
              onToggleTask: (_) {},
              onFocusTask: (_) {},
              onAddTaskOnDate: (_) {},
              onToggleSubtask: (_, _) {},
              onScheduleTaskDateAndHour: (_, _, _) {},
              onEditTask: (_) {},
              dailyCapacityHours: 6.0,
              habitsWithStats: [habitItem],
              onToggleHabit: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('7-DAY WEEK MATRIX'), findsOneWidget);
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('Add task'), findsWidgets);
    expect(find.text('Mockups'), findsOneWidget);
    expect(find.text('10 AM'), findsOneWidget);
  });

  testWidgets(
      'OrbitoVisualTheme presets (Opt 3-12) & ResponsiveScaffold Floating Capsule / Sidebar render cleanly',
      (tester) async {
    expect(OrbitoVisualTheme.values.map((e) => e.optionNumber).toList(),
        [3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
    for (final preset in OrbitoVisualTheme.values) {
      final light = CalmTheme.lightThemeFor(preset);
      final dark = CalmTheme.darkThemeFor(preset);
      expect(light.extension<OrbitoThemeSpec>()?.visualTheme, preset);
      expect(dark.extension<OrbitoThemeSpec>()?.visualTheme, preset);
    }

    // Mobile Floating Capsule Nav (360px)
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
        home: const ResponsiveScaffold(
          currentIndex: 0,
          currentLocation: '/',
          child: Center(
            child: CalmCard(
              elevatedGlow: true,
              child: Text('Spatial Glass Bento'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('Spatial Glass Bento'), findsOneWidget);

    // Wide Desktop Sidebar Dock (1200px)
    tester.view.physicalSize = const Size(1200, 800);
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.obsidian),
        home: const ResponsiveScaffold(
          currentIndex: 1,
          currentLocation: '/planner',
          child: Center(child: Text('Planner Content')),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Quick Capture'), findsOneWidget);
    expect(find.text('Planner Content'), findsOneWidget);
  });
}
