import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/network/supabase_service.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/core/theme/calm_theme.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/planner/presentation/widgets/planner_jira_and_timeline_views.dart';
import 'package:orbito/features/vault/data/repositories/vault_repository.dart';
import 'package:orbito/features/vault/presentation/widgets/vault_documents_view.dart';
import 'package:orbito/shared/models/common_enums.dart';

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
        FlutterError.onError = (d) => errors.add(d.exceptionAsString());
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
  });
}
