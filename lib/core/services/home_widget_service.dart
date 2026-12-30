import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/os_reminder_service.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/features/assistant/domain/services/assistant_intelligence_engine.dart';
import 'package:orbito/features/assistant/domain/services/natural_language_parser.dart';
import 'package:orbito/features/assistant/domain/services/next_best_action_engine.dart';
import 'package:orbito/features/assistant/domain/services/smart_url_metadata_service.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/domain/services/focus_gamification_engine.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/habits/domain/services/streak_calculator.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/progress/domain/services/progress_tracker_engine.dart';
import 'package:orbito/shared/models/common_enums.dart';
import 'package:uuid/uuid.dart';

/// Top-level background entrypoint for Android home-screen widget interactions.
@pragma('vm:entry-point')
Future<void> orbitoHomeWidgetBackgroundCallback(Uri? uri) async {
  await HomeWidgetService.handleBackgroundAction(uri);
}

class AndroidWidgetCatalogItem {
  final String providerName;
  final String title;
  final String subtitle;
  final String cellSizeLabel;
  final bool isInteractiveBackground;

  const AndroidWidgetCatalogItem({
    required this.providerName,
    required this.title,
    required this.subtitle,
    this.cellSizeLabel = '4×2',
    this.isInteractiveBackground = false,
  });
}

typedef SharedVaultFileRef = ({String path, String fileName, String mimeType});

class HomeWidgetService {
  static const String habitWidgetProvider = 'OrbitoHabitWidgetProvider';
  static const String tasksWidgetProvider = 'OrbitoTasksWidgetProvider';
  static const String goalsWidgetProvider = 'OrbitoGoalsWidgetProvider';
  static const String noteWidgetProvider = 'OrbitoNoteWidgetProvider';
  static const String consistencyWidgetProvider =
      'OrbitoConsistencyWidgetProvider';
  static const String readLaterWidgetProvider = 'OrbitoReadLaterWidgetProvider';
  static const String focusWidgetProvider = 'OrbitoFocusWidgetProvider';
  static const String quickCaptureWidgetProvider =
      'OrbitoQuickCaptureWidgetProvider';
  static const String readinessWidgetProvider = 'OrbitoReadinessWidgetProvider';
  static const String momentumWidgetProvider = 'OrbitoMomentumWidgetProvider';
  static const String radarWidgetProvider = 'OrbitoRadarWidgetProvider';
  static const String goalBurnupWidgetProvider =
      'OrbitoGoalBurnupWidgetProvider';
  static const String workloadWidgetProvider = 'OrbitoWorkloadWidgetProvider';
  static const String dayFlowWidgetProvider = 'OrbitoDayFlowWidgetProvider';
  static const String orbitRingsWidgetProvider =
      'OrbitoOrbitRingsWidgetProvider';
  static const String progressHubWidgetProvider =
      'OrbitoProgressHubWidgetProvider';

  /// Emits repeated in-app launch actions (`capture`, `voice_capture`).
  static final ValueNotifier<({String action, int seq})?>
  pendingWidgetActionNotifier = ValueNotifier<({String action, int seq})?>(
    null,
  );
  static int _widgetActionSeq = 0;

  static void triggerLaunchAction(String action) {
    pendingWidgetActionNotifier.value = (
      action: action,
      seq: ++_widgetActionSeq,
    );
  }

  static final ValueNotifier<
      ({
        List<SharedVaultFileRef> files,
        String? title,
        int skippedTooLarge,
        int seq,
      })?> pendingSharedVaultBatchNotifier = ValueNotifier(null);
  static int _sharedVaultSeq = 0;

  static void triggerSharedVaultFile({
    required String path,
    required String fileName,
    required String mimeType,
    String? title,
    bool tooLarge = false,
  }) {
    triggerSharedVaultBatch(
      files: path.isEmpty
          ? const []
          : [(path: path, fileName: fileName, mimeType: mimeType)],
      title: title,
      skippedTooLarge: tooLarge ? 1 : 0,
    );
  }

  static void triggerSharedVaultBatch({
    required List<SharedVaultFileRef> files,
    String? title,
    int skippedTooLarge = 0,
  }) {
    if (files.isEmpty && skippedTooLarge <= 0) return;
    pendingSharedVaultBatchNotifier.value = (
      files: files,
      title: title,
      skippedTooLarge: skippedTooLarge,
      seq: ++_sharedVaultSeq,
    );
  }

