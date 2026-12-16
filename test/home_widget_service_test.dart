import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:orbito/core/services/home_widget_service.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/models/goal_milestone.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeWidgetService Tests', () {
    test('updateHabitsWidget runs cleanly without throwing', () async {
      final habits = [
        Habit(
          id: 'h1',
          title: 'Daily Meditation',
          startDate: DateTime.now(),
          createdAt: DateTime.now(),
        ),
        Habit(
          id: 'h2',
          title: 'Read 20 pages',
          startDate: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      ];

      final completions = [
        HabitCompletion(
          id: 'c1',
          habitId: 'h1',
          completionDate: '2026-11-29',
          completedAt: DateTime.now(),
        ),
      ];

      await expectLater(
        HomeWidgetService.updateHabitsWidget(
          habits: habits,
          completions: completions,
        ),
        completes,
      );
    });

    test('updateTasksWidget runs cleanly with top priorities', () async {
      final tasks = [
        TaskItem(
          id: 't1',
          title: 'Finish API Gateway',
          plannedDate: '2026-11-29',
          isTopPriority: true,
          status: TaskStatus.completed,
          createdAt: DateTime.now(),
        ),
        TaskItem(
          id: 't2',
          title: 'Review PR #88',
          plannedDate: '2026-11-29',
          isTopPriority: true,
          status: TaskStatus.notStarted,
          createdAt: DateTime.now(),
        ),
      ];

      await expectLater(
        HomeWidgetService.updateTasksWidget(tasks: tasks),
        completes,
      );
    });

    test('updateGoalsWidget handles weekly and monthly goals cleanly', () async {
      final goals = [
        Goal(
          id: 'g1',
          title: 'Ship Beta',
          timeframe: GoalTimeframe.weekly,
          targetDate: DateTime(2026, 12, 1),
          progressPercentage: 70,
          milestones: [
            GoalMilestone(id: 'm1', goalId: 'g1', title: 'Publish test build', isCompleted: false),
          ],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        Goal(
          id: 'g2',
          title: 'Reach 1,000 Users',
          timeframe: GoalTimeframe.monthly,
          targetDate: DateTime(2026, 12, 31),
          progressPercentage: 45,
          milestones: [
            GoalMilestone(id: 'm2', goalId: 'g2', title: 'Launch campaign', isCompleted: false),
          ],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      await expectLater(
        HomeWidgetService.updateGoalsWidget(goals: goals),
        completes,
      );
    });

    test('pinNoteToWidget pins note and formats excerpt cleanly', () async {
      final note = Note(
        id: 'n1',
        title: 'Microservices Ingress Guide',
        content: '# Overview\nIngress-NGINX routes traffic to pods with Cert-Manager TLS.',
        tags: ['devops', 'k8s'],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await expectLater(
        HomeWidgetService.pinNoteToWidget(note),
        completes,
      );
    });

    test('updateConsistencyWidget calculates and saves 7-day indicators', () async {
      await expectLater(
        HomeWidgetService.updateConsistencyWidget(
          unbrokenStreakDays: 14,
          last7DaysCompleted: [true, true, true, true, true, true, false],
        ),
        completes,
      );
    });

    test('updateReadLaterWidget formats link excerpt and estimated reading time', () async {
      final readLaterNote = Note(
        id: 'rn1',
        title: 'Kubernetes Ingress Architectures',
        content: 'Comprehensive deep dive: https://kubernetes.io/docs/concepts/services-networking/ingress/',
        tags: ['devops', 'k8s'],
        createdAt: DateTime.now().subtract(const Duration(days: 8)),
        updatedAt: DateTime.now().subtract(const Duration(days: 8)),
      );

      await expectLater(
        HomeWidgetService.updateReadLaterWidget(
          readLaterNotes: [readLaterNote],
        ),
        completes,
      );
    });

    test('syncAllWidgets executes safely without throwing', () async {
      await expectLater(
        HomeWidgetService.syncAllWidgets(),
        completes,
      );
    });

    test('resolveWidgetRoute maps all Android widget deep links accurately', () {
      expect(HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://capture')), '/?action=capture');
      expect(HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://capture?mic=true')), '/?action=voice_capture');
      expect(HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://action/voice')), '/');
      expect(HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://goals')), '/planner?tab=goals');
      expect(HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://action/read_later')), '/notes');
      expect(HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://planner?routine=morning')), '/planner?routine=morning');
      expect(HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://planner?routine=evening')), '/planner?routine=evening');
      expect(HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://focus?mode=customOwn')), '/focus?mode=customOwn');
      expect(HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://habits')), '/habits');
    });

    test('handleBackgroundAction toggles habit & task completions in Hive and queues sync', () async {
      final tempDir = Directory.systemTemp.createTempSync('orbito_bg_widget_');
      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('home_widget'), (_) async => null);

      try {
        final storage = LocalStorageService();
        await storage.init();
        await storage.clearAllUserData();

        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        await storage.saveHabit('h_bg_1', {
          'id': 'h_bg_1',
          'title': 'Hydrate',
          'is_active': true,
          'start_date': today,
          'created_at': DateTime.now().toIso8601String(),
        });
        await storage.saveTask('t_bg_1', {
          'id': 't_bg_1',
          'title': 'Ship Widgets',
          'status': 'notStarted',
          'is_top_priority': true,
          'planned_date': today,
          'created_at': DateTime.now().toIso8601String(),
        });

        await HomeWidgetService.handleBackgroundAction(
          Uri.parse('orbito://bg/toggle_habit?index=0'),
          storageOverride: storage,
        );
        expect(storage.getCompletion('h_bg_1', today), isNotNull);

        await HomeWidgetService.handleBackgroundAction(
          Uri.parse('orbito://bg/toggle_task?index=0'),
          storageOverride: storage,
        );
        final updatedTask = storage.getTasksForDate(today).first;
        expect(updatedTask['status'], 'completed');
        expect(storage.getSyncQueue().length, 2);
      } finally {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });

    test('widgets prioritize active DayPart window and surface custom N-day goals', () async {
      final savedData = <String, dynamic>{};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('home_widget'), (call) async {
        if (call.method == 'saveWidgetData' && call.arguments is Map) {
          final args = call.arguments as Map;
          savedData[args['id'].toString()] = args['data'];
        }
        return true;
      });

      final afternoonRef = DateTime(2026, 12, 4, 14, 30); // Afternoon window
      await HomeWidgetService.updateHabitsWidget(
        habits: [
          Habit(
            id: 'h_night',
            title: 'Journal',
            iconName: DayPart.night.habitIconKey,
            startDate: afternoonRef,
            createdAt: afternoonRef,
          ),
          Habit(
            id: 'h_afternoon',
            title: 'Walk Outside',
            iconName: DayPart.afternoon.habitIconKey,
            startDate: afternoonRef,
            createdAt: afternoonRef,
          ),
        ],
        completions: const [],
        referenceTime: afternoonRef,
      );

      expect(savedData['habit_item_1'], contains('Walk Outside [Afternoon]'));
      expect(savedData['habit_progress_text'], contains('Afternoon'));

      await HomeWidgetService.updateTasksWidget(
        tasks: [
          TaskItem(
            id: 't_morning',
            title: 'Morning Emails',
            plannedDate: '2026-12-04',
            dueTime: 'morning',
            createdAt: afternoonRef,
          ),
          TaskItem(
            id: 't_afternoon',
            title: 'Design Review',
            plannedDate: '2026-12-04',
            dueTime: 'afternoon',
            createdAt: afternoonRef,
          ),
        ],
        referenceTime: afternoonRef,
      );

      expect(savedData['task_item_1'], contains('Design Review [Afternoon]'));
      expect(savedData['tasks_count_text'], contains('Afternoon'));

      await HomeWidgetService.updateGoalsWidget(
        goals: [
          Goal(
            id: 'g_c10',
            title: 'Ship Landing Page',
            timeframe: GoalTimeframe.custom,
            targetDate: afternoonRef.add(const Duration(days: 10)),
            createdAt: afternoonRef,
            updatedAt: afternoonRef,
          ),
        ],
      );
      expect(savedData['goal_1_title'], 'Ship Landing Page (10d)');
    });

    test('processes quick capture queue, direct-ID toggles, and live focus Chronometer state', () async {
      final tempDir = Directory.systemTemp.createTempSync('orbito_hw_v2_');
      final savedData = <String, dynamic>{};

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async {
        return tempDir.path;
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('home_widget'), (call) async {
        if (call.method == 'saveWidgetData' && call.arguments is Map) {
          final args = call.arguments as Map;
          savedData[args['id'].toString()] = args['data'];
        } else if (call.method == 'getWidgetData' && call.arguments is Map) {
          final id = (call.arguments as Map)['id'].toString();
          return savedData[id] ?? (call.arguments as Map)['defaultValue'];
        }
        return true;
      });

      final storage = LocalStorageService();
      await storage.init();

      try {
        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        await storage.saveHabit(
          'h_scroll_4',
          Habit(
            id: 'h_scroll_4',
            title: 'Evening Stretching',
            iconName: DayPart.evening.habitIconKey,
            startDate: DateTime.now(),
            createdAt: DateTime.now(),
          ).toMap(),
        );

        await HomeWidgetService.syncAllWidgets(storageOverride: storage);
        final habitJson = jsonDecode(savedData['habit_items_json'] as String) as List;
        expect(habitJson.any((e) => e['id'] == 'h_scroll_4' && e['dayPart'] == 'evening'), isTrue);

        // Background capture queued from translucent popup
        savedData['pending_quick_captures'] = jsonEncode([
          {
            'text': 'Deploy production release at 5pm',
            'dayPart': 'evening',
            'urgent': true,
          },
        ]);

        await HomeWidgetService.handleBackgroundAction(
          Uri.parse('orbito://bg/process_captures'),
          storageOverride: storage,
        );
        expect(savedData['pending_quick_captures'], '[]');
        final tasks = storage.getTasksForDate(today);
        final createdTask = tasks.firstWhere(
          (t) => t['title'] == 'Deploy production release',
        );
        expect(createdTask['priority'], 'urgent');
        expect(createdTask['due_time'], 'evening');
        final createdId = createdTask['id'] as String;

        // Direct ID toggles work on scrolled/filtered rows
        await HomeWidgetService.handleBackgroundAction(
          Uri.parse('orbito://bg/toggle_habit?id=h_scroll_4'),
          storageOverride: storage,
        );
        expect(storage.getCompletion('h_scroll_4', today), isNotNull);

        await HomeWidgetService.handleBackgroundAction(
          Uri.parse('orbito://bg/toggle_task?id=$createdId'),
          storageOverride: storage,
        );
        final toggled = storage.getTasksForDate(today).firstWhere((t) => t['id'] == createdId);
        expect(toggled['status'], 'completed');

        // Live Focus Chronometer state persistence
        await HomeWidgetService.updateFocusTimerState(
          hasActiveSession: true,
          isRunning: true,
          isCountdown: true,
          remainingSeconds: 1500,
          phaseTargetEpochMs: DateTime.now().add(const Duration(minutes: 25)).millisecondsSinceEpoch,
          taskTitle: 'Deep Architecture',
        );
        expect(savedData['focus_timer_active'], isTrue);
        expect(savedData['focus_timer_title'], 'Deep Architecture');

        // Background widget controls (Pause, Resume, +5m)
        final targetMs = DateTime.now().add(const Duration(minutes: 25)).millisecondsSinceEpoch;
        await storage.setPreference('focus_active_timer', {
          'hasActiveSession': true,
          'isRunning': true,
          'isBreakPhase': false,
          'mode': 'pomodoro',
          'subMode': 'pomodoroCycle',
          'taskTitle': 'Widget Flow Test',
          'displaySeconds': 1500,
          'totalPlannedSeconds': 1500,
          'phaseStartedAtMs': DateTime.now().millisecondsSinceEpoch,
          'phaseTargetEndAtMs': targetMs,
        });

        await HomeWidgetService.handleBackgroundAction(
          Uri.parse('orbito://bg/focus_pause'),
          storageOverride: storage,
        );
        expect(savedData['focus_timer_running'], isFalse);

        await HomeWidgetService.handleBackgroundAction(
          Uri.parse('orbito://bg/focus_add5'),
          storageOverride: storage,
        );
        expect((savedData['focus_timer_remaining_secs'] as int) >= 1790, isTrue);

        await HomeWidgetService.handleBackgroundAction(
          Uri.parse('orbito://bg/focus_resume'),
          storageOverride: storage,
        );
        expect(savedData['focus_timer_running'], isTrue);
      } finally {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });

    test('requestPinAndroidWidget uses safe native channel and handles failures', () async {
      const linksChannel = MethodChannel('com.example.orbito/widget_links');
      String? invokedProvider;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(linksChannel, (call) async {
        if (call.method == 'requestPinWidgetSafe') {
          invokedProvider = (call.arguments as Map)['providerName']?.toString();
          return invokedProvider == HomeWidgetService.focusWidgetProvider;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(linksChannel, null);
      });

      final pinned = await HomeWidgetService.requestPinAndroidWidget(
        HomeWidgetService.focusWidgetProvider,
      );
      expect(pinned, isTrue);
      expect(invokedProvider, HomeWidgetService.focusWidgetProvider);

      final rejected = await HomeWidgetService.requestPinAndroidWidget(
        HomeWidgetService.habitWidgetProvider,
      );
      expect(rejected, isFalse);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(linksChannel, (call) async {
        throw PlatformException(code: 'PIN_ERROR', message: 'MIUI denied');
      });
      final crashedSafe = await HomeWidgetService.requestPinAndroidWidget(
        HomeWidgetService.tasksWidgetProvider,
      );
      expect(crashedSafe, isFalse);
    });
  });
}
