import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/network/supabase_service.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/home_widget_service.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/core/theme/calm_theme.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/habits/data/repositories/habit_repository.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/habits/presentation/cubit/habits_cubit.dart';
import 'package:orbito/features/habits/presentation/cubit/habits_state.dart';
import 'package:orbito/features/habits/presentation/widgets/habits_day_board_view.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/planner/presentation/cubit/planner_cubit.dart';
import 'package:orbito/features/planner/presentation/cubit/planner_state.dart';
import 'package:orbito/features/planner/presentation/widgets/planner_jira_and_timeline_views.dart';
import 'package:orbito/features/planner/presentation/widgets/evening_shutdown_dialog.dart';
import 'package:orbito/features/planner/presentation/widgets/task_edit_sheet.dart';
import 'package:orbito/features/goals/presentation/widgets/goal_form_dialog.dart';
import 'package:orbito/features/habits/presentation/widgets/habit_form_dialog.dart';
import 'package:orbito/features/assistant/presentation/widgets/voice_capture_sheet.dart';
import 'package:orbito/features/assistant/presentation/widgets/smart_capture_bar.dart';
import 'package:orbito/features/assistant/presentation/widgets/weekly_focus_contract_dialog.dart';
import 'package:orbito/features/assistant/domain/models/weekly_focus_contract.dart';
import 'package:orbito/features/vault/data/repositories/vault_repository.dart';
import 'package:orbito/features/vault/presentation/widgets/vault_documents_view.dart';
import 'package:orbito/shared/models/common_enums.dart';
import 'package:orbito/shared/widgets/quick_capture_dialog.dart';
import 'package:orbito/shared/widgets/ticket_keyboard_navigator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late LocalStorageService storage;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tempDir = Directory.systemTemp.createTempSync('orbito_vault_drag_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tempDir.path,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('home_widget'), (_) async => null);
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

    if (sl.isRegistered<VaultRepository>()) {
      await sl.unregister<VaultRepository>();
    }
    sl.registerLazySingleton<VaultRepository>(
      () => VaultRepository(sl<LocalStorageService>(), sl<SupabaseService>()),
    );
  });

  tearDownAll(() async {
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('Document Vault, Cloud Prefs Parity & Jira Drag-and-Drop', () {
    test('VaultRepository saves, retrieves, updates, isolates & deletes PDF resume cleanly', () async {
      final repo = sl<VaultRepository>();
      final samplePdf = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34]); // %PDF-1.4

      final saved = await repo.saveNewDocument(
        title: 'My Resume 2026',
        fileName: 'saumya_resume.pdf',
        mimeType: 'application/pdf',
        bytes: samplePdf,
        category: 'Resume / CV',
        isPinned: true,
        notes: 'Updated engineering resume',
      );

      expect(saved.doc.title, 'My Resume 2026');
      expect(saved.doc.extensionLabel, 'PDF');
      expect(repo.getDocuments().length, 1);

      final loadedBytes = await repo.fetchDocumentBytes(saved.doc);
      expect(loadedBytes, samplePdf);
      expect(
        storage.getSyncQueueEntries().keys.any((k) => k == 'vault_${saved.doc.id}'),
        isTrue,
      );

      // Update metadata
      await repo.updateDocument(saved.doc.copyWith(isPinned: false));
      expect(repo.getDocuments().first.isPinned, isFalse);

      // Delete cleanly
      await repo.deleteDocument(saved.doc);
      expect(repo.getDocuments(), isEmpty);
    });

    test('AppPreferencesController round-trips capacity, theme & sync conflict fields', () async {
      final prefs = AppPreferencesController();
      await prefs.applyRemotePreferences({
        'theme_mode': 'light',
        'visual_theme': 'obsidian',
        'daily_focus_quota_mins': 90,
        'weekly_focus_quota_mins': 500,
        'weekday_capacity_hours': 6.5,
        'weekend_capacity_hours': 3.0,
        'weekend_recharge_mode': false,
        'sync_conflict_strategy': 'keep_local',
      });

      final exported = prefs.toRemoteUserPreferencesMap('user_abc');
      expect(exported['visual_theme'], 'obsidian');
      expect(exported['daily_focus_quota_mins'], 90);
      expect(exported['weekly_focus_quota_mins'], 500);
      expect(exported['weekday_capacity_hours'], 6.5);
      expect(exported['weekend_capacity_hours'], 3.0);
      expect(exported['weekend_recharge_mode'], isFalse);
      expect(exported['sync_conflict_strategy'], 'keep_local');

      await prefs.resetProfileForSignOut();
    });

    testWidgets(
      'VaultDocumentsView renders cleanly at 320px width with saved PDF resume',
      (tester) async {
        final errors = <String>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d.toString().split('\n').take(12).join('\n'));
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;

        final repo = sl<VaultRepository>();
        final res = await tester.runAsync(
          () => repo.saveNewDocument(
            title: 'Portfolio & Resume',
            fileName: 'resume_v3.pdf',
            mimeType: 'application/pdf',
            bytes: Uint8List.fromList([1, 2, 3, 4]),
            category: 'Resume / CV',
            isPinned: true,
          ),
        );
        expect(res, isNotNull);

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
              home: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(14),
                  child: VaultDocumentsView(),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('Portfolio & Resume'), findsOneWidget);
          expect(find.text('Open / View'), findsOneWidget);
        } finally {
          FlutterError.onError = prev;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          await tester.runAsync(() => repo.deleteDocument(res!.doc));
        }

        expect(errors, isEmpty);
      },
    );

    testWidgets(
      'Jira PlannerDayBoardView allows dragging a task ticket from Anytime to Evening',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        TaskItem? movedTask;
        DayPart? targetPart;

        final tasks = [
          TaskItem(
            id: 'drag_task_1',
            title: 'Send Portfolio PDF',
            plannedDate: '2026-12-16',
            dueTime: null, // Anytime
            createdAt: DateTime(2026, 12, 16, 8),
          ),
          TaskItem(
            id: 'morning_task_2',
            title: 'Morning Standup',
            plannedDate: '2026-12-16',
            dueTime: 'morning',
            createdAt: DateTime(2026, 12, 16, 9),
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: PlannerDayBoardView(
                  tasks: tasks,
                  onMoveTaskToDayPart: (t, p) {
                    movedTask = t;
                    targetPart = p;
                  },
                  onToggleTask: (_) {},
                  onFocusTask: (_) {},
                  onAddTaskInDayPart: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Both Anytime and Evening columns & tickets appear side-by-side on desktop
        expect(find.text('Anytime'), findsAtLeastNWidgets(1));
        expect(find.text('Evening'), findsAtLeastNWidgets(1));
        expect(find.text('Send Portfolio PDF'), findsOneWidget);

        // Drag grip handle from Anytime (last lane) onto Evening column drop target
        final grip = find.byIcon(Icons.drag_indicator_rounded).last;
        final eveningTarget = find.text('Evening').last;
        final start = tester.getCenter(grip);
        final end = tester.getCenter(eveningTarget);

        final gesture = await tester.startGesture(start);
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.moveTo(end);
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(movedTask?.id, 'drag_task_1');
        expect(targetPart, DayPart.evening);
      },
    );

    testWidgets(
      'Jira HabitsDayBoardView allows dragging a habit ticket from Anytime to Evening and tapping swap menu to Morning',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        HabitWithStats? movedHabit;
        DayPart? targetPart;

        final habits = [
          HabitWithStats(
            habit: Habit(
              id: 'drag_habit_1',
              title: 'Read 15 Pages',
              iconName: DayPart.anytime.habitIconKey,
              priority: Priority.high,
              startDate: DateTime(2026, 12, 16),
              createdAt: DateTime(2026, 12, 16, 8),
            ),
            isCompletedToday: false,
            currentStreak: 4,
            longestStreak: 9,
            completionRate: 80,
            completions: const [],
          ),
          HabitWithStats(
            habit: Habit(
              id: 'evening_habit_2',
              title: 'Journal Reflection',
              iconName: DayPart.evening.habitIconKey,
              startDate: DateTime(2026, 12, 16),
              createdAt: DateTime(2026, 12, 16, 20),
            ),
            isCompletedToday: false,
            currentStreak: 2,
            longestStreak: 5,
            completionRate: 60,
            completions: const [],
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: HabitsDayBoardView(
                  habits: habits,
                  onMoveHabitToDayPart: (item, part) {
                    movedHabit = item;
                    targetPart = part;
                  },
                  onToggleHabit: (_) {},
                  onFocusHabit: (_) {},
                  onAddHabitInDayPart: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Read 15 Pages'), findsOneWidget);
        expect(find.text('Journal Reflection'), findsOneWidget);

        // Drag grip handle on Anytime ticket ('Read 15 Pages') onto Evening lane
        final grip = find.byIcon(Icons.drag_indicator_rounded).last;
        final eveningTarget = find.text('Evening').last;
        final gesture = await tester.startGesture(tester.getCenter(grip));
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.moveTo(tester.getCenter(eveningTarget));
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(movedHabit?.habit.id, 'drag_habit_1');
        expect(targetPart, DayPart.evening);

        // Also test 1-tap swap menu moves ticket into Night
        final swapBtn = find.byIcon(Icons.swap_horiz_rounded).last;
        await tester.tap(swapBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Night').last);
        await tester.pumpAndSettle();

        expect(movedHabit?.habit.id, 'drag_habit_1');
        expect(targetPart, DayPart.night);
      },
    );

    test('HabitsCubit.moveHabitToDayPart updates habit DayPart and syncs storage cleanly', () async {
      final repo = HabitRepository(
        storage: storage,
        supabase: sl<SupabaseService>(),
      );
      final cubit = HabitsCubit(repo);
      final habit = Habit(
        id: 'cubit_daypart_1',
        title: 'Evening Walk',
        iconName: DayPart.anytime.habitIconKey,
        startDate: DateTime(2026, 12, 16),
        createdAt: DateTime(2026, 12, 16, 10),
      );

      await cubit.saveHabit(habit);
      expect(repo.getHabits().singleWhere((h) => h.id == habit.id).dayPart, DayPart.anytime);

      await cubit.moveHabitToDayPart(habit, DayPart.evening);
      final updated = repo.getHabits().singleWhere((h) => h.id == habit.id);
      expect(updated.dayPart, DayPart.evening);
      expect(updated.iconName, DayPart.evening.habitIconKey);

      await cubit.moveHabitToDayPart(updated, DayPart.morning);
      final morning = repo.getHabits().singleWhere((h) => h.id == habit.id);
      expect(morning.dayPart, DayPart.morning);

      await cubit.deleteHabit(habit.id);
      await cubit.close();
    });

    testWidgets(
      'QuickCaptureDialog defaults to initialDate (Tomorrow) and renders cleanly at 320px',
      (tester) async {
        final errors = <String>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d.toString().split('\n').take(12).join('\n'));
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;

        if (!sl.isRegistered<PlannerRepository>()) {
          sl.registerLazySingleton<PlannerRepository>(
            () => PlannerRepository(storage: storage, supabase: sl<SupabaseService>()),
          );
        }

        final now = DateTime.now();
        final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
        final tomorrowStr = DateFormat('yyyy-MM-dd').format(tomorrow);

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showModalBottomSheet(
                          context: ctx,
                          isScrollControlled: true,
                          builder: (_) => QuickCaptureDialog(
                            initialDate: tomorrow,
                            initialDayPart: DayPart.morning,
                          ),
                        );
                      },
                      child: const Text('Open Capture'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open Capture'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          // Verify Tomorrow chip is pre-selected without manual date picking
          final tomorrowChip = tester.widget<ChoiceChip>(
            find.widgetWithText(ChoiceChip, 'Tomorrow'),
          );
          expect(tomorrowChip.selected, isTrue);

          await tester.enterText(
            find.byType(TextField).first,
            'Tomorrow Sprint Check',
          );
          await tester.pump();
          final saveBtn = find.widgetWithText(ElevatedButton, 'Save Task');
          expect(tester.getRect(saveBtn).bottom, lessThanOrEqualTo(740));
          await tester.runAsync(() async {
            tester.widget<ElevatedButton>(saveBtn).onPressed!.call();
            await Future<void>.delayed(const Duration(milliseconds: 120));
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          final saved = sl<PlannerRepository>().getTasksForDate(tomorrowStr);
          expect(saved.any((t) => t.title == 'Tomorrow Sprint Check'), isTrue);
          await tester.runAsync(() async {
            for (final t in saved.where((t) => t.title == 'Tomorrow Sprint Check').toList()) {
              await sl<PlannerRepository>().deleteTask(t.id);
            }
          });
        } finally {
          FlutterError.onError = prev;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
        expect(errors, isEmpty);
      },
    );

    test('HomeWidgetService normalizes OS/Web share payloads and resolves vault & share routes', () {
      final fromWhatsapp = HomeWidgetService.normalizeSharedCaptureParams(
        text: 'Read this spec https://orbito.app/docs/v2), tomorrow',
      );
      expect(fromWhatsapp.url, 'https://orbito.app/docs/v2');
      expect(fromWhatsapp.title, 'Read this spec tomorrow');

      final textOnly = HomeWidgetService.normalizeSharedCaptureParams(
        text: 'Draft weekly roadmap memo',
      );
      expect(textOnly.url, isNull);
      expect(textOnly.title, 'Draft weekly roadmap memo');

      final vaultRoute = HomeWidgetService.resolveWidgetRoute(
        Uri.parse('orbito://vault?sharedPath=%2Ftmp%2Fcv.pdf&sharedName=cv.pdf&sharedMime=application%2Fpdf'),
      );
      final parsedVault = Uri.parse(vaultRoute);
      expect(parsedVault.path, '/notes');
      expect(parsedVault.queryParameters['tab'], 'vault');
      expect(parsedVault.queryParameters['sharedName'], 'cv.pdf');

      final shareRoute = HomeWidgetService.resolveWidgetRoute(
        Uri.parse('orbito://share?url=https%3A%2F%2Forbito.app&title=Orbito'),
      );
      final parsedShare = Uri.parse(shareRoute);
      expect(parsedShare.path, '/share');
      expect(parsedShare.queryParameters['url'], 'https://orbito.app');
      expect(parsedShare.queryParameters['title'], 'Orbito');
    });

    test('PlannerCubit & HabitsCubit persist 1-2-3 stackOrder across within-lane reordering', () async {
      final plannerRepo = PlannerRepository(storage: storage, supabase: sl<SupabaseService>());
      final date = DateTime(2026, 12, 18);
      final dateStr = DateFormat('yyyy-MM-dd').format(date);

      final tHigh = TaskItem(
        id: 't_reorder_high',
        title: 'High Morning',
        category: 'Deep Work',
        plannedDate: dateStr,
        dueTime: 'morning',
        priority: Priority.high,
        createdAt: DateTime(2026, 12, 18, 8),
      );
      final tMed = TaskItem(
        id: 't_reorder_med',
        title: 'Med Morning',
        category: 'Deep Work',
        plannedDate: dateStr,
        dueTime: 'morning',
        priority: Priority.medium,
        createdAt: DateTime(2026, 12, 18, 9),
      );
      final tLow = TaskItem(
        id: 't_reorder_low',
        title: 'Low Morning',
        category: 'Deep Work',
        plannedDate: dateStr,
        dueTime: 'morning',
        priority: Priority.low,
        createdAt: DateTime(2026, 12, 18, 10),
      );

      for (final t in [tHigh, tMed, tLow]) {
        await plannerRepo.saveTask(t);
      }

      final plannerCubit = PlannerCubit(plannerRepo);
      plannerCubit.loadDate(date);
      await plannerCubit.reorderTaskInLane(tLow, tHigh);
      var loaded = plannerCubit.state as PlannerLoaded;
      var morningIds = loaded.orderedTasks
          .where((t) => t.dayPart == DayPart.morning)
          .map((t) => t.id)
          .toList();
      expect(morningIds, ['t_reorder_low', 't_reorder_high', 't_reorder_med']);

      // Reorder top item to bottom via insertAfter: true
      final currentLow = loaded.orderedTasks.firstWhere((t) => t.id == 't_reorder_low');
      final currentMed = loaded.orderedTasks.firstWhere((t) => t.id == 't_reorder_med');
      await plannerCubit.reorderTaskInLane(currentLow, currentMed, insertAfter: true);
      loaded = plannerCubit.state as PlannerLoaded;
      morningIds = loaded.orderedTasks
          .where((t) => t.dayPart == DayPart.morning)
          .map((t) => t.id)
          .toList();
      expect(morningIds, ['t_reorder_high', 't_reorder_med', 't_reorder_low']);
      for (final t in [tHigh, tMed, tLow]) {
        await plannerRepo.deleteTask(t.id);
      }
      await plannerCubit.close();

      final habitRepo = HabitRepository(storage: storage, supabase: sl<SupabaseService>());
      final hHigh = Habit(
        id: 'h_reorder_high',
        title: 'High Evening',
        category: 'Health',
        iconName: DayPart.evening.habitIconKey,
        priority: Priority.high,
        startDate: DateTime(2026, 12, 18),
        createdAt: DateTime(2026, 12, 18, 18),
      );
      final hLow = Habit(
        id: 'h_reorder_low',
        title: 'Low Evening',
        category: 'Health',
        iconName: DayPart.evening.habitIconKey,
        priority: Priority.low,
        startDate: DateTime(2026, 12, 18),
        createdAt: DateTime(2026, 12, 18, 19),
      );
      await habitRepo.saveHabit(hHigh);
      await habitRepo.saveHabit(hLow);

      final habitsCubit = HabitsCubit(habitRepo)..loadHabits();
      await habitsCubit.reorderHabitInLane(hLow, hHigh);
      final hState = habitsCubit.state as HabitsLoaded;
      final eveningIds = hState.filteredHabits
          .where((h) => h.habit.dayPart == DayPart.evening)
          .map((h) => h.habit.id)
          .toList();
      expect(eveningIds, ['h_reorder_low', 'h_reorder_high']);
      await habitsCubit.deleteHabit(hHigh.id);
      await habitsCubit.deleteHabit(hLow.id);
      await habitsCubit.close();
    });

    testWidgets(
      'PlannerDayBoardView supports vertical within-lane drag reorder & TicketKeyboardShortcutsScope guards inputs/modals',
      (tester) async {
        tester.view.physicalSize = const Size(1150, 760);
        tester.view.devicePixelRatio = 1.0;

        String? reorderedDraggedId;
        String? reorderedTargetId;
        bool? reorderedAfter;
        String? selectedId;
        int toggleCalls = 0;
        int focusCalls = 0;
        DayPart? quickMovedTo;

        final t1 = TaskItem(
          id: 'board_t1',
          title: 'First Morning Ticket',
          category: 'Deep Work',
          plannedDate: '2026-12-18',
          dueTime: 'morning',
          stackOrder: 1,
          createdAt: DateTime(2026, 12, 18, 8),
        );
        final t2 = TaskItem(
          id: 'board_t2',
          title: 'Second Morning Ticket',
          category: 'Deep Work',
          plannedDate: '2026-12-18',
          dueTime: 'morning',
          stackOrder: 2,
          createdAt: DateTime(2026, 12, 18, 9),
        );

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
              home: StatefulBuilder(
                builder: (ctx, setLocal) {
                  return TicketKeyboardShortcutsScope(
                    onStepSelection: (delta) {
                      setLocal(() {
                        selectedId = TicketKeyboardShortcutsScope.stepSelectionId<TaskItem>(
                          items: [t1, t2],
                          idOf: (t) => t.id,
                          currentId: selectedId,
                          delta: delta,
                        );
                      });
                    },
                    onToggleSelected: () => setLocal(() => toggleCalls++),
                    onMoveSelected: () async {
                      final picked = await showDayPartQuickMoveDialog(
                        ctx,
                        itemTitle: t1.title,
                        currentPart: t1.dayPart,
                      );
                      if (picked != null) {
                        setLocal(() => quickMovedTo = picked);
                      }
                    },
                    onFocusSelected: () => setLocal(() => focusCalls++),
                    child: Scaffold(
                      body: SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            const SizedBox(
                              height: 44,
                              child: TextField(
                                key: Key('hotkey_guard_input'),
                                decoration: InputDecoration(hintText: 'Search'),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TicketKeyboardHintBar(
                              selectedTitle: selectedId == t1.id
                                  ? t1.title
                                  : (selectedId == t2.id ? t2.title : null),
                              primaryColor: CalmColors.darkPrimary,
                            ),
                            const SizedBox(height: 8),
                            PlannerDayBoardView(
                              tasks: [t1, t2],
                              selectedTaskId: selectedId,
                              onSelectTask: (t) => setLocal(() => selectedId = t.id),
                              onMoveTaskToDayPart: (_, _) {},
                              onReorderTaskInLane: (dragged, target, {bool insertAfter = false}) {
                                reorderedDraggedId = dragged.id;
                                reorderedTargetId = target.id;
                                reorderedAfter = insertAfter;
                              },
                              onToggleTask: (_) {},
                              onFocusTask: (_) {},
                              onAddTaskInDayPart: (_) {},
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          // 1) Drag Second Morning Ticket vertically onto First Morning Ticket's reorder slot.
          final dragStart = tester.getCenter(find.text('Second Morning Ticket'));
          final dragEnd = tester.getCenter(find.text('First Morning Ticket'));
          final gesture = await tester.startGesture(dragStart);
          await tester.pump(const Duration(milliseconds: 600));
          await gesture.moveTo(dragEnd);
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();

          expect(reorderedDraggedId, 'board_t2');
          expect(reorderedTargetId, 'board_t1');
          expect(reorderedAfter, isFalse);

          // 2) Single-key J/K/Space/F works cleanly outside TextField.
          await tester.sendKeyDownEvent(LogicalKeyboardKey.keyJ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.keyJ);
          await tester.pump();
          expect(selectedId, 'board_t1');
          expect(find.text('Active: First Morning Ticket'), findsOneWidget);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.keyJ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.keyJ);
          await tester.pump();
          expect(selectedId, 'board_t2');

          await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
          await tester.pump();
          expect(selectedId, 'board_t1');

          await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.keyF);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.keyF);
          await tester.pump();
          expect(toggleCalls, 1);
          expect(focusCalls, 1);

          // 3) Ctrl+J modifier guard & EditableText focus guard do not steal hotkeys.
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.keyJ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.keyJ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();
          expect(selectedId, 'board_t1');

          await tester.tap(find.byKey(const Key('hotkey_guard_input')));
          await tester.pump();
          await tester.sendKeyDownEvent(LogicalKeyboardKey.keyJ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.keyJ);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(selectedId, 'board_t1');
          expect(toggleCalls, 1);

          // Unfocus TextField so M quick-move dialog opens and accepts digit 2 -> Afternoon.
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pump();
          await tester.sendKeyDownEvent(LogicalKeyboardKey.keyM);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.keyM);
          await tester.pumpAndSettle();
          expect(find.textContaining('Move "First Morning Ticket"'), findsOneWidget);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.digit2);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.digit2);
          await tester.pumpAndSettle();
          expect(quickMovedTo, DayPart.afternoon);
        } finally {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );

    test('HomeWidgetService.parseSharedVaultUri handles batch JSON, single path, skippedTooLarge & completion status', () {
      final batchPayload = jsonEncode([
        {'path': '/cache/shared_inbox/a.pdf', 'name': 'Resume.pdf', 'mime': 'application/pdf'},
        {'path': '/cache/shared_inbox/b.png', 'name': 'Offer.png', 'mime': 'image/png'},
      ]);
      final batchUri = Uri(
        path: '/notes',
        queryParameters: {
          'tab': 'vault',
          'sharedBatch': batchPayload,
          'skippedTooLarge': '2',
          'title': 'Application Docs',
        },
      );
      final parsedBatch = HomeWidgetService.parseSharedVaultUri(batchUri);
      expect(parsedBatch.files.length, 2);
      expect(parsedBatch.files[0].fileName, 'Resume.pdf');
      expect(parsedBatch.files[1].mimeType, 'image/png');
      expect(parsedBatch.skippedTooLarge, 2);
      expect(parsedBatch.title, 'Application Docs');

      final singleLargeUri = Uri.parse(
        'orbito://vault?sharedPath=%2Ftmp%2Fx.pdf&sharedName=x.pdf&sharedMime=application%2Fpdf',
      );
      final parsedSingle = HomeWidgetService.parseSharedVaultUri(singleLargeUri);
      expect(parsedSingle.files.length, 1);
      expect(parsedSingle.files.single.path, '/tmp/x.pdf');
      expect(parsedSingle.skippedTooLarge, 0);

      // Freeze shields must not count as completed days on the Consistency widget
      expect(
        HabitCompletion.fromMap({
          'habit_id': 'h1',
          'completion_date': '2026-12-18',
          'status': 'frozen',
        }).isCompleted,
        isFalse,
      );
      expect(
        HabitCompletion.fromMap({
          'habit_id': 'h1',
          'completion_date': '2026-12-18',
          'status': 'completed',
        }).isCompleted,
        isTrue,
      );
    });

    test('PlannerCubit.stepTaskOrderInLane & HabitsCubit.stepHabitOrderInLane shift 1-2-3 lane sequence', () async {
      final plannerRepo = PlannerRepository(storage: storage, supabase: sl<SupabaseService>());
      final date = DateTime(2026, 12, 19);
      final dateStr = DateFormat('yyyy-MM-dd').format(date);
      final t1 = TaskItem(
        id: 'step_t1',
        title: 'Task 1',
        plannedDate: dateStr,
        dueTime: 'morning',
        createdAt: DateTime(2026, 12, 19, 8),
      );
      final t2 = TaskItem(
        id: 'step_t2',
        title: 'Task 2',
        plannedDate: dateStr,
        dueTime: 'morning',
        createdAt: DateTime(2026, 12, 19, 9),
      );
      final t3 = TaskItem(
        id: 'step_t3',
        title: 'Task 3',
        plannedDate: dateStr,
        dueTime: 'morning',
        createdAt: DateTime(2026, 12, 19, 10),
      );
      for (final t in [t1, t2, t3]) {
        await plannerRepo.saveTask(t);
      }

      final pCubit = PlannerCubit(plannerRepo)..loadDate(date);
      await pCubit.stepTaskOrderInLane(t1, 1);
      var pLoaded = pCubit.state as PlannerLoaded;
      expect(
        pLoaded.orderedTasks.where((t) => t.dayPart == DayPart.morning).map((t) => t.id).toList(),
        ['step_t2', 'step_t1', 'step_t3'],
      );
      final movedT3 = pLoaded.orderedTasks.firstWhere((t) => t.id == 'step_t3');
      await pCubit.stepTaskOrderInLane(movedT3, -1);
      pLoaded = pCubit.state as PlannerLoaded;
      expect(
        pLoaded.orderedTasks.where((t) => t.dayPart == DayPart.morning).map((t) => t.id).toList(),
        ['step_t2', 'step_t3', 'step_t1'],
      );
      for (final t in [t1, t2, t3]) {
        await plannerRepo.deleteTask(t.id);
      }
      await pCubit.close();

      final habitRepo = HabitRepository(storage: storage, supabase: sl<SupabaseService>());
      final h1 = Habit(
        id: 'step_h1',
        title: 'Habit 1',
        iconName: DayPart.night.habitIconKey,
        startDate: DateTime(2026, 12, 19),
        createdAt: DateTime(2026, 12, 19, 21),
      );
      final h2 = Habit(
        id: 'step_h2',
        title: 'Habit 2',
        iconName: DayPart.night.habitIconKey,
        startDate: DateTime(2026, 12, 19),
        createdAt: DateTime(2026, 12, 19, 22),
      );
      await habitRepo.saveHabit(h1);
      await habitRepo.saveHabit(h2);

      final hCubit = HabitsCubit(habitRepo)..loadHabits();
      await hCubit.stepHabitOrderInLane(h1, 1);
      final hLoaded = hCubit.state as HabitsLoaded;
      expect(
        hLoaded.filteredHabits.where((h) => h.habit.dayPart == DayPart.night).map((h) => h.habit.id).toList(),
        ['step_h2', 'step_h1'],
      );
      await hCubit.deleteHabit(h1.id);
      await hCubit.deleteHabit(h2.id);
      await hCubit.close();
    });

    testWidgets(
      'TicketKeyboardShortcutsScope supports Shift+J/K reorder & SelectableTicketScrollAnchor reveals offscreen items',
      (tester) async {
        final scrollCtrl = ScrollController();
        int? selectedIdx;
        final reorderDeltas = <int>[];

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (ctx, setLocal) {
                return TicketKeyboardShortcutsScope(
                  onStepSelection: (delta) {
                    setLocal(() {
                      final curr = selectedIdx;
                      if (curr == null) {
                        selectedIdx = delta >= 0 ? 0 : 9;
                      } else {
                        selectedIdx = (curr + delta).clamp(0, 9);
                      }
                    });
                  },
                  onReorderSelected: (delta) => reorderDeltas.add(delta),
                  onToggleSelected: () {},
                  onMoveSelected: () {},
                  onFocusSelected: () {},
                  child: Scaffold(
                    body: SizedBox(
                      height: 180,
                      child: SingleChildScrollView(
                        controller: scrollCtrl,
                        child: Column(
                          children: [
                            for (int i = 0; i < 10; i++)
                              SelectableTicketScrollAnchor(
                                isSelected: selectedIdx == i,
                                child: SizedBox(
                                  height: 56,
                                  child: Text('Item $i'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(scrollCtrl.offset, 0);
        // Step down via J until an off-screen item near bottom is selected
        for (int i = 0; i < 8; i++) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.keyJ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.keyJ);
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(selectedIdx, 7);
        expect(scrollCtrl.offset, greaterThan(0));

        // Shift+J and Shift+K emit reorder deltas without stepping selection
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyJ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyJ);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();

        expect(reorderDeltas, [1, -1]);
        expect(selectedIdx, 7);

        scrollCtrl.dispose();
      },
    );

    testWidgets(
      'Mobile task/habit/goal entry dialogs render with ZERO pixel overflows at 320x640 with soft keyboard open',
      (tester) async {
        final errors = <String>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d.toString().split('\n').take(12).join('\n'));
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;

        try {
          Future<void> pumpModalWithKeyboard(Widget modalBody) async {
            await tester.pumpWidget(
              MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 640),
                  viewInsets: EdgeInsets.only(bottom: 290),
                ),
                child: MaterialApp(
                  theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
                  home: Scaffold(body: Center(child: modalBody)),
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 180));
          }

          // 1) QuickCaptureDialog (Task, Reminder, Note tabs) under 290px mobile keyboard
          await pumpModalWithKeyboard(const QuickCaptureDialog());
          await tester.tap(find.text('Reminder'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Note'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Task'));
          await tester.pumpAndSettle();

          // 2) SmartCaptureBar at 320px
          await pumpModalWithKeyboard(SmartCaptureBar(onSubmit: (_) {}));

          // 3) TaskEditSheet under 290px mobile keyboard
          await pumpModalWithKeyboard(
            TaskEditSheet(
              task: TaskItem(
                id: 'mob_edit_1',
                title: 'Long mobile task title for 320px keyboard layout verification',
                plannedDate: '2026-12-18',
                createdAt: DateTime(2026, 12, 18),
              ),
              onSave: (_) async {},
              onLaunchPomodoro: () {},
            ),
          );

          // 4) VoiceCaptureSheet under 290px mobile keyboard
          await pumpModalWithKeyboard(
            VoiceCaptureSheet(onItemsCommitted: () {}),
          );

          // 5) HabitFormDialog, GoalFormDialog, EveningShutdownDialog, WeeklyFocusContractDialog at 320px
          await pumpModalWithKeyboard(const HabitFormDialog());
          await pumpModalWithKeyboard(const GoalFormDialog());
          await pumpModalWithKeyboard(
            EveningShutdownDialog(
              completedToday: const [],
              incompleteToday: const [],
              onComplete: (_) {},
            ),
          );
          await pumpModalWithKeyboard(
            WeeklyFocusContractDialog(
              contract: WeeklyFocusContract(
                id: 'wfc_mob_1',
                weekStartDate: '2026-12-14',
                weekEndDate: '2026-12-20',
                strategicOutcomes: const [
                  'Ship zero-overflow mobile UI',
                  'Polish smooth Kanban drag & drop',
                  'Complete week review',
                ],
                strategicRationale: 'Focus on crisp mobile experience and latency.',
                createdAt: DateTime(2026, 12, 14),
              ),
              onApprove: () {},
            ),
          );
        } finally {
          FlutterError.onError = prev;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }

        if (errors.isNotEmpty) {
          fail('Mobile task entry pixel overflow(s):\n${errors.join('\n---\n')}');
        }
      },
    );

    test(
      'PlannerCubit & HabitsCubit reorder without emitting Loading flash and batch-persist locally first',
      () async {
        final plannerRepo = PlannerRepository(storage: storage, supabase: sl<SupabaseService>());
        final date = DateTime(2026, 12, 20);
        final dateStr = DateFormat('yyyy-MM-dd').format(date);
        final a = TaskItem(
          id: 'fast_a',
          title: 'Alpha Card',
          plannedDate: dateStr,
          dueTime: 'morning',
          createdAt: DateTime(2026, 12, 20, 8),
        );
        final b = TaskItem(
          id: 'fast_b',
          title: 'Beta Card',
          plannedDate: dateStr,
          dueTime: 'morning',
          createdAt: DateTime(2026, 12, 20, 9),
        );
        await plannerRepo.saveTask(a);
        await plannerRepo.saveTask(b);

        final cubit = PlannerCubit(plannerRepo)..loadDate(date);
        final emitted = <PlannerState>[];
        final sub = cubit.stream.listen(emitted.add);
        await cubit.reorderTaskInLane(b, a);
        await Future<void>.delayed(Duration.zero);
        expect(emitted.any((s) => s is PlannerLoading), isFalse);
        final latest = cubit.state as PlannerLoaded;
        expect(
          latest.orderedTasks.where((t) => t.dayPart == DayPart.morning).map((t) => t.id).toList(),
          ['fast_b', 'fast_a'],
        );
        await sub.cancel();
        await plannerRepo.deleteTask('fast_a');
        await plannerRepo.deleteTask('fast_b');
        await cubit.close();
      },
    );

    testWidgets(
      'Kanban board drag starts quickly (180ms hold) with zero-shift insertion slot',
      (tester) async {
        final a = TaskItem(
          id: 'fast_a',
          title: 'Alpha Card',
          plannedDate: '2026-12-20',
          dueTime: 'morning',
          createdAt: DateTime(2026, 12, 20, 8),
        );
        final b = TaskItem(
          id: 'fast_b',
          title: 'Beta Card',
          plannedDate: '2026-12-20',
          dueTime: 'morning',
          createdAt: DateTime(2026, 12, 20, 9),
        );

        tester.view.physicalSize = const Size(1150, 760);
        tester.view.devicePixelRatio = 1.0;
        String? droppedOn;
        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: PlannerDayBoardView(
                    tasks: [a, b],
                    onMoveTaskToDayPart: (_, _) {},
                    onReorderTaskInLane: (dragged, target, {bool insertAfter = false}) {
                      droppedOn = '${dragged.id}->${target.id}';
                    },
                    onToggleTask: (_) {},
                    onFocusTask: (_) {},
                    onAddTaskInDayPart: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final g = await tester.startGesture(tester.getCenter(find.text('Beta Card')));
          await tester.pump(const Duration(milliseconds: 185));
          await g.moveTo(tester.getCenter(find.text('Alpha Card')));
          await tester.pump();
          await g.up();
          await tester.pumpAndSettle();

          expect(droppedOn, 'fast_b->fast_a');
        } finally {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );
  });
}
