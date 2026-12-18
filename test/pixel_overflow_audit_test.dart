import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/network/supabase_service.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/focus_alarm_service.dart';
import 'package:orbito/core/services/focus_session_controller.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/core/sync/sync_manager.dart';
import 'package:orbito/core/theme/calm_theme.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/assistant/data/repositories/assistant_repository.dart';
import 'package:orbito/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:orbito/features/focus/data/repositories/focus_repository.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/presentation/screens/focus_centre_screen.dart';
import 'package:orbito/features/goals/data/repositories/goal_repository.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/models/goal_milestone.dart';
import 'package:orbito/features/habits/data/repositories/habit_repository.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/habits/presentation/screens/habits_screen.dart';
import 'package:orbito/features/insights/data/repositories/insights_repository.dart';
import 'package:orbito/features/insights/presentation/screens/insights_screen.dart';
import 'package:orbito/features/knowledge_base/data/repositories/note_repository.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/knowledge_base/presentation/screens/knowledge_base_screen.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/planner/presentation/screens/planner_screen.dart';
import 'package:orbito/features/settings/presentation/screens/settings_screen.dart';
import 'package:orbito/shared/models/common_enums.dart';
import 'package:orbito/shared/widgets/responsive_scaffold.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tempDir = Directory.systemTemp.createTempSync('orbito_overflow_audit_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tempDir.path,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (_) async => 1);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.example.orbito/focus_alarm'),
          (_) async => true,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('home_widget'), (_) async => null);

    await sl.reset();
    final storage = LocalStorageService();
    await storage.init();
    await storage.clearAllUserData();
    final supabase = SupabaseService();

    sl.registerSingleton<LocalStorageService>(storage);
    AppPreferencesController().loadFromStorage();
    await AppPreferencesController().setOnboardingCompleted(true, notifyCloud: false);
    sl.registerSingleton<SupabaseService>(supabase);
    sl.registerSingleton<SyncManager>(SyncManager(storage: storage, supabase: supabase));
    sl.registerLazySingleton<HabitRepository>(() => HabitRepository(storage: storage, supabase: supabase));
    sl.registerLazySingleton<PlannerRepository>(() => PlannerRepository(storage: storage, supabase: supabase));
    sl.registerLazySingleton<GoalRepository>(() => GoalRepository(storage: storage, supabase: supabase));
    sl.registerLazySingleton<NoteRepository>(() => NoteRepository(storage: storage, supabase: supabase));
    sl.registerLazySingleton<FocusRepository>(() => FocusRepository(storage: storage, supabase: supabase));
    sl.registerLazySingleton<InsightsRepository>(
      () => InsightsRepository(
        storage: storage,
        supabase: supabase,
        habitRepo: sl<HabitRepository>(),
        plannerRepo: sl<PlannerRepository>(),
      ),
    );
    sl.registerLazySingleton<AssistantRepository>(
      () => AssistantRepository(
        storage: storage,
        supabase: supabase,
        plannerRepo: sl<PlannerRepository>(),
        habitRepo: sl<HabitRepository>(),
        goalRepo: sl<GoalRepository>(),
        noteRepo: sl<NoteRepository>(),
      ),
    );

    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final oldStr = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 2)));

    // Seed realistic dense + long data so overflows surface clearly
    await sl<HabitRepository>().saveHabit(
      Habit(
        id: 'audit_h1',
        title: 'Deep Morning Architecture Reading & Synthesis Practice',
        category: 'Learning',
        priority: Priority.urgent,
        pomodoroMinutes: 45,
        startDate: now.subtract(const Duration(days: 14)),
        createdAt: now.subtract(const Duration(days: 14)),
      ),
    );
    await storage.saveCompletion(
      'audit_h1',
      todayStr,
      HabitCompletion(
        id: 'audit_hc1',
        habitId: 'audit_h1',
        completionDate: todayStr,
        completedAt: now,
      ).toMap(),
    );

    await sl<PlannerRepository>().saveTask(
      TaskItem(
        id: 'audit_t1',
        title: 'Refactor Distributed Sync Pipeline & Eliminate RenderFlex Pixel Overflows Across Viewports',
        category: 'Engineering',
        priority: Priority.urgent,
        status: TaskStatus.inProgress,
        isTopPriority: true,
        estimatedDurationMinutes: 90,
        actualDurationMinutes: 45,
        plannedDate: todayStr,
        dueTime: '09:30',
        postponedCount: 3,
        subtasks: const [
          TaskSubtask(id: 'st1', title: 'Audit narrow 320px and 360px layouts'),
          TaskSubtask(id: 'st2', title: 'Remove redundant GPU BackdropFilters'),
        ],
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
    );
    await sl<PlannerRepository>().saveTask(
      TaskItem(
        id: 'audit_t2',
        title: 'Deferred Yesterday Backlog Specification Document',
        category: 'Work',
        priority: Priority.high,
        estimatedDurationMinutes: 60,
        plannedDate: oldStr,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    );

    await sl<GoalRepository>().saveGoal(
      Goal(
        id: 'audit_g1',
        title: 'Deliver Zero-Jank 60 FPS Responsive Release Build Across Web & Android',
        timeframe: GoalTimeframe.weekly,
        targetDate: now.add(const Duration(days: 4)),
        progressPercentage: 65,
        milestones: const [
          GoalMilestone(id: 'm1', goalId: 'audit_g1', title: 'Eliminate Pixel Overflows', isCompleted: true),
          GoalMilestone(id: 'm2', goalId: 'audit_g1', title: 'Ship Service Worker CacheFix', isCompleted: false),
        ],
        createdAt: now.subtract(const Duration(days: 3)),
        updatedAt: now,
      ),
    );

    await sl<NoteRepository>().saveNote(
      Note(
        id: 'audit_n1',
        title: 'Orbito Architecture & CanvasKit Performance Field Notes (2026)',
        content: '# Notes\n- [ ] Test **long markdown headings** and [[Second Brain]] links cleanly\n> [!TIP] Great speed tip',
        tags: const ['architecture', 'performance', 'flutter-web'],
        isPinned: true,
        noteType: NoteType.research,
        createdAt: now.subtract(const Duration(days: 5)),
        updatedAt: now,
      ),
    );

    await sl<FocusRepository>().saveSession(
      FocusSession(
        id: 'audit_fs1',
        mode: FocusMode.pomodoro,
        subMode: FocusSubMode.pomodoroCycle,
        focusCategory: 'Deep Work',
        taskTitle: 'Refactor Distributed Sync Pipeline',
        connectedTaskId: 'audit_t1',
        plannedDurationSeconds: 1500,
        actualDurationSeconds: 1500,
        pomodoroRoundsCompleted: 1,
        achievedTagId: 'pomodoro_striker',
        achievedTagName: 'Pomodoro Striker',
        xpEarned: 85,
        sessionDate: todayStr,
        startedAt: now.subtract(const Duration(minutes: 40)),
        completedAt: now.subtract(const Duration(minutes: 15)),
        isCompleted: true,
      ),
    );
  });

  tearDownAll(() async {
    await FocusAlarmService().dismissAlarm();
    FocusSessionController().abandonSession();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<List<String>> pumpAndCollectErrors(
    WidgetTester tester, {
    required Size size,
    required int index,
    required String route,
    required Widget screen,
  }) async {
    final errors = <String>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final summary = details.toString().split('\n').where((l) =>
        l.contains('overflowed') ||
        l.contains('relevant error-causing widget') ||
        l.contains('file:///') ||
        l.contains('package:orbito') ||
        l.contains('RenderFlex')
      ).take(8).join('\n  ');
      errors.add(summary.isNotEmpty ? summary : details.exceptionAsString());
    };

    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;

    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
          home: ResponsiveScaffold(
            currentIndex: index,
            currentLocation: route,
            child: screen,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // Also scroll down to catch off-screen list items below the fold
      final listFinder = find.byType(Scrollable);
      if (listFinder.evaluate().isNotEmpty) {
        await tester.drag(listFinder.first, const Offset(0, -600));
        await tester.pump();
        await tester.drag(listFinder.first, const Offset(0, -600));
        await tester.pump();
      }
    } finally {
      FlutterError.onError = prevOnError;
    }
    return errors;
  }

  testWidgets('Audit all screens for RenderFlex pixel overflows at 320px, 360px & 1150px', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final viewports = <({String name, Size size})>[
      (name: '320x640', size: const Size(320, 640)),
      (name: '360x740', size: const Size(360, 740)),
      (name: '1150x780', size: const Size(1150, 780)),
    ];

    final screens = <({String label, int index, String route, Widget Function() build})>[
      (label: 'Dashboard', index: 0, route: '/', build: () => const DashboardScreen()),
      (label: 'PlannerDaily', index: 1, route: '/planner', build: () => const PlannerScreen()),
      (label: 'PlannerGoals', index: 1, route: '/planner', build: () => const PlannerScreen(initialTab: 'goals')),
      (label: 'PlannerCalendar', index: 1, route: '/planner', build: () => const PlannerScreen(initialTab: 'calendar')),
      (label: 'FocusIdle', index: 2, route: '/focus', build: () => const FocusCentreScreen()),
      (label: 'Habits', index: 3, route: '/habits', build: () => const HabitsScreen()),
      (label: 'Notes', index: 4, route: '/notes', build: () => const KnowledgeBaseScreen()),
      (label: 'Insights', index: 5, route: '/insights', build: () => const InsightsScreen()),
      (label: 'Settings', index: 6, route: '/settings', build: () => const SettingsScreen()),
    ];

    final allFailures = <String>[];

    for (final vp in viewports) {
      for (final s in screens) {
        final errs = await pumpAndCollectErrors(
          tester,
          size: vp.size,
          index: s.index,
          route: s.route,
          screen: s.build(),
        );
        for (final e in errs) {
          allFailures.add('[${vp.name} • ${s.label}] $e');
        }
      }
    }

    if (allFailures.isNotEmpty) {
      fail('Detected ${allFailures.length} layout/pixel error(s):\n${allFailures.join('\n---\n')}');
    }
  });

  testWidgets('Audit Planner views, Habits tabs, Insights tabs, Notes map & Settings deep scroll', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;

    final errors = <String>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final summary = details.toString().split('\n').where((l) =>
        l.contains('overflowed') ||
        l.contains('relevant error-causing widget') ||
        l.contains('file:///')
      ).take(6).join('\n  ');
      errors.add(summary.isNotEmpty ? summary : details.exceptionAsString());
    };

    try {
      // 1. Planner sub-modes
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
          home: const ResponsiveScaffold(
            currentIndex: 1,
            currentLocation: '/planner',
            child: PlannerScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      for (final modeText in ['Priority Stack', 'Day Board', 'Week Grid', 'Timeline', 'Someday']) {
        final f = find.text(modeText);
        if (f.evaluate().isNotEmpty) {
          await tester.ensureVisible(f.first);
          await tester.pump();
          await tester.tap(f.first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 150));
        }
      }

      // 2. Habits sub-tabs
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
          home: const ResponsiveScaffold(
            currentIndex: 3,
            currentLocation: '/habits',
            child: HabitsScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      for (final modeText in ['Day Board', 'Stack List']) {
        final f = find.text(modeText);
        if (f.evaluate().isNotEmpty) {
          await tester.ensureVisible(f.first);
          await tester.pump();
          await tester.tap(f.first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 150));
        }
      }
      for (final tabText in ['Week & Month', 'Calendar Heatmap']) {
        final f = find.text(tabText);
        if (f.evaluate().isNotEmpty) {
          await tester.tap(f.first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 150));
        }
      }

      // 3. Insights Metrics tab
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
          home: const ResponsiveScaffold(
            currentIndex: 5,
            currentLocation: '/insights',
            child: InsightsScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final metricsTab = find.text('Verified Metrics');
      if (metricsTab.evaluate().isNotEmpty) {
        await tester.tap(metricsTab.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }

      // 4. Notes Constellation map
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
          home: const ResponsiveScaffold(
            currentIndex: 4,
            currentLocation: '/notes',
            child: KnowledgeBaseScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final mapBtn = find.text('Constellation Map');
      if (mapBtn.evaluate().isNotEmpty) {
        await tester.tap(mapBtn.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }

      // 5. Deep scroll Settings cards (Visual Theme Picker, Focus Studio, Widgets)
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
          home: const ResponsiveScaffold(
            currentIndex: 6,
            currentLocation: '/settings',
            child: SettingsScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final scroll = find.byType(Scrollable).first;
      for (var i = 0; i < 6; i++) {
        await tester.drag(scroll, const Offset(0, -500));
        await tester.pump();
      }
    } finally {
      FlutterError.onError = prevOnError;
    }

    if (errors.isNotEmpty) {
      fail('Detected ${errors.length} sub-tab/scroll overflow(s):\n${errors.join('\n---\n')}');
    }
  });
}