  /// Parses `orbito://vault` or `/notes?tab=vault&...` URIs for single or batch OS shares.
  static ({List<SharedVaultFileRef> files, String? title, int skippedTooLarge})
  parseSharedVaultUri(Uri uri) {
    final qp = uri.queryParameters;
    final files = <SharedVaultFileRef>[];

    final rawBatch = qp['sharedBatch'];
    if (rawBatch != null && rawBatch.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawBatch);
        if (decoded is List) {
          for (final entry in decoded) {
            if (entry is Map) {
              final path = entry['path']?.toString() ?? '';
              if (path.isNotEmpty) {
                files.add((
                  path: path,
                  fileName: entry['name']?.toString() ?? 'shared_document',
                  mimeType:
                      entry['mime']?.toString() ?? 'application/octet-stream',
                ));
              }
            }
          }
        }
      } catch (_) {}
    }

    if (files.isEmpty) {
      final singlePath = qp['sharedPath'] ?? '';
      if (singlePath.isNotEmpty) {
        files.add((
          path: singlePath,
          fileName: qp['sharedName'] ?? 'shared_document',
          mimeType: qp['sharedMime'] ?? 'application/octet-stream',
        ));
      }
    }

    final parsedSkipped = int.tryParse(qp['skippedTooLarge'] ?? '') ?? 0;
    final tooLargeFlag = qp['tooLarge'] == 'true';
    final skippedTooLarge = parsedSkipped > 0
        ? parsedSkipped
        : (tooLargeFlag ? 1 : 0);
    final rawTitle = qp['title']?.trim();
    return (
      files: files,
      title: (rawTitle == null || rawTitle.isEmpty) ? null : rawTitle,
      skippedTooLarge: skippedTooLarge,
    );
  }

  /// Normalizes incoming OS Share (`ACTION_SEND` / Web PWA `share_target`) params into
  /// clean `url` and `title` strings, extracting URLs embedded inside shared `text`.
  static ({String? url, String? title}) normalizeSharedCaptureParams({
    String? url,
    String? text,
    String? title,
  }) {
    var cleanUrl = url?.trim();
    var cleanTitle = title?.trim();
    final rawText = text?.trim() ?? '';

    if ((cleanUrl == null || cleanUrl.isEmpty) && rawText.isNotEmpty) {
      final match = RegExp(r'https?://[^\s]+').firstMatch(rawText);
      if (match != null) {
        cleanUrl = match.group(0)!.replaceAll(RegExp(r'[,.;)]+$'), '');
        if (cleanTitle == null || cleanTitle.isEmpty) {
          final rem = rawText
              .replaceFirst(match.group(0)!, '')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          if (rem.isNotEmpty) cleanTitle = rem;
        }
      } else if (cleanTitle == null || cleanTitle.isEmpty) {
        cleanTitle = rawText;
      }
    }

    if (cleanUrl != null && cleanUrl.isEmpty) cleanUrl = null;
    if (cleanTitle != null && cleanTitle.isEmpty) cleanTitle = null;
    return (url: cleanUrl, title: cleanTitle);
  }

  static const List<AndroidWidgetCatalogItem> androidWidgetCatalog = [
    AndroidWidgetCatalogItem(
      providerName: quickCaptureWidgetProvider,
      title: 'Quick Capture & Daily Rituals',
      subtitle:
          '1-tap + Capture, Voice Mic & Morning / Evening ritual shortcuts',
      cellSizeLabel: '4×2',
    ),
    AndroidWidgetCatalogItem(
      providerName: habitWidgetProvider,
      title: "Today's Habits",
      subtitle: 'Check off habits & refresh directly in the background',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
    AndroidWidgetCatalogItem(
      providerName: tasksWidgetProvider,
      title: "Today's Priorities",
      subtitle: 'Toggle top tasks done & sync progress from home screen',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
    AndroidWidgetCatalogItem(
      providerName: focusWidgetProvider,
      title: 'Focus Centre & Timers',
      subtitle: 'Daily quota, rank & 1-tap Pomodoro / Solo Focus launch',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
    AndroidWidgetCatalogItem(
      providerName: readinessWidgetProvider,
      title: 'Live Readiness Telemetry',
      subtitle: 'Readiness %, Next Best Action, breakdown & 1-tap Focus launch',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
    AndroidWidgetCatalogItem(
      providerName: goalsWidgetProvider,
      title: 'Strategic Goals',
      subtitle: 'Weekly, sprint & monthly goal trajectory with next milestone',
      cellSizeLabel: '4×2',
    ),
    AndroidWidgetCatalogItem(
      providerName: consistencyWidgetProvider,
      title: '7-Day Consistency Streak',
      subtitle: 'Active habit streak counter & 7-day completion dots',
      cellSizeLabel: '4×2',
    ),
    AndroidWidgetCatalogItem(
      providerName: noteWidgetProvider,
      title: 'Second Brain Note',
      subtitle: 'Latest pinned Knowledge Base note excerpt & tags',
      cellSizeLabel: '4×2',
    ),
    AndroidWidgetCatalogItem(
      providerName: readLaterWidgetProvider,
      title: 'Read-Later Resurfacer',
      subtitle: 'Surfaces stale saved links with estimated reading time',
      cellSizeLabel: '4×2',
    ),
    AndroidWidgetCatalogItem(
      providerName: progressHubWidgetProvider,
      title: 'Progress #7: Orbital Progress Hub',
      subtitle: 'All-in-One Concentric Rings, 14D Momentum Curve & KPIs',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
    AndroidWidgetCatalogItem(
      providerName: orbitRingsWidgetProvider,
      title: 'Progress #6: Orbit Rings & 7D Streak',
      subtitle: 'Daily Focus, Habits & Priority rings + 7-day closure strip',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
    AndroidWidgetCatalogItem(
      providerName: momentumWidgetProvider,
      title: 'Progress #1: 30D Momentum Curve',
      subtitle: 'Smooth 30-day area trend line across Focus, Habits & Tasks',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
    AndroidWidgetCatalogItem(
      providerName: radarWidgetProvider,
      title: 'Progress #2: Life Balance Radar',
      subtitle: '6-axis spider chart comparing This Week vs. Last Week',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
    AndroidWidgetCatalogItem(
      providerName: goalBurnupWidgetProvider,
      title: 'Progress #3: Goal Pace Burnup',
      subtitle: 'Ideal diagonal vs. Actual goal milestones trajectory',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
    AndroidWidgetCatalogItem(
      providerName: workloadWidgetProvider,
      title: 'Progress #4: Planned vs. Done Bars',
      subtitle: 'Weekly planned estimate vs. completed minutes & overload',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
    AndroidWidgetCatalogItem(
      providerName: dayFlowWidgetProvider,
      title: 'Progress #5: Day-Flow Energy',
      subtitle: '14D stacked stream across Morning, Afternoon, Evening & Night',
      cellSizeLabel: '4×2',
      isInteractiveBackground: true,
    ),
  ];

  static const MethodChannel _widgetLinksChannel = MethodChannel(
    'com.example.orbito/widget_links',
  );
  static Future<void>? _syncInFlight;

  /// Requests the Android launcher to pin one of Orbito's 9 home-screen widgets
  /// through an exception-safe native channel (prevents MIUI/HyperOS JVM crashes).
  static Future<bool> requestPinAndroidWidget(String providerName) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      await syncAllWidgets();
      final ok = await _widgetLinksChannel.invokeMethod<bool>(
        'requestPinWidgetSafe',
        {'providerName': providerName},
      );
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  /// #25 Requests Android Launcher to pin an individual quick-action shortcut on the home screen.
  static Future<bool> requestPinLauncherShortcut({
    required String shortcutId,
    required String label,
    required String routeUri,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final ok = await _widgetLinksChannel.invokeMethod<bool>(
        'requestPinShortcutSafe',
        {
          'shortcutId': shortcutId,
          'label': label,
          'routeUri': routeUri,
        },
      );
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  /// Maps an incoming `orbito://` home-widget deep link into an in-app GoRouter route
  static String resolveWidgetRoute(Uri uri) {
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();

    if (host == 'action') {
      switch (path) {
        case '/focus':
          return '/focus?mode=pomodoro';
        case '/clear':
          return '/planner';
        case '/read_later':
          return '/notes';
        case '/capture':
          final mic = uri.queryParameters['mic'] == 'true';
          return mic ? '/?action=voice_capture' : '/?action=capture';
        case '/voice':
        case '/open':
        default:
          return '/';
      }
    }

    if (host == 'capture' || path == '/capture') {
      final mic = uri.queryParameters['mic'] == 'true';
      return mic ? '/?action=voice_capture' : '/?action=capture';
    }

    if (host == 'goals' || path == '/goals') {
      return '/planner?tab=goals';
    }

    if (host == 'focus' || path == '/focus') {
      final qp = Map<String, String>.from(uri.queryParameters);
      if (qp.isEmpty) return '/focus';
      return Uri(path: '/focus', queryParameters: qp).toString();
    }

    if (host == 'worklog' || path == '/worklog') {
      return '/insights?action=worklog';
    }

    if (host == 'share' || path == '/share') {
      final qp = Map<String, String>.from(uri.queryParameters);
      return Uri(path: '/share', queryParameters: qp).toString();
    }

    if (host == 'vault' || path == '/vault') {
      final qp = Map<String, String>.from(uri.queryParameters);
      qp['tab'] = 'vault';
      return Uri(path: '/notes', queryParameters: qp).toString();
    }

    if (host == 'insights' || path == '/insights') {
      final qp = Map<String, String>.from(uri.queryParameters);
      if (qp.isNotEmpty) {
        return Uri(path: '/insights', queryParameters: qp).toString();
      }
      return '/insights';
    }

    if (host == 'planner' || path == '/planner') {
      final routine = uri.queryParameters['routine'];
      final tab = uri.queryParameters['tab'];
      if (routine == 'morning' || routine == 'evening') {
        return '/planner?routine=$routine';
      }
      if (tab == 'goals' || tab == 'calendar') {
        return '/planner?tab=$tab';
      }
      return '/planner';
    }

    switch (path) {
      case '/habits':
      case '/notes':
      case '/settings':
        return path;
      default:
        if (host == 'habits' ||
            host == 'notes' ||
            host == 'settings') {
          return '/$host';
        }
        return '/';
    }
  }

  /// Handles interactive Android widget background broadcasts (`orbito://bg/...`)
  static Future<void> handleBackgroundAction(
    Uri? uri, {
    LocalStorageService? storageOverride,
  }) async {
    if (uri == null || kIsWeb) return;
    try {
      final storage = storageOverride ?? await _ensureStorageReady();
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final rawOwner = storage
          .getPreference('active_owner_id', defaultValue: 'local_guest')
          ?.toString();
      final ownerKey =
          (rawOwner == null || rawOwner == 'local_guest' || rawOwner.isEmpty)
          ? 'guest'
          : rawOwner;

      final host = uri.host.toLowerCase();
      final path = uri.path.toLowerCase();
      if (host != 'bg') return;

      if (path == '/toggle_habit') {
        final directId = uri.queryParameters['id'];
        final index = int.tryParse(uri.queryParameters['index'] ?? '');
        String? targetId = (directId != null && directId.isNotEmpty)
            ? directId
            : null;
        if (targetId == null && index != null && index >= 0) {
          final storedId = await HomeWidget.getWidgetData<String>(
            'habit_item_id_$index',
          );
          final activeHabits = storage
              .getAllHabits()
              .map((h) => Habit.fromMap(h))
              .where((h) => h.isActive)
              .toList();
          targetId = storedId;
          if ((targetId == null || targetId.isEmpty) &&
              index < activeHabits.length) {
            targetId = activeHabits[index].id;
          }
        }
        if (targetId != null && targetId.isNotEmpty) {
          final existing = storage.getCompletion(targetId, today);
          if (existing != null) {
            await storage.removeCompletion(targetId, today);
            await storage.addToSyncQueue('comp_del_${targetId}_$today', {
              'table': 'habit_completions',
              'action': 'delete_composite',
              'owner_id': ownerKey,
              'habit_id': targetId,
              'completion_date': today,
            });
          } else {
            final comp = HabitCompletion(
              id: const Uuid().v4(),
              habitId: targetId,
              completionDate: today,
              status: 'completed',
              completedAt: DateTime.now(),
            );
            final map = comp.toMap();
            await storage.saveCompletion(targetId, today, map);
            await storage.addToSyncQueue('comp_ups_${targetId}_$today', {
              'table': 'habit_completions',
              'action': 'upsert',
              'owner_id': ownerKey,
              'data': map,
            });
          }
        }
      } else if (path == '/toggle_task') {
        final directId = uri.queryParameters['id'];
        final index = int.tryParse(uri.queryParameters['index'] ?? '');
        final todayTasks = storage
            .getTasksForDate(today)
            .map((t) => TaskItem.fromMap(t))
            .toList();
        TaskItem? targetTask;
        if (directId != null && directId.isNotEmpty) {
          final matches = todayTasks.where((t) => t.id == directId).toList();
          if (matches.isNotEmpty) {
            targetTask = matches.first;
          } else {
            final directMap = storage.getTask(directId);
            if (directMap != null) {
              targetTask = TaskItem.fromMap(directMap);
            }
          }
        }
        if (targetTask == null && index != null && index >= 0) {
          final storedId = await HomeWidget.getWidgetData<String>(
            'task_item_id_$index',
          );
          if (storedId != null && storedId.isNotEmpty) {
            final matches = todayTasks.where((t) => t.id == storedId).toList();
            if (matches.isNotEmpty) targetTask = matches.first;
          }
          if (targetTask == null) {
            final priorities = todayTasks
                .where((t) => t.isTopPriority)
                .take(3)
                .toList();
            final list = priorities.isNotEmpty
                ? priorities
                : todayTasks.take(3).toList();
            if (index < list.length) targetTask = list[index];
          }
        }
        if (targetTask != null) {
          final now = DateTime.now();
          final togglingDone = !targetTask.isCompleted;
          final updated = targetTask.copyWith(
            status: togglingDone ? TaskStatus.completed : TaskStatus.notStarted,
            completedAt: togglingDone ? now : null,
            clearCompletedAt: !togglingDone,
          );
          final map = Map<String, dynamic>.from(updated.toMap());
          map['updated_at'] = now.toIso8601String();
          await storage.saveTask(updated.id, map);
          await storage.addToSyncQueue('task_${updated.id}', {
            'table': 'tasks',
            'action': 'upsert',
            'owner_id': ownerKey,
            'data': map,
          });
        }
      } else if (path == '/process_captures') {
        final rawQueue = await HomeWidget.getWidgetData<String>(
          'pending_quick_captures',
        );
        if (rawQueue != null && rawQueue.trim().isNotEmpty) {
          final decoded = jsonDecode(rawQueue);
          if (decoded is List) {
            for (final entry in decoded) {
              if (entry is! Map) continue;
              final rawText = entry['text']?.toString().trim() ?? '';
              if (rawText.isEmpty) continue;
              final parsed = NaturalLanguageParser.parse(rawText);
              final explicitDayPart = entry['dayPart']?.toString().trim();
              final resolvedDueTime =
                  (explicitDayPart != null && explicitDayPart.isNotEmpty)
                      ? explicitDayPart
                      : parsed.dueTime;
              final isUrgent = entry['urgent'] == true;
              final priority = isUrgent ? Priority.urgent : parsed.priority;
              final plannedDate = DateFormat('yyyy-MM-dd').format(parsed.plannedDate);
              final task = TaskItem(
                id: const Uuid().v4(),
                title: parsed.title.isNotEmpty ? parsed.title : rawText,
                plannedDate: plannedDate,
                dueTime: resolvedDueTime,
                priority: priority,
                urlLink: parsed.urlLink,
                createdAt: DateTime.now(),
              );
              final map = Map<String, dynamic>.from(task.toMap());
              map['updated_at'] = DateTime.now().toIso8601String();
              await storage.saveTask(task.id, map);
              await storage.addToSyncQueue('task_${task.id}', {
                'table': 'tasks',
                'action': 'upsert',
                'owner_id': ownerKey,
                'data': map,
              });
            }
          }
          await HomeWidget.saveWidgetData<String>(
            'pending_quick_captures',
            '[]',
          );
        }
      } else if (path == '/focus_pause' ||
          path == '/focus_resume' ||
          path == '/focus_add5' ||
          path == '/focus_complete') {
        await _handleBackgroundFocusControl(
          path: path,
          storage: storage,
          ownerKey: ownerKey,
        );
      }

      await HomeWidget.saveWidgetData<bool>('bg_sync_dirty', true);
      await syncAllWidgets(storageOverride: storage);
    } catch (_) {}
  }

  static Future<void> _handleBackgroundFocusControl({
    required String path,
    required LocalStorageService storage,
    String ownerKey = 'guest',
  }) async {
    final raw = storage.getPreference('focus_active_timer');
    if (raw is! Map) return;
    final data = Map<String, dynamic>.from(raw);
    if (data['hasActiveSession'] != true) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final subMode = data['subMode']?.toString() ?? 'pomodoroCycle';
    final mode = FocusMode.fromString(data['mode']?.toString());
    final parsedSubMode = FocusSubMode.fromString(subMode);
    final isBreak = data['isBreakPhase'] == true;
    final isCountdown = subMode != 'openFlowStopwatch' || isBreak;
    final taskTitle = data['taskTitle']?.toString() ?? 'Focus Session';
    final category = data['focusCategory']?.toString() ?? 'Deep Work';
    final connectedTaskId = data['connectedTaskId']?.toString();
    var isRunning = data['isRunning'] == true;
    var displaySecs = (data['displaySeconds'] as num?)?.toInt() ?? 0;
    var targetMs = (data['phaseTargetEndAtMs'] as num?)?.toInt();
    var startMs = (data['phaseStartedAtMs'] as num?)?.toInt();
    var pausedMs = (data['pausedAtMs'] as num?)?.toInt();
    var plannedSecs = (data['totalPlannedSeconds'] as num?)?.toInt() ?? 1500;
    final accumulatedSecs = (data['accumulatedFocusSeconds'] as num?)?.toInt() ?? 0;

    if (path == '/focus_complete') {
      int phaseElapsed = 0;
      if (!isBreak) {
        if (!isCountdown) {
          phaseElapsed = isRunning && startMs != null
              ? ((nowMs - startMs) / 1000).round().clamp(0, 86400)
              : displaySecs;
        } else {
          final remaining = (isRunning && targetMs != null)
              ? ((targetMs - nowMs) / 1000).round().clamp(0, plannedSecs)
              : displaySecs;
          phaseElapsed = (plannedSecs - remaining).clamp(0, plannedSecs);
        }
      }
      final totalFocusedSecs = (accumulatedSecs + phaseElapsed).clamp(5, 86400);
      final now = DateTime.now();
      final todayDateStr = DateFormat('yyyy-MM-dd').format(now);
      final priorToday = storage
          .getAllFocusSessions()
          .where((s) => s['session_date']?.toString() == todayDateStr && s['is_completed'] == true)
          .length;
      final prefs = AppPreferencesController();
      final eval = FocusGamificationEngine.evaluateSession(
        mode: mode,
        durationSeconds: totalFocusedSecs,
        pomodoroRounds: (data['currentRound'] as num?)?.toInt() ?? 1,
        completedAt: now,
        priorSessionsToday: priorToday,
        rhymeStyle: prefs.rhymeStyle,
        customVerse: prefs.customFocusRhyme,
      );
      final session = FocusSession(
        id: const Uuid().v4(),
        mode: mode,
        subMode: parsedSubMode,
        focusCategory: category,
        taskTitle: taskTitle,
        connectedTaskId: connectedTaskId,
        plannedDurationSeconds: plannedSecs,
        actualDurationSeconds: totalFocusedSecs,
        pomodoroRoundsCompleted: mode == FocusMode.pomodoro
            ? ((data['currentRound'] as num?)?.toInt() ?? 1)
            : 1,
        achievedTagId: eval.primaryTag.id,
        achievedTagName: eval.primaryTag.name,
        xpEarned: eval.xpEarned,
        sessionDate: DateFormat('yyyy-MM-dd').format(now),
        startedAt: startMs != null
            ? DateTime.fromMillisecondsSinceEpoch(startMs)
            : now.subtract(Duration(seconds: totalFocusedSecs)),
        completedAt: now,
        isCompleted: true,
      );
      final sMap = session.toMap();
      await storage.saveFocusSession(session.id, sMap);
      await storage.addToSyncQueue('focus_${session.id}', {
        'table': 'focus_sessions',
        'action': 'upsert',
        'owner_id': ownerKey,
        'data': sMap,
      });

      if (connectedTaskId != null && connectedTaskId.isNotEmpty && totalFocusedSecs >= 30) {
        final rawTask = storage.getTask(connectedTaskId);
        if (rawTask != null) {
          final t = TaskItem.fromMap(rawTask);
          final addedMins = (totalFocusedSecs / 60).round().clamp(1, 1440);
          final updated = t.copyWith(
            actualDurationMinutes: (t.actualDurationMinutes ?? 0) + addedMins,
          );
          final tMap = Map<String, dynamic>.from(updated.toMap());
          tMap['updated_at'] = now.toIso8601String();
          await storage.saveTask(updated.id, tMap);
          await storage.addToSyncQueue('task_${updated.id}', {
            'table': 'tasks',
            'action': 'upsert',
            'owner_id': ownerKey,
            'data': tMap,
          });
        }
      }

      await storage.removePreference('focus_active_timer');
      await OsReminderService.cancelFocusEndReminder();
      await OsReminderService.cancelRunningFocusNotification();
      await updateFocusTimerState(
        hasActiveSession: false,
        isRunning: false,
        isCountdown: true,
        remainingSeconds: 0,
      );
      return;
    }

    if (path == '/focus_pause' && isRunning) {
      if (isCountdown && targetMs != null) {
        displaySecs = ((targetMs - nowMs) / 1000).round().clamp(0, 86400);
      } else if (!isCountdown && startMs != null) {
        displaySecs = ((nowMs - startMs) / 1000).round().clamp(0, 86400);
      }
      isRunning = false;
      pausedMs = nowMs;
      await OsReminderService.cancelFocusEndReminder();
    } else if (path == '/focus_resume' && !isRunning) {
      if (pausedMs != null) {
        final delta = nowMs - pausedMs;
        if (targetMs != null) targetMs += delta;
        if (startMs != null) startMs += delta;
      }
      isRunning = true;
      pausedMs = null;
      if (isCountdown && targetMs != null) {
        await OsReminderService.scheduleFocusEndReminder(
          targetEnd: DateTime.fromMillisecondsSinceEpoch(targetMs),
          taskTitle: isBreak ? 'Rest Break' : taskTitle,
          isBreak: isBreak,
        );
      }
    } else if (path == '/focus_add5') {
      if (isCountdown) {
        plannedSecs += 300;
        displaySecs += 300;
        if (targetMs != null) {
          targetMs += 300 * 1000;
        }
        if (isRunning && targetMs != null) {
          await OsReminderService.scheduleFocusEndReminder(
            targetEnd: DateTime.fromMillisecondsSinceEpoch(targetMs),
            taskTitle: isBreak ? 'Rest Break' : taskTitle,
            isBreak: isBreak,
          );
        }
      }
    }

    data['isRunning'] = isRunning;
    data['displaySeconds'] = displaySecs;
    data['totalPlannedSeconds'] = plannedSecs;
    data['phaseTargetEndAtMs'] = targetMs;
    data['phaseStartedAtMs'] = startMs;
    data['pausedAtMs'] = pausedMs;
    await storage.setPreference('focus_active_timer', data);

    await updateFocusTimerState(
      hasActiveSession: true,
      isRunning: isRunning,
      isCountdown: isCountdown,
      remainingSeconds: displaySecs,
      phaseTargetEpochMs: targetMs,
      phaseStartEpochMs: startMs,
      taskTitle: isBreak ? 'Rest Break' : taskTitle,
    );
    await OsReminderService.updateRunningFocusNotification(
      title: isBreak ? 'Rest Break • $taskTitle' : taskTitle,
      isRunning: isRunning,
      isCountdown: isCountdown,
      targetEpochMs: targetMs ?? 0,
      remainingSecs: displaySecs,
      phaseStartEpochMs: startMs ?? 0,
      modeLabel: isBreak ? 'Rest Break' : (isCountdown ? mode.displayName : 'Stopwatch'),
    );
  }

  static Future<LocalStorageService> _ensureStorageReady() async {
    if (sl.isRegistered<LocalStorageService>()) {
      return sl<LocalStorageService>();
    }
    final storage = LocalStorageService();
    await storage.init();
    return storage;
  }

  /// Pushes active Focus timer/stopwatch state so Android Focus Widget ticks live via Chronometer.
  static Future<void> updateFocusTimerState({
    required bool hasActiveSession,
    required bool isRunning,
    required bool isCountdown,
    required int remainingSeconds,
    int? phaseTargetEpochMs,
    int? phaseStartEpochMs,
    String taskTitle = '',
  }) async {
    if (kIsWeb) return;
    try {
      await HomeWidget.saveWidgetData<bool>(
        'focus_timer_active',
        hasActiveSession,
      );
      await HomeWidget.saveWidgetData<bool>('focus_timer_running', isRunning);
      await HomeWidget.saveWidgetData<bool>(
        'focus_timer_is_countdown',
        isCountdown,
      );
      await HomeWidget.saveWidgetData<int>(
        'focus_timer_remaining_secs',
        remainingSeconds,
      );
      await HomeWidget.saveWidgetData<String>(
        'focus_timer_target_epoch_ms',
        (phaseTargetEpochMs ?? 0).toString(),
      );
      await HomeWidget.saveWidgetData<String>(
        'focus_timer_start_epoch_ms',
        (phaseStartEpochMs ?? 0).toString(),
      );
      await HomeWidget.saveWidgetData<String>('focus_timer_title', taskTitle);
      await HomeWidget.updateWidget(androidName: focusWidgetProvider);
    } catch (_) {}
  }

  /// Synchronizes the Android Focus Centre Home Screen Widget
  static Future<void> updateFocusWidget({
    required FocusStatsSummary summary,
    int dailyQuotaMinutes = 120,
  }) async {
    if (kIsWeb) return;
    try {
      final quota = dailyQuotaMinutes.clamp(15, 720);
      final pct = ((summary.today.totalMinutes / quota) * 100).round().clamp(
        0,
        999,
      );
      await HomeWidget.saveWidgetData<String>(
        'focus_today_text',
        'Today ${summary.today.formattedDuration}',
      );
      await HomeWidget.saveWidgetData<String>(
        'focus_week_text',
        'Week ${summary.thisWeek.formattedDuration}',
      );
      await HomeWidget.saveWidgetData<String>(
        'focus_rank_text',
        'Lv.${summary.rankProfile.level} ${summary.rankProfile.rankTitle}',
      );
      await HomeWidget.saveWidgetData<String>(
        'focus_quota_text',
        '$pct% of ${quota}m quota',
      );
      await HomeWidget.saveWidgetData<String>(
        'focus_streak_text',
        '${summary.currentDayStreak}d streak',
      );
      await HomeWidget.updateWidget(androidName: focusWidgetProvider);
    } catch (_) {}
  }

  /// 1. Synchronize Habit Tracker Widget (prioritizes current DayPart window)
  static Future<void> updateHabitsWidget({
    required List<Habit> habits,
    required List<HabitCompletion> completions,
    DateTime? referenceTime,
  }) async {
    try {
      final active = habits.where((h) => h.isActive).toList();
      final completedHabitIds = completions
          .where((c) => c.isCompleted)
          .map((c) => c.habitId)
          .toSet();
      final currentWindow = DayPart.current(referenceTime);
      final ordered = List<Habit>.from(active)
        ..sort((a, b) {
          final aDone = completedHabitIds.contains(a.id);
          final bDone = completedHabitIds.contains(b.id);
          if (aDone != bDone) return aDone ? 1 : -1;
          final aNow = a.dayPart == currentWindow ? 0 : 1;
          final bNow = b.dayPart == currentWindow ? 0 : 1;
          if (aNow != bNow) return aNow.compareTo(bNow);
          final stackCmp = ItemStackSorter.compare(
            aDone: aDone,
            bDone: bDone,
            aStatus: a.status,
            bStatus: b.status,
            aPriority: a.priority,
            bPriority: b.priority,
            aStackOrder: a.stackOrder,
            bStackOrder: b.stackOrder,
            aCreatedAt: a.createdAt,
            bCreatedAt: b.createdAt,
          );
          if (stackCmp != 0) return stackCmp;
          return a.dayPart.index.compareTo(b.dayPart.index);
        });
      final total = active.length;
      final doneCount = active
          .where((h) => completedHabitIds.contains(h.id))
          .length;
      final percent = total > 0 ? ((doneCount / total) * 100).toInt() : 0;

      await HomeWidget.saveWidgetData<String>(
        'habit_progress_text',
        '$doneCount of $total Done • ${currentWindow.displayName}',
      );
      await HomeWidget.saveWidgetData<int>('habit_progress_percent', percent);
      await HomeWidget.saveWidgetData<String>(
        'habit_items_json',
        jsonEncode(
          ordered
              .map(
                (h) => {
                  'id': h.id,
                  'title': h.title,
                  'done': completedHabitIds.contains(h.id),
                  'dayPart': h.dayPart.name,
                  'dayPartLabel': h.dayPart.displayName,
                },
              )
              .toList(),
        ),
      );

      for (int i = 0; i < 3; i++) {
        if (i < ordered.length) {
          final h = ordered[i];
          final isDone = completedHabitIds.contains(h.id);
          final check = isDone ? '✓' : '○';
          final tag = h.dayPart != DayPart.anytime
              ? ' [${h.dayPart.displayName}]'
              : '';
          await HomeWidget.saveWidgetData<String>(
            'habit_item_${i + 1}',
            '$check  ${h.title}$tag',
          );
          await HomeWidget.saveWidgetData<String>('habit_item_id_$i', h.id);
        } else {
          await HomeWidget.saveWidgetData<String>(
            'habit_item_${i + 1}',
            i == 0 && ordered.isEmpty ? 'No active habits • Tap to add' : '',
          );
          await HomeWidget.saveWidgetData<String>('habit_item_id_$i', '');
        }
      }

      await HomeWidget.updateWidget(name: habitWidgetProvider);
    } catch (_) {}
  }

  /// 2. Synchronize Today's Priorities / Focus Tasks Widget (prioritizes current DayPart window)
  static Future<void> updateTasksWidget({
    required List<TaskItem> tasks,
    DateTime? referenceTime,
  }) async {
    try {
      final currentWindow = DayPart.current(referenceTime);
      final ordered = List<TaskItem>.from(tasks)
        ..sort((a, b) {
          if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
          final aNow = a.dayPart == currentWindow ? 0 : 1;
          final bNow = b.dayPart == currentWindow ? 0 : 1;
          if (aNow != bNow) return aNow.compareTo(bNow);
          final stackCmp = ItemStackSorter.compare(
            aDone: a.isCompleted,
            bDone: b.isCompleted,
            aTop: a.isTopPriority,
            bTop: b.isTopPriority,
            aStatus: a.status,
            bStatus: b.status,
            aPriority: a.priority,
            bPriority: b.priority,
            aStackOrder: a.stackOrder,
            bStackOrder: b.stackOrder,
            aCreatedAt: a.createdAt,
            bCreatedAt: b.createdAt,
          );
          if (stackCmp != 0) return stackCmp;
          return a.dayPart.index.compareTo(b.dayPart.index);
        });
      final list = ordered.take(3).toList();
      final completedCount = tasks.where((t) => t.isCompleted).length;
      final percent = tasks.isNotEmpty
          ? ((completedCount / tasks.length) * 100).toInt()
          : 0;

      await HomeWidget.saveWidgetData<String>(
        'tasks_count_text',
        '$completedCount/${tasks.length} Done • ${currentWindow.displayName}',
      );
      await HomeWidget.saveWidgetData<int>('tasks_progress_percent', percent);
      await HomeWidget.saveWidgetData<String>(
        'task_items_json',
        jsonEncode(
          ordered
              .asMap()
              .entries
              .map(
                (entry) => {
                  'id': entry.value.id,
                  'title': entry.value.title,
                  'index': entry.key + 1,
                  'done': entry.value.isCompleted,
                  'dayPart': entry.value.dayPart.name,
                  'dayPartLabel': entry.value.dayPart.displayName,
                },
              )
              .toList(),
        ),
      );

      for (int i = 0; i < 3; i++) {
        if (i < list.length) {
          final t = list[i];
          final check = t.isCompleted ? '✓' : '○';
          final tag = t.dayPart != DayPart.anytime
              ? ' [${t.dayPart.displayName}]'
              : '';
          await HomeWidget.saveWidgetData<String>(
            'task_item_${i + 1}',
            '$check  ${i + 1}. ${t.title}$tag',
          );
          await HomeWidget.saveWidgetData<String>('task_item_id_$i', t.id);
        } else {
          await HomeWidget.saveWidgetData<String>(
            'task_item_${i + 1}',
            i == 0 && tasks.isEmpty
                ? 'No tasks planned today • Tap to add'
                : '',
          );
          await HomeWidget.saveWidgetData<String>('task_item_id_$i', '');
        }
      }

      await HomeWidget.updateWidget(name: tasksWidgetProvider);
    } catch (_) {}
  }

  /// 3. Synchronize Strategic Weekly, Custom-Days & Monthly Goals Widget
  static Future<void> updateGoalsWidget({required List<Goal> goals}) async {
    try {
      final weekly = goals
          .where((g) => g.timeframe == GoalTimeframe.weekly)
          .toList();
      final custom = goals
          .where((g) => g.timeframe == GoalTimeframe.custom)
          .toList();
      final monthly = goals
          .where((g) => g.timeframe == GoalTimeframe.monthly)
          .toList();

      final goal1 = weekly.isNotEmpty
          ? weekly.first
          : (custom.isNotEmpty
                ? custom.first
                : (goals.isNotEmpty ? goals.first : null));
      final remaining = goals
          .where((g) => goal1 == null || g.id != goal1.id)
          .toList();
      final goal2 =
          monthly.where((g) => goal1 == null || g.id != goal1.id).isNotEmpty
          ? monthly.firstWhere((g) => goal1 == null || g.id != goal1.id)
          : (remaining.isNotEmpty ? remaining.first : null);

      await HomeWidget.saveWidgetData<String>(
        'goals_active_text',
        '${goals.length} Active Trajectory',
      );

      if (goal1 != null) {
        final incomplete = goal1.milestones
            .where((m) => !m.isCompleted)
            .toList();
        final nextMilestone = incomplete.isNotEmpty
            ? 'Next: ${incomplete.first.title}'
            : 'All milestones complete';
        final spanTag = goal1.timeframe == GoalTimeframe.custom
            ? ' (${goal1.totalSpanDays}d)'
            : '';
        await HomeWidget.saveWidgetData<String>(
          'goal_1_title',
          '${goal1.title}$spanTag',
        );
        await HomeWidget.saveWidgetData<String>(
          'goal_1_progress',
          '${goal1.calculateEffectiveProgress()}%',
        );
        await HomeWidget.saveWidgetData<String>(
          'goal_1_milestone',
          nextMilestone,
        );
      } else {
        await HomeWidget.saveWidgetData<String>(
          'goal_1_title',
          'No active goal',
        );
        await HomeWidget.saveWidgetData<String>('goal_1_progress', '0%');
        await HomeWidget.saveWidgetData<String>(
          'goal_1_milestone',
          'Tap to set a weekly or sprint goal',
        );
      }

      if (goal2 != null) {
        final incomplete = goal2.milestones
            .where((m) => !m.isCompleted)
            .toList();
        final nextMilestone = incomplete.isNotEmpty
            ? 'Next: ${incomplete.first.title}'
            : 'All milestones complete';
        final spanTag = goal2.timeframe == GoalTimeframe.custom
            ? ' (${goal2.totalSpanDays}d)'
            : '';
        await HomeWidget.saveWidgetData<String>(
          'goal_2_title',
          '${goal2.title}$spanTag',
        );
        await HomeWidget.saveWidgetData<String>(
          'goal_2_progress',
          '${goal2.calculateEffectiveProgress()}%',
        );
        await HomeWidget.saveWidgetData<String>(
          'goal_2_milestone',
          nextMilestone,
        );
      } else {
        await HomeWidget.saveWidgetData<String>('goal_2_title', '');
        await HomeWidget.saveWidgetData<String>('goal_2_progress', '');
        await HomeWidget.saveWidgetData<String>('goal_2_milestone', '');
      }

      await HomeWidget.updateWidget(name: goalsWidgetProvider);
    } catch (_) {}
  }

  /// 4. Pin a Second Brain Knowledge Base Note to Home Widget
  static Future<void> pinNoteToWidget(Note note) async {
    try {
      final lines = note.content
          .split('\n')
          .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
          .toList();
      final snippet = lines.isNotEmpty ? lines.take(2).join(' ') : note.content;
      final cleanSnippet = snippet.length > 140
          ? '${snippet.substring(0, 140)}...'
          : snippet;
      final tagStr = note.tags.isNotEmpty
          ? note.tags.map((t) => '#$t').take(2).join(' ')
          : '#knowledge';
      final updatedStr =
          'Updated ${DateFormat('MMM d').format(note.updatedAt)}';

      await HomeWidget.saveWidgetData<String>('note_title', note.title);
      await HomeWidget.saveWidgetData<String>('note_tag', tagStr);
      await HomeWidget.saveWidgetData<String>('note_content', cleanSnippet);
      await HomeWidget.saveWidgetData<String>('note_updated', updatedStr);

      await HomeWidget.updateWidget(name: noteWidgetProvider);
    } catch (_) {}
  }

  /// 5. Synchronize Habit Consistency Heatmap & Streak Pill
  static Future<void> updateConsistencyWidget({
    int unbrokenStreakDays = 0,
    List<bool>? last7DaysCompleted,
    String? summaryText,
  }) async {
    try {
      final days = last7DaysCompleted ?? List.filled(7, false);
      final streakStr = unbrokenStreakDays > 0
          ? '🔥 $unbrokenStreakDays DAYS UNBROKEN'
          : '0 DAYS STREAK';
      final completedThisWeek = days.where((d) => d).length;
      final summary =
          summaryText ?? '$completedThisWeek of 7 days completed this week';

      await HomeWidget.saveWidgetData<String>('streak_count_text', streakStr);
      await HomeWidget.saveWidgetData<String>('consistency_summary', summary);

      for (int i = 0; i < 7; i++) {
        final isDone = i < days.length ? days[i] : false;
        await HomeWidget.saveWidgetData<bool>(
          'consistency_day_${i + 1}',
          isDone,
        );
      }

      await HomeWidget.updateWidget(name: consistencyWidgetProvider);
    } catch (_) {}
  }

  /// 7. Synchronize Read-Later Resurfacer Widget
  static Future<void> updateReadLaterWidget({
    required List<Note> readLaterNotes,
  }) async {
    try {
      if (readLaterNotes.isEmpty) {
        await HomeWidget.saveWidgetData<String>(
          'read_later_title',
          'All Caught Up',
        );
        await HomeWidget.saveWidgetData<String>(
          'read_later_tags',
          '#reading_list',
        );
        await HomeWidget.saveWidgetData<String>(
          'read_later_estimate',
          '0-min read',
        );
        await HomeWidget.saveWidgetData<String>(
          'read_later_subtext',
          'No stale reading items',
        );
        await HomeWidget.saveWidgetData<String>(
          'read_later_url',
          'orbito://action/read_later',
        );
        await HomeWidget.updateWidget(name: readLaterWidgetProvider);
        return;
      }

      final item = readLaterNotes.first;
      final linkMatch = RegExp(r'https?://[^\s]+').firstMatch(item.content);
      final rawUrl = linkMatch?.group(0) ?? '';
      final metadata = rawUrl.isNotEmpty
          ? SmartUrlMetadataService.analyzeUrl(rawUrl)
          : null;

      final est = metadata?.readingTimeLabel ?? '5-min read';
      final tags = item.tags.isNotEmpty
          ? item.tags.map((t) => '#$t').take(2).join(' ')
          : '#reading_list';
      final ageDays = DateTime.now().difference(item.createdAt).inDays;
      final subtext = ageDays > 0
          ? 'Saved $ageDays days ago • Tap to open Notes'
          : 'Added today • Tap to open Notes';

      await HomeWidget.saveWidgetData<String>('read_later_title', item.title);
      await HomeWidget.saveWidgetData<String>('read_later_tags', tags);
      await HomeWidget.saveWidgetData<String>('read_later_estimate', est);
      await HomeWidget.saveWidgetData<String>('read_later_subtext', subtext);
      await HomeWidget.saveWidgetData<String>(
        'read_later_url',
        'orbito://action/read_later',
      );
      await HomeWidget.updateWidget(name: readLaterWidgetProvider);
    } catch (_) {}
  }

  /// 9. Synchronize Quick Capture & Daily Rituals Widget
  static Future<void> updateQuickCaptureWidget({
    required bool isMorningDone,
    required bool isEveningDone,
  }) async {
    if (kIsWeb) return;
    try {
      await HomeWidget.saveWidgetData<String>(
        'quick_capture_date_text',
        DateFormat('EEE, MMM d').format(DateTime.now()).toUpperCase(),
      );
      await HomeWidget.saveWidgetData<String>(
        'quick_morning_status',
        isMorningDone ? 'Morning ✓' : 'Morning ○',
      );
      await HomeWidget.saveWidgetData<String>(
        'quick_evening_status',
        isEveningDone ? 'Evening ✓' : 'Evening ○',
      );
      await HomeWidget.updateWidget(name: quickCaptureWidgetProvider);
    } catch (_) {}
  }

  /// 9. Synchronize Live Readiness & Next Best Action Widget
  static Future<void> updateReadinessWidget({
    required ReadinessReport report,
    required String nextActionHeadline,
    required String breakdownText,
  }) async {
    if (kIsWeb) return;
    try {
      await HomeWidget.saveWidgetData<String>(
        'readiness_score_text',
        '${report.overallScore}%',
      );
      await HomeWidget.saveWidgetData<String>(
        'readiness_status_text',
        report.statusGrade,
      );
      await HomeWidget.saveWidgetData<String>(
        'readiness_next_action',
        nextActionHeadline,
      );
      await HomeWidget.saveWidgetData<String>(
        'readiness_breakdown_text',
        breakdownText,
      );
      await HomeWidget.updateWidget(name: readinessWidgetProvider);
    } catch (_) {}
  }

  /// Universal Synchronizer: Syncs all 9 Android home-screen widgets from storage
  static Future<void> syncAllWidgets({
    LocalStorageService? storageOverride,
  }) async {
    if (kIsWeb) return;
    if (storageOverride == null && _syncInFlight != null) {
      return _syncInFlight!;
    }
    final future = _runSyncAllWidgets(storageOverride: storageOverride);
    if (storageOverride == null) {
      _syncInFlight = future;
    }
    try {
      await future;
    } finally {
      if (storageOverride == null && identical(_syncInFlight, future)) {
        _syncInFlight = null;
      }
    }
  }

  static Future<void> _runSyncAllWidgets({
    LocalStorageService? storageOverride,
  }) async {
    try {
      final LocalStorageService storage;
      if (storageOverride != null) {
        storage = storageOverride;
      } else {
        if (!sl.isRegistered<LocalStorageService>()) return;
        storage = sl<LocalStorageService>();
      }
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

      // Habits
      final habits = storage
          .getAllHabits()
          .map((h) => Habit.fromMap(h))
          .toList();
      final completions = storage
          .getCompletionsForDate(today)
          .map((c) => HabitCompletion.fromMap(c))
          .toList();
      await updateHabitsWidget(habits: habits, completions: completions);

      // Tasks
      final tasks = storage
          .getTasksForDate(today)
          .map((t) => TaskItem.fromMap(t))
          .toList();
      await updateTasksWidget(tasks: tasks);

      // Goals
      final goals = storage.getAllGoals().map((g) => Goal.fromMap(g)).toList();
      await updateGoalsWidget(goals: goals);

      // Notes (Latest note + full catalog for per-widget instance pinning)
      final notes = storage.getAllNotes().map((n) => Note.fromMap(n)).toList();
      if (notes.isNotEmpty) {
        notes.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        await HomeWidget.saveWidgetData<String>(
          'notes_catalog_json',
          jsonEncode(
            notes.map((n) {
              final lines = n.content
                  .split('\n')
                  .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
                  .toList();
              final snippet = lines.isNotEmpty
                  ? lines.take(2).join(' ')
                  : n.content;
              final cleanSnippet = snippet.length > 140
                  ? '${snippet.substring(0, 140)}...'
                  : snippet;
              final tagStr = n.tags.isNotEmpty
                  ? n.tags.map((t) => '#$t').take(2).join(' ')
                  : '#knowledge';
              final updatedStr =
                  'Updated ${DateFormat('MMM d').format(n.updatedAt)}';
              return {
                'id': n.id,
                'title': n.title,
                'tag': tagStr,
                'content': cleanSnippet,
                'updated': updatedStr,
              };
            }).toList(),
          ),
        );
        await pinNoteToWidget(notes.first);
      } else {
        await HomeWidget.saveWidgetData<String>('notes_catalog_json', '[]');
        await HomeWidget.saveWidgetData<String>('note_title', 'Knowledge Base');
        await HomeWidget.saveWidgetData<String>('note_tag', '#second_brain');
        await HomeWidget.saveWidgetData<String>(
          'note_content',
          'No notes saved yet. Tap to capture your first insight.',
        );
        await HomeWidget.saveWidgetData<String>(
          'note_updated',
          'Tap to open Notes',
        );
        await HomeWidget.updateWidget(name: noteWidgetProvider);
      }

      // Focus & Next Best Action
      final focusSessions = storage
          .getAllFocusSessions()
          .map((m) => FocusSession.fromMap(m))
          .toList();
      final focusSummary = FocusAnalyticsEngine.summarize(
        sessions: focusSessions,
      );
      final nextAction = NextBestActionEngine.computeNextBestAction(
        todayTasks: tasks,
      );
      await updateFocusWidget(
        summary: focusSummary,
        dailyQuotaMinutes: AppPreferencesController().dailyFocusQuotaMinutes,
      );

      // Consistency Widget (Last 7 days + Best Real Streak)
      final allCompletions = storage
          .getAllCompletions()
          .map((c) => HabitCompletion.fromMap(c))
          .toList();
      int bestHabitStreak = 0;
      for (final h in habits.where((hb) => hb.isActive)) {
        final hComps = allCompletions.where((c) => c.habitId == h.id).toList();
        final s = StreakCalculator.calculateCurrentStreak(
          habit: h,
          completions: hComps,
        );
        if (s > bestHabitStreak) bestHabitStreak = s;
      }

      final last7 = <bool>[];
      for (int i = 6; i >= 0; i--) {
        final d = DateFormat(
          'yyyy-MM-dd',
        ).format(DateTime.now().subtract(Duration(days: i)));
        final dayCompletions = storage.getCompletionsForDate(d);
        last7.add(
          dayCompletions.any((c) => HabitCompletion.fromMap(c).isCompleted),
        );
      }
      await updateConsistencyWidget(
        unbrokenStreakDays: bestHabitStreak,
        last7DaysCompleted: last7,
      );

      // Read Later Widget
      final readLaterNotes = notes.where((n) {
        final hasLink = RegExp(r'https?://[^\s]+').hasMatch(n.content);
        final isOld = DateTime.now().difference(n.createdAt).inDays >= 7;
        return hasLink && isOld;
      }).toList();
      await updateReadLaterWidget(readLaterNotes: readLaterNotes);

      // Quick Capture & Daily Rituals + Readiness Telemetry Widgets
      final morning = storage.getMorningStartup(today);
      final evening = storage.getEveningShutdown(today);
      final isMorningDone = morning?['is_completed'] == true;
      final isEveningDone = evening?['is_completed'] == true;
      await updateQuickCaptureWidget(
        isMorningDone: isMorningDone,
        isEveningDone: isEveningDone,
      );

      final userName =
          storage
              .getPreference('display_name', defaultValue: 'Explorer')
              ?.toString() ??
          'Explorer';
      final readiness = AssistantIntelligenceEngine.computeReadinessIndex(
        userName: userName,
        todayTasks: tasks,
        scheduledHabits: habits,
        todayCompletions: completions,
        isMorningDone: isMorningDone,
        isEveningDone: isEveningDone,
        focusSessions: focusSessions,
      );
      final doneTasks = tasks.where((t) => t.isCompleted).length;
      final activeHabits = habits.where((h) => h.isActive).toList();
      final doneHabits = activeHabits
          .where(
            (h) => completions.any((c) => c.habitId == h.id && c.isCompleted),
          )
          .length;
      final nextHeadline = nextAction != null
          ? 'Next: ${nextAction.headline}'
          : (doneTasks == tasks.length && tasks.isNotEmpty
                ? 'All today\'s tasks complete'
                : 'Tap + to plan today\'s focus');
      await updateReadinessWidget(
        report: readiness,
        nextActionHeadline: nextHeadline,
        breakdownText:
            'Tasks $doneTasks/${tasks.length} • Habits $doneHabits/${activeHabits.length} • Focus ${focusSummary.today.formattedDuration}',
      );

      // All 7 Progress Tracker Home-Screen Widgets
      await updateProgressTrackerWidgets(
        tasks: tasks,
        habits: habits,
        completions: allCompletions,
        focusSessions: focusSessions,
        goals: goals,
        notes: notes,
        routineRecords: storage.getAllRoutineRecords(),
      );
    } catch (_) {}
  }

  /// Computes fresh telemetry once and pushes all 7 Progress Tracker widget payloads.
  static Future<void> updateProgressTrackerWidgets({
    required List<TaskItem> tasks,
    required List<Habit> habits,
    required List<HabitCompletion> completions,
    required List<FocusSession> focusSessions,
    required List<Goal> goals,
    required List<Note> notes,
    List<Map<String, dynamic>> routineRecords = const [],
    int? dailyFocusQuotaMinutes,
  }) async {
    if (kIsWeb) return;
    try {
      final snapshot = ProgressTrackerEngine.compute(
        tasks: tasks,
        habits: habits,
        completions: completions,
        focusSessions: focusSessions,
        goals: goals,
        notes: notes,
        routineRecords: routineRecords,
        dailyFocusQuotaMinutes:
            dailyFocusQuotaMinutes ??
            AppPreferencesController().dailyFocusQuotaMinutes,
      );
      final payloads = ProgressTrackerEngine.encodeWidgetPayloads(snapshot);
      for (final entry in payloads.entries) {
        await HomeWidget.saveWidgetData<String>(entry.key, entry.value);
      }

      const providers = <String>[
        momentumWidgetProvider,
        radarWidgetProvider,
        goalBurnupWidgetProvider,
        workloadWidgetProvider,
        dayFlowWidgetProvider,
        orbitRingsWidgetProvider,
        progressHubWidgetProvider,
      ];
      for (final provider in providers) {
        await HomeWidget.updateWidget(name: provider);
      }
    } catch (_) {}
  }
}
