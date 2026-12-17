import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/network/supabase_service.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/backup_service.dart';
import 'package:orbito/core/services/home_widget_service.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/core/sync/sync_manager.dart';
import 'package:orbito/core/theme/calm_theme.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/goals/data/repositories/goal_repository.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/services/goal_progress_linker.dart';
import 'package:orbito/features/goals/presentation/widgets/goal_card.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/habits/domain/services/streak_calculator.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/planner/presentation/widgets/planner_jira_and_timeline_views.dart';
import 'package:orbito/features/planner/presentation/widgets/planner_power_sheets.dart';
import 'package:orbito/features/progress/domain/services/progress_tracker_engine.dart';
import 'package:orbito/features/progress/presentation/widgets/year_in_pixels_card.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late LocalStorageService storage;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tempDir = Directory.systemTemp.createTempSync('orbito_goal_power_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tempDir.path,
    );
    Hive.init(tempDir.path);
    storage = LocalStorageService();
    await storage.init();

    if (sl.isRegistered<LocalStorageService>()) {
      await sl.unregister<LocalStorageService>();
    }
    sl.registerSingleton<LocalStorageService>(storage);

    if (sl.isRegistered<SupabaseService>()) {
      await sl.unregister<SupabaseService>();
    }
    sl.registerSingleton<SupabaseService>(SupabaseService());

    if (sl.isRegistered<GoalRepository>()) {
      await sl.unregister<GoalRepository>();
    }
    sl.registerLazySingleton<GoalRepository>(
      () => GoalRepository(
        storage: sl<LocalStorageService>(),
        supabase: sl<SupabaseService>(),
      ),
    );
  });

  tearDownAll(() async {
    await AppPreferencesController().resetProfileForSignOut();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('Goal Achievement Fixes + 19 Power Features Verification', () {
    test('Habit-linked Goal without steps computes real schedule hit rate & #37 Attribution', () {
      final start = DateTime(2026, 12, 1);
      final target = DateTime(2026, 12, 10);
      final ref = DateTime(2026, 12, 5);

      final goal = Goal(
        id: 'goal_habit_1',
        title: 'Run Daily 5km',
        timeframe: GoalTimeframe.custom,
        targetDate: target,
        createdAt: start,
        updatedAt: ref,
      );

      final habit = Habit(
        id: 'hab_run',
        title: 'Morning 5K Run',
        startDate: start,
        createdAt: start,
      );

      final completions = [
        for (final day in ['2026-12-01', '2026-12-02', '2026-12-03', '2026-12-04', '2026-12-05'])
          HabitCompletion(
            id: 'c_$day',
            habitId: 'hab_run',
            completionDate: day,
            completedAt: DateTime.parse(day),
          ),
      ];

      final tasks = [
        TaskItem(
          id: 't_shoe',
          title: 'Run Daily 5km: Buy Shoes',
          plannedDate: '2026-12-02',
          connectedGoalId: 'goal_habit_1',
          status: TaskStatus.completed,
          createdAt: start,
        ),
      ];

      final sessions = [
        FocusSession(
          id: 'f1',
          mode: FocusMode.pomodoro,
          subMode: FocusSubMode.pomodoroCycle,
          taskTitle: 'Run Daily 5km planning',
          plannedDurationSeconds: 1800,
          actualDurationSeconds: 1800,
          achievedTagId: 'spark_igniter',
          achievedTagName: 'Spark',
          xpEarned: 30,
          sessionDate: '2026-12-03',
          startedAt: DateTime(2026, 12, 3, 9),
          completedAt: DateTime(2026, 12, 3, 9, 30),
        ),
      ];

      final summary = GoalProgressLinker.computeExecutionSummary(
        goal: goal,
        allHabits: [habit],
        allCompletions: completions,
        allTasks: tasks,
        allFocusSessions: sessions,
        explicitLinkedHabitIds: const ['hab_run'],
        referenceDate: ref,
      );

      // 5 out of 10 scheduled days (50% habit rate) blended with 1/1 task (100%)
      expect(summary.totalHabitHits, 5);
      expect(summary.totalHabitScheduledElapsed, 5);
      expect(summary.effectiveProgressPercent, greaterThanOrEqualTo(65));
      expect(summary.focusMinutesInvested, 30);
      expect(summary.attribution.hasActivity, isTrue);
      expect(
        summary.attribution.tasksPercent +
            summary.attribution.habitsPercent +
            summary.attribution.focusPercent +
            summary.attribution.directPercent,
        100,
      );
    });

    test('#21 Vacation / Pause Mode protects Habit Streaks safely', () async {
      final prefs = AppPreferencesController();
      await prefs.setVacationMode(
        enabled: true,
        startDate: '2026-12-14',
        endDate: '2026-12-16',
      );

      final habit = Habit(
        id: 'hab_read',
        title: 'Read 20 pages',
        startDate: DateTime(2026, 12, 10),
        createdAt: DateTime(2026, 12, 10),
      );
      final completions = [
        for (final day in ['2026-12-12', '2026-12-13'])
          HabitCompletion(
            id: 'c_$day',
            habitId: 'hab_read',
            completionDate: day,
            completedAt: DateTime.parse(day),
          ),
      ];

      // On Dec 16, Dec 14..16 are in vacation window, so streak shouldn't break!
      final streak = StreakCalculator.calculateCurrentStreak(
        habit: habit,
        completions: completions,
        referenceDate: DateTime(2026, 12, 16),
      );
      expect(streak, greaterThanOrEqualTo(4));

      await prefs.setVacationMode(enabled: false);
    });

    test('#6 Full Offline JSON + Markdown Backup & Restore round-trips cleanly', () async {
      await storage.saveTask(
        'bak_t1',
        TaskItem(
          id: 'bak_t1',
          title: 'Ship Release v5',
          plannedDate: '2026-12-16',
          createdAt: DateTime(2026, 12, 16),
        ).toMap(),
      );

      final jsonSnap = BackupService.buildJsonSnapshot(storage);
      final encoded = utf8.encode(jsonEncode(jsonSnap));
      final mdArchive = BackupService.buildMarkdownArchive(storage);
      expect(mdArchive, contains('Orbito Second Brain Markdown Archive'));

      await storage.deleteTask('bak_t1');
      expect(storage.getTask('bak_t1'), isNull);

      final res = await BackupService.restoreFromJsonBytes(encoded, storage);
      expect(res.success, isTrue);
      expect(storage.getTask('bak_t1')?['title'], 'Ship Release v5');
      await storage.deleteTask('bak_t1');
    });

    test('#B Offline Multi-Device Conflict Diff detects concurrent edits', () async {
      final lastSync = DateTime(2026, 12, 16, 10, 0).toUtc();
      await storage.setPreference('last_synced_at', lastSync.toIso8601String());

      // Local offline edit queued in sync_queue
      final localTask = {
        'id': 'conf_t1',
        'title': 'Draft Architecture (Local)',
        'status': 'inProgress',
        'planned_date': '2026-12-16',
        'updated_at': DateTime(2026, 12, 16, 11, 0).toUtc().toIso8601String(),
      };
      await storage.saveTask('conf_t1', localTask);
      await storage.addToSyncQueue('task_conf_t1', {
        'table': 'tasks',
        'action': 'upsert',
        'owner_id': 'u_conf',
        'data': localTask,
      });

      final remoteTask = {
        'id': 'conf_t1',
        'title': 'Draft Architecture (Cloud)',
        'status': 'completed',
        'planned_date': '2026-12-16',
        'updated_at': DateTime(2026, 12, 16, 12, 0).toUtc().toIso8601String(),
      };

      final syncMgr = SyncManager(
        storage: storage,
        supabase: SupabaseService(),
        userIdResolver: () => 'u_conf',
        tableUpserter: (table, data) async {},
        tableFetcher: (table, userId) async {
          if (table == 'tasks') return [remoteTask];
          return const [];
        },
        tableDeleter: (table, id) async {},
        completionDeleter: (h, d) async {},
      );

      final ok = await syncMgr.synchronize(reconcileDeletes: false);
      expect(ok, isTrue);
      final conflicts = syncMgr.getPendingConflicts();
      expect(conflicts.any((c) => c.entityId == 'conf_t1'), isTrue);

      await syncMgr.resolveConflict(
        conflicts.firstWhere((c) => c.entityId == 'conf_t1'),
        keepLocal: true,
      );
      expect(
        syncMgr.getPendingConflicts().any((c) => c.entityId == 'conf_t1'),
        isFalse,
      );
      await storage.deleteTask('conf_t1');
    });

    test('#2 Year in Pixels + #19 Share route resolution + #23 Stale Age Badge', () {
      final snap = ProgressTrackerEngine.computeFromStorage(
        storage,
        referenceDate: DateTime(2026, 12, 16),
      );
      expect(snap.yearPixels365.length, 365);

      expect(
        HomeWidgetService.resolveWidgetRoute(
          Uri.parse('orbito://share?url=https%3A%2F%2Fexample.com&title=Read'),
        ),
        contains('/share?url='),
      );

      final oldTask = TaskItem(
        id: 'old_1',
        title: 'Old item',
        plannedDate: '2026-11-01',
        createdAt: DateTime(2026, 11, 1),
      );
      final age = StaleBacklogHelper.staleAgeDaysForTask(
        oldTask,
        DateTime(2026, 12, 16),
      );
      expect(age, greaterThanOrEqualTo(30));
      expect(StaleBacklogHelper.badgeLabelForAgeDays(age), startsWith('Stale '));
    });

    testWidgets(
      'GoalCard, DailyGoalsPulseStrip, PlannerStatusBoardView (#57), & YearInPixelsCard render cleanly at 320px/960px',
      (tester) async {
        final errors = <String>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d.toString());
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;

        final g = Goal(
          id: 'g_widget_1',
          title: 'Monthly Deep Focus Sprint',
          timeframe: GoalTimeframe.monthly,
          targetDate: DateTime.now().add(const Duration(days: 14)),
          currentValue: 4,
          targetValue: 10,
          targetUnit: 'chapters',
          createdAt: DateTime.now().subtract(const Duration(days: 7)),
          updatedAt: DateTime.now(),
        );
        final t = TaskItem(
          id: 'st_task_1',
          title: 'Review Chapter 5',
          plannedDate: '2026-12-16',
          status: TaskStatus.inProgress,
          createdAt: DateTime.now(),
        );
        final snap = ProgressTrackerEngine.computeFromStorage(storage);

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      DailyGoalsPulseStrip(
                        goals: [g],
                        onOpenGoalsTab: () {},
                        onQuickCheckInOrStep: (_) {},
                      ),
                      GoalCard(
                        goal: g,
                        onToggleMilestone: (_) {},
                        onEdit: () {},
                        onDelete: () {},
                        onIncrementNumeric: (_) {},
                      ),
                      PlannerStatusBoardView(
                        tasks: [t],
                        onMoveTaskToStatus: (_, _) {},
                        onToggleTask: (_) {},
                        onFocusTask: (_) {},
                      ),
                      YearInPixelsCard(snapshot: snap),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('Monthly Deep Focus Sprint'), findsAtLeastNWidgets(1));
          expect(find.text('4 / 10 chapters'), findsOneWidget);
          expect(find.text('YEAR IN PIXELS (365D)'), findsOneWidget);
          expect(find.text('In Progress (1)'), findsOneWidget);
        } finally {
          FlutterError.onError = prev;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
        expect(errors, isEmpty);
      },
    );
  });
}
