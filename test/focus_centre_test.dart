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
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/core/sync/sync_manager.dart';
import 'package:orbito/features/assistant/domain/services/jarvis_protocol_engine.dart';
import 'package:orbito/features/assistant/domain/services/voice_briefing_generator.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/domain/services/focus_gamification_engine.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Focus Centre Models & Serialization', () {
    test('FocusSession serializes and deserializes cleanly for both modes', () {
      final started = DateTime(2026, 12, 1, 9, 0);
      final completed = DateTime(2026, 12, 1, 9, 50);

      final session = FocusSession(
        id: 'fs_1',
        mode: FocusMode.customOwn,
        subMode: FocusSubMode.openFlowStopwatch,
        focusCategory: 'Coding',
        taskTitle: 'Architect Sync Layer',
        connectedTaskId: 'task_42',
        plannedDurationSeconds: 0,
        actualDurationSeconds: 3000,
        pomodoroRoundsCompleted: 1,
        achievedTagId: 'iron_will',
        achievedTagName: 'Iron Will',
        xpEarned: 135,
        sessionDate: '2026-12-01',
        startedAt: started,
        completedAt: completed,
        isCompleted: true,
      );

      final restored = FocusSession.fromMap(session.toMap());
      expect(restored.id, 'fs_1');
      expect(restored.mode, FocusMode.customOwn);
      expect(restored.subMode, FocusSubMode.openFlowStopwatch);
      expect(restored.focusCategory, 'Coding');
      expect(restored.focusedMinutes, 50);
      expect(restored.achievedTagId, 'iron_will');
      expect(restored.achievedTagName, 'Iron Will');
      expect(restored.xpEarned, 135);
    });
  });

  group('FocusGamificationEngine', () {
    test('Awards Pomodoro Striker tag and rhyme for single Pomodoro', () {
      final eval = FocusGamificationEngine.evaluateSession(
        mode: FocusMode.pomodoro,
        durationSeconds: 25 * 60,
        pomodoroRounds: 1,
        completedAt: DateTime(2026, 12, 1, 14, 0),
        priorSessionsToday: 0,
      );

      expect(eval.primaryTag.id, 'pomodoro_striker');
      expect(eval.xpEarned, greaterThan(40));
      expect(eval.completionRhyme.toLowerCase(), contains('pomodoro'));
      expect(eval.completionRhyme.toLowerCase(), contains('tap to stop'));
    });

    test('Awards Cycle Architect tag for multi-round Pomodoro', () {
      final eval = FocusGamificationEngine.evaluateSession(
        mode: FocusMode.pomodoro,
        durationSeconds: 25 * 60,
        pomodoroRounds: 2,
        completedAt: DateTime(2026, 12, 1, 15, 0),
        priorSessionsToday: 0,
      );

      expect(eval.primaryTag.id, 'multi_cycle_champion');
      expect(eval.primaryTag.name, 'Cycle Architect');
    });

    test('Awards Ultra Deep Diver for 90+ minute solo focus session', () {
      final eval = FocusGamificationEngine.evaluateSession(
        mode: FocusMode.customOwn,
        durationSeconds: 95 * 60,
        pomodoroRounds: 1,
        completedAt: DateTime(2026, 12, 1, 16, 0),
        priorSessionsToday: 0,
      );

      expect(eval.primaryTag.id, 'ultra_deep_diver');
      expect(eval.xpEarned, greaterThanOrEqualTo(200));
    });

    test('Awards Dawn Monk for early morning focus before 9 AM', () {
      final eval = FocusGamificationEngine.evaluateSession(
        mode: FocusMode.customOwn,
        durationSeconds: 30 * 60,
        pomodoroRounds: 1,
        completedAt: DateTime(2026, 12, 1, 7, 30),
        priorSessionsToday: 0,
      );

      expect(eval.primaryTag.id, 'dawn_monk');
    });

    test('Computes progressive Focus Ranks accurately from lifetime XP', () {
      expect(FocusGamificationEngine.computeRankProfile(0).rankTitle, 'Focus Initiate');
      expect(FocusGamificationEngine.computeRankProfile(250).rankTitle, 'Calm Apprentice');
      expect(FocusGamificationEngine.computeRankProfile(600).level, 3);
      expect(FocusGamificationEngine.computeRankProfile(1200).rankTitle, 'Monk Mode');
      expect(FocusGamificationEngine.computeRankProfile(4000).rankTitle, 'Grandmaster Sovereign');
    });
  });

  group('FocusAnalyticsEngine Day / Week / Month Aggregation', () {
    test('Correctly isolates and sums Day, Current Week, and Current Month focus totals', () {
      // Reference: Wednesday Dec 2, 2026
      final ref = DateTime(2026, 12, 2, 18, 0);

      final sessions = [
        // Today (Dec 2, 2026): 25m Pomodoro
        FocusSession(
          id: 's1',
          mode: FocusMode.pomodoro,
          subMode: FocusSubMode.pomodoroCycle,
          focusCategory: 'Coding',
          taskTitle: 'Feature A',
          plannedDurationSeconds: 1500,
          actualDurationSeconds: 1500,
          achievedTagId: 'pomodoro_striker',
          achievedTagName: 'Pomodoro Striker',
          xpEarned: 83,
          sessionDate: '2026-12-02',
          startedAt: DateTime(2026, 12, 2, 10, 0),
          completedAt: DateTime(2026, 12, 2, 10, 25),
        ),
        // Yesterday (Tuesday Dec 1, 2026 - same week & month): 45m Solo
        FocusSession(
          id: 's2',
          mode: FocusMode.customOwn,
          subMode: FocusSubMode.customCountdown,
          focusCategory: 'Deep Work',
          taskTitle: 'Design Spec',
          plannedDurationSeconds: 2700,
          actualDurationSeconds: 2700,
          achievedTagId: 'iron_will',
          achievedTagName: 'Iron Will',
          xpEarned: 128,
          sessionDate: '2026-12-01',
          startedAt: DateTime(2026, 12, 1, 14, 0),
          completedAt: DateTime(2026, 12, 1, 14, 45),
        ),
        // Earlier in same week (Monday Nov 30, 2026 - same week, previous month!): 60m
        FocusSession(
          id: 's3',
          mode: FocusMode.customOwn,
          subMode: FocusSubMode.openFlowStopwatch,
          focusCategory: 'Strategy',
          taskTitle: 'Roadmap',
          plannedDurationSeconds: 0,
          actualDurationSeconds: 3600,
          achievedTagId: 'flow_sovereign',
          achievedTagName: 'Flow Sovereign',
          xpEarned: 190,
          sessionDate: '2026-11-30',
          startedAt: DateTime(2026, 11, 30, 11, 0),
          completedAt: DateTime(2026, 11, 30, 12, 0),
        ),
      ];

      final summary = FocusAnalyticsEngine.summarize(
        sessions: sessions,
        referenceTime: ref,
      );

      // Today = 25m
      expect(summary.today.totalMinutes, 25);
      expect(summary.today.sessionCount, 1);

      // Current Week (Mon Nov 30 .. Sun Dec 6) = 25 + 45 + 60 = 130m
      expect(summary.thisWeek.totalMinutes, 130);
      expect(summary.thisWeek.sessionCount, 3);
      expect(summary.thisWeek.pomodoroCount, 1);
      expect(summary.thisWeek.customOwnCount, 2);

      // Current Month (December 2026) = 25 + 45 = 70m
      expect(summary.thisMonth.totalMinutes, 70);
      expect(summary.thisMonth.sessionCount, 2);

      // Streak covering Dec 2 -> Dec 1 -> Nov 30 = 3 consecutive days
      expect(summary.currentDayStreak, 3);
    });
  });

  group('J.A.R.V.I.S. & End-of-Day Focus Integration', () {
    final now = DateTime(2026, 12, 2, 20, 0);
    final sessions = [
      FocusSession(
        id: 'jf1',
        mode: FocusMode.pomodoro,
        subMode: FocusSubMode.pomodoroCycle,
        focusCategory: 'Coding',
        taskTitle: 'Focus Integration',
        plannedDurationSeconds: 1500,
        actualDurationSeconds: 2700, // 45m
        achievedTagId: 'pomodoro_striker',
        achievedTagName: 'Pomodoro Striker',
        xpEarned: 113,
        sessionDate: '2026-12-02',
        startedAt: DateTime(2026, 12, 2, 16, 0),
        completedAt: DateTime(2026, 12, 2, 16, 45),
      ),
    ];

    test('processCommand answers Focus query with Today, Week, Month stats', () {
      final response = JarvisProtocolEngine.processCommand(
        input: 'How much did I focus today, this week & month?',
        userName: 'Saumya',
        tasks: const [],
        habits: const [],
        completions: const [],
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
        focusSessions: sessions,
        referenceTime: now,
      );

      expect(response.actionType, JarvisActionType.focusTelemetry);
      expect(response.metadata['todayMinutes'], 45);
      expect(response.metadata['weekMinutes'], 45);
      expect(response.metadata['monthMinutes'], 45);
      expect(response.spokenDialogue, contains('45 minutes'));
    });

    test('processCommand launches Focus Centre for Pomodoro or Custom Own', () {
      final pomo = JarvisProtocolEngine.processCommand(
        input: 'Jarvis start pomodoro',
        userName: 'Saumya',
        tasks: const [],
        habits: const [],
        completions: const [],
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );
      expect(pomo.actionType, JarvisActionType.launchFocusCentre);
      expect(pomo.metadata['mode'], 'pomodoro');

      final own = JarvisProtocolEngine.processCommand(
        input: 'Jarvis focus on my own',
        userName: 'Saumya',
        tasks: const [],
        habits: const [],
        completions: const [],
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );
      expect(own.actionType, JarvisActionType.launchFocusCentre);
      expect(own.metadata['mode'], 'customOwn');
    });

    test('Evening Debrief reports focused minutes, tags, and weekly/monthly totals', () {
      final debrief = JarvisProtocolEngine.executeEveningDebriefAndStaging(
        userName: 'Saumya',
        todayTasks: [
          TaskItem(
            id: 't1',
            title: 'Done Task',
            plannedDate: '2026-12-02',
            createdAt: now,
          ),
        ],
        habits: const <Habit>[],
        completions: const <HabitCompletion>[],
        focusSessions: sessions,
        referenceTime: now,
      );

      expect(debrief.focusMinutesToday, 45);
      expect(debrief.focusMinutesWeek, 45);
      expect(debrief.focusMinutesMonth, 45);
      expect(debrief.earnedFocusTagsToday, contains('Pomodoro Striker'));
      expect(debrief.spokenDebrief, contains('Deep focus ledger'));

      final voiceBrief = VoiceBriefingGenerator.generateEveningDebrief(
        userName: 'Saumya',
        date: now,
        todayTasks: const [],
        scheduledHabits: const [],
        todayCompletions: const [],
        notesCreatedToday: 0,
        focusSessions: sessions,
      );
      expect(voiceBrief.fullSpeechText, contains('45 minutes'));
      expect(voiceBrief.fullSpeechText, contains('Pomodoro Striker'));
    });
  });

  group('Persistent Focus Alarm & Session Controller', () {
    test('Alarm remains ringing indefinitely until dismissAlarm is explicitly called', () async {
      final alarm = FocusAlarmService();
      await alarm.dismissAlarm();
      expect(alarm.isRinging, isFalse);

      final demoSession = FocusSession(
        id: 'alarm_test',
        mode: FocusMode.pomodoro,
        subMode: FocusSubMode.pomodoroCycle,
        focusCategory: 'Deep Work',
        taskTitle: 'Alarm Contract Test',
        plannedDurationSeconds: 1500,
        actualDurationSeconds: 1500,
        achievedTagId: 'pomodoro_striker',
        achievedTagName: 'Pomodoro Striker',
        xpEarned: 82,
        sessionDate: '2026-12-02',
        startedAt: DateTime(2026, 12, 2, 10, 0),
        completedAt: DateTime(2026, 12, 2, 10, 25),
      );

      await alarm.triggerPersistentCompletionAlarm(
        session: demoSession,
        rhyme: 'Test rhyme verse.',
        enableAudioLoop: false,
      );

      expect(alarm.isRinging, isTrue);
      await Future.delayed(const Duration(milliseconds: 50));
      // Still ringing until tapped off!
      expect(alarm.isRinging, isTrue);

      await alarm.dismissAlarm();
      expect(alarm.isRinging, isFalse);
    });

    test('FocusSessionController supports Pomodoro & Open Flow lifecycle cleanly', () async {
      final controller = FocusSessionController();
      controller.abandonSession();

      controller.startCustomOwn(
        subMode: FocusSubMode.openFlowStopwatch,
        category: 'Coding',
        taskTitle: 'Flow State Check',
        enableAudioLoop: false,
      );

      expect(controller.snapshot.hasActiveSession, isTrue);
      expect(controller.snapshot.isRunning, isTrue);
      expect(controller.snapshot.mode, FocusMode.customOwn);

      controller.pause();
      expect(controller.snapshot.isRunning, isFalse);

      controller.resume();
      expect(controller.snapshot.isRunning, isTrue);

      final concluded = await controller.completeSessionNow(triggerAlarm: true);
      expect(concluded, isNotNull);
      expect(concluded!.achievedTagId, isNotEmpty);
      expect(FocusAlarmService().isRinging, isTrue);

      await FocusAlarmService().dismissAlarm();
      controller.abandonSession();
    });
  });

  group('Focus Quotas, Combos, Boss Quests & Rhyme Styles', () {
    test('Combo multiplier boosts XP on multi-session days and 7-day streaks', () {
      final baseCombo = FocusGamificationEngine.computeComboMultiplier(
        priorSessionsToday: 0,
        currentDayStreak: 0,
      );
      expect(baseCombo.multiplier, 1.0);

      final hotCombo = FocusGamificationEngine.computeComboMultiplier(
        priorSessionsToday: 2,
        currentDayStreak: 7,
      );
      expect(hotCombo.multiplier, 2.0);
      expect(hotCombo.label, contains('2.0×'));

      final normalEval = FocusGamificationEngine.evaluateSession(
        mode: FocusMode.pomodoro,
        durationSeconds: 25 * 60,
        pomodoroRounds: 1,
        completedAt: DateTime(2026, 12, 1, 14, 0),
        priorSessionsToday: 0,
        currentDayStreak: 0,
      );
      final boostedEval = FocusGamificationEngine.evaluateSession(
        mode: FocusMode.pomodoro,
        durationSeconds: 25 * 60,
        pomodoroRounds: 1,
        completedAt: DateTime(2026, 12, 1, 14, 0),
        priorSessionsToday: 2,
        currentDayStreak: 7,
      );
      expect(boostedEval.comboMultiplier, 2.0);
      expect(boostedEval.xpEarned, greaterThan(normalEval.xpEarned));
    });

    test('Weekly Boss Quests compute progress accurately from weekly sessions', () {
      final ref = DateTime(2026, 12, 2, 12, 0);
      final sessions = List.generate(3, (i) {
        final ts = DateTime(2026, 12, 2, 9 + i * 2, 0);
        return FocusSession(
          id: 'quest_$i',
          mode: i == 0 ? FocusMode.pomodoro : FocusMode.customOwn,
          subMode: FocusSubMode.customCountdown,
          focusCategory: 'Deep Work',
          taskTitle: 'Block $i',
          plannedDurationSeconds: 2700,
          actualDurationSeconds: 2700, // 45 mins
          achievedTagId: 'deep_focus_specialist',
          achievedTagName: 'Deep Specialist',
          xpEarned: 100,
          sessionDate: '2026-12-02',
          startedAt: ts,
          completedAt: ts.add(const Duration(minutes: 45)),
        );
      });

      final quests = FocusGamificationEngine.computeWeeklyBossQuests(
        sessions: sessions,
        weeklyQuotaMinutes: 120,
        referenceTime: ref,
      );

      expect(quests.length, 4);
      final quotaQuest = quests.firstWhere((q) => q.id == 'quest_weekly_tithe');
      expect(quotaQuest.currentProgress, 120); // clamped to weeklyQuotaMinutes
      expect(quotaQuest.isCompleted, isTrue);

      final sprintQuest = quests.firstWhere((q) => q.id == 'quest_five_sprints');
      expect(sprintQuest.currentProgress, 3);
      expect(sprintQuest.isCompleted, isFalse);

      final dualQuest = quests.firstWhere((q) => q.id == 'quest_dual_mastery');
      expect(dualQuest.currentProgress, 3); // 1 Pomodoro + 2 Solo
    });

    test('Rhyme engine adapts verse cleanly for Poetic, Zen Chime, and Custom styles', () {
      final ironWill = FocusAchievementTag.byId('iron_will');
      final pomoTag = FocusAchievementTag.byId('pomodoro_striker');
      final sovereignTag = FocusAchievementTag.byId('flow_sovereign');

      final poetic = FocusGamificationEngine.buildCompletionRhyme(
        mode: FocusMode.customOwn,
        focusedMinutes: 45,
        tag: ironWill,
        xpEarned: 110,
        rhymeStyle: FocusRhymeStyle.poetic,
      );
      expect(poetic.toLowerCase(), contains('wisdom grows'));
      expect(poetic.toLowerCase(), contains('tap to hush'));

      final zen = FocusGamificationEngine.buildCompletionRhyme(
        mode: FocusMode.pomodoro,
        focusedMinutes: 25,
        tag: pomoTag,
        xpEarned: 75,
        rhymeStyle: FocusRhymeStyle.zenChimeOnly,
      );
      expect(zen.toLowerCase(), contains('chimes active'));

      final custom = FocusGamificationEngine.buildCompletionRhyme(
        mode: FocusMode.customOwn,
        focusedMinutes: 60,
        tag: sovereignTag,
        xpEarned: 190,
        rhymeStyle: FocusRhymeStyle.custom,
        customVerse: 'Mountains climbed and clarity earned!',
      );
      expect(custom, contains('Mountains climbed and clarity earned!'));
      expect(custom.toLowerCase(), contains('tap to turn off alarm'));
    });
  });

  group('Preferences, Bidirectional Cloud Sync & Widget Deep Links', () {
    test('HomeWidgetService resolves all orbito:// widget routes accurately', () {
      expect(
        HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://focus?mode=customOwn')),
        '/focus?mode=customOwn',
      );
      expect(
        HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://focus?mode=pomodoro')),
        '/focus?mode=pomodoro',
      );
      expect(
        HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://focus')),
        '/focus',
      );
      expect(
        HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://action/focus')),
        '/focus?mode=pomodoro',
      );
      expect(
        HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://action/clear')),
        '/planner',
      );
      expect(
        HomeWidgetService.resolveWidgetRoute(Uri.parse('orbito://action/voice')),
        '/',
      );
    });

    test('SyncManager.shouldPreferRemote resolves timestamp precedence safely', () {
      final older = {'id': '1', 'updated_at': '2026-12-01T09:00:00Z'};
      final newer = {'id': '1', 'updated_at': '2026-12-01T11:00:00Z'};

      expect(SyncManager.shouldPreferRemote(null, older), isTrue);
      expect(SyncManager.shouldPreferRemote(older, newer), isTrue);
      expect(SyncManager.shouldPreferRemote(newer, older), isFalse);
    });

    test('Preferences & Bidirectional SyncManager push, pull-merge & isolate table errors', () async {
      final tempDir = Directory.systemTemp.createTempSync('orbito_unit_hive_');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => tempDir.path);

      try {
        await sl.reset();
        final storage = LocalStorageService();
        await storage.init();
        await storage.clearAllUserData();
        sl.registerSingleton<LocalStorageService>(storage);

        // Verify AppPreferencesController roundtrip
        final prefs = AppPreferencesController();
        await prefs.setThemeMode(ThemeMode.dark);
        await prefs.setMorningStartupTime(const TimeOfDay(hour: 6, minute: 45));
        await prefs.setEveningShutdownTime(const TimeOfDay(hour: 22, minute: 15));
        await prefs.setFocusQuotas(dailyMinutes: 150, weeklyMinutes: 900);
        await prefs.setRhymeConfiguration(
          style: FocusRhymeStyle.poetic,
          customRhyme: 'Breathe deep.',
          autoStartBreak: true,
        );

        prefs.loadFromStorage();
        expect(prefs.themeMode, ThemeMode.dark);
        expect(prefs.morningStartupTime, const TimeOfDay(hour: 6, minute: 45));
        expect(prefs.eveningShutdownTime, const TimeOfDay(hour: 22, minute: 15));
        expect(prefs.dailyFocusQuotaMinutes, 150);
        expect(prefs.weeklyFocusQuotaMinutes, 900);
        expect(prefs.rhymeStyle, FocusRhymeStyle.poetic);
        expect(prefs.customFocusRhyme, 'Breathe deep.');
        expect(prefs.autoStartBreakOnDismiss, isTrue);

        // Seed 1 pending local habit mutation & 1 newer local task
        await storage.saveHabit('h_local', {
          'id': 'h_local',
          'title': 'Morning Meditation',
          'updated_at': '2026-12-01T08:00:00Z',
        });
        await storage.addToSyncQueue('habit_h_local', {
          'table': 'habits',
          'action': 'upsert',
          'data': {
            'id': 'h_local',
            'title': 'Morning Meditation',
            'updated_at': '2026-12-01T08:00:00Z',
          },
        });
        await storage.saveTask('t_keep_local', {
          'id': 't_keep_local',
          'title': 'Local Newer Edit',
          'planned_date': '2026-12-01',
          'created_at': '2026-12-01T12:00:00Z',
          'updated_at': '2026-12-01T12:00:00Z',
        });

        final pushedTables = <String>[];
        final sync = SyncManager(
          storage: storage,
          supabase: SupabaseService(),
          userIdResolver: () => 'user_123',
          tableUpserter: (table, data) async {
            pushedTables.add(table);
          },
          tableFetcher: (table, userId) async {
            if (table == 'habits') {
              return [
                {
                  'id': 'h_remote',
                  'title': 'Cloud Hydrate',
                  'start_date': '2026-12-01',
                  'updated_at': '2026-12-01T10:00:00Z',
                },
              ];
            }
            if (table == 'tasks') {
              return [
                {
                  'id': 't_keep_local',
                  'title': 'Stale Remote Task',
                  'planned_date': '2026-12-01',
                  'updated_at': '2026-12-01T07:00:00Z',
                },
                {
                  'id': 't_remote_new',
                  'title': 'Pulled Cloud Task',
                  'planned_date': '2026-12-01',
                  'created_at': '2026-12-01T09:00:00Z',
                  'updated_at': '2026-12-01T09:00:00Z',
                },
              ];
            }
            if (table == 'focus_sessions') {
              throw Exception('relation focus_sessions does not exist');
            }
            return [];
          },
        );

        final ok = await sync.synchronize();
        expect(ok, isTrue);
        expect(pushedTables, ['habits']);
        expect(sync.pendingQueueCount, 0);
        expect(sync.lastPushedCount, 1);
        expect(sync.lastPulledCount, 2); // h_remote + t_remote_new
        expect(sync.lastSummary?.warnings.length, 1);

        // Verify merged Hive stores preserved newer local edit & imported cloud items
        final habitIds = storage.getAllHabits().map((e) => e['id']).toSet();
        expect(habitIds, containsAll(['h_local', 'h_remote']));

        final tasks = {for (final t in storage.getAllTasks()) t['id']: t};
        expect(tasks['t_keep_local']?['title'], 'Local Newer Edit');
        expect(tasks['t_remote_new']?['title'], 'Pulled Cloud Task');
      } finally {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });
  });

  group('Production Isolation, Cold-Start Recovery & Jarvis Voice CRUD', () {
    test('JarvisProtocolEngine handles Voice CRUD, Direct Timer, Undo & dynamic user name', () {
      final todayTask = TaskItem(
        id: 't_api',
        title: 'Finish API Security Review',
        plannedDate: '2026-12-01',
        createdAt: DateTime(2026, 12, 1, 9, 0),
      );

      final createTask = JarvisProtocolEngine.processCommand(
        input: 'add task Ship v1 release tomorrow 5pm high priority',
        userName: 'Alex',
        tasks: [todayTask],
        habits: const [],
        completions: const [],
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );
      expect(createTask.actionType, JarvisActionType.createTask);
      expect(createTask.spokenDialogue, contains('Alex'));
      expect(createTask.spokenDialogue.contains('Saumya'), isFalse);

      final completeTask = JarvisProtocolEngine.processCommand(
        input: 'complete task API Security Review',
        userName: 'Alex',
        tasks: [todayTask],
        habits: const [],
        completions: const [],
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );
      expect(completeTask.actionType, JarvisActionType.completeTask);
      expect(completeTask.metadata['taskId'], 't_api');

      final directFocus = JarvisProtocolEngine.processCommand(
        input: 'start 30 minute pomodoro on database indexing',
        userName: 'Alex',
        tasks: const [],
        habits: const [],
        completions: const [],
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );
      expect(directFocus.actionType, JarvisActionType.startFocusDirect);
      expect(directFocus.metadata['mode'], 'pomodoro');
      expect(directFocus.metadata['minutes'], 30);
      expect(directFocus.metadata['taskTitle'], 'database indexing');

      final quickNote = JarvisProtocolEngine.processCommand(
        input: 'note down Always enable strict Postgres RLS policies',
        userName: 'Alex',
        tasks: const [],
        habits: const [],
        completions: const [],
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );
      expect(quickNote.actionType, JarvisActionType.createQuickNote);
      expect(quickNote.metadata['content'], contains('Postgres RLS'));

      final undo = JarvisProtocolEngine.processCommand(
        input: 'undo last action',
        userName: 'Alex',
        tasks: const [],
        habits: const [],
        completions: const [],
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );
      expect(undo.actionType, JarvisActionType.undoLastAction);
    });

    test('Strict multi-account isolation clears Acc 1 data before Acc 2 and reconciles deletes', () async {
      final tempDir = Directory.systemTemp.createTempSync('orbito_iso_hive_');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => tempDir.path);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('com.example.orbito/focus_alarm'), (_) async => true);

      try {
        await sl.reset();
        final storage = LocalStorageService();
        await storage.init();
        await storage.clearAllUserData();
        sl.registerSingleton<LocalStorageService>(storage);

        final supabase = SupabaseService();
        final sync = SyncManager(
          storage: storage,
          supabase: supabase,
        );

        // Simulate Account 1 creating offline tasks/habits
        await sync.ensureAccountIsolation('acc_1');
        await storage.saveTask('acc1_task', {
          'id': 'acc1_task',
          'title': 'Acc 1 Private Task',
          'planned_date': '2026-12-01',
          'created_at': '2026-12-01T08:00:00Z',
        });
        await storage.addToSyncQueue('task_acc1', {
          'table': 'tasks',
          'action': 'upsert',
          'owner_id': 'acc_1',
          'data': {'id': 'acc1_task', 'title': 'Acc 1 Private Task', 'planned_date': '2026-12-01'},
        });
        await AppPreferencesController().setDisplayName('Account One', notifyCloud: false);

        expect(storage.getAllTasks().length, 1);

        // Switching to Account 2 MUST completely wipe Account 1 cached entities & queue
        await sync.ensureAccountIsolation('acc_2');
        expect(storage.getAllTasks(), isEmpty);
        expect(storage.getSyncQueue(), isEmpty);
        expect(AppPreferencesController().displayName, 'Explorer');

        // Verify foreign queue entries + remote delete reconciliation
        final pushed = <String>[];
        await storage.saveTask('deleted_on_phone', {
          'id': 'deleted_on_phone',
          'title': 'Stale Task Deleted on Mobile',
          'planned_date': '2026-12-01',
          'created_at': '2026-12-01T08:00:00Z',
        });
        await storage.setPreference('synced_once_tasks', true);
        await storage.addToSyncQueue('foreign_item', {
          'table': 'tasks',
          'action': 'upsert',
          'owner_id': 'acc_1',
          'data': {'id': 'hack', 'title': 'Should not upload to Acc 2'},
        });

        final syncAcc2 = SyncManager(
          storage: storage,
          supabase: supabase,
          userIdResolver: () => 'acc_2',
          tableUpserter: (table, data) async => pushed.add(data['id'].toString()),
          tableFetcher: (table, userId) async => [], // Server deleted 'deleted_on_phone'
        );

        final ok = await syncAcc2.synchronize();
        expect(ok, isTrue);
        expect(pushed, isEmpty); // Acc 1 queued item NEVER pushed under Acc 2!
        expect(storage.getAllTasks(), isEmpty); // Deleted task reconciled out!
      } finally {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });

    test('FocusSessionController persists & restores expired timer alarm across cold starts', () async {
      final tempDir = Directory.systemTemp.createTempSync('orbito_timer_restore_');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => tempDir.path);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('com.example.orbito/focus_alarm'), (_) async => true);

      try {
        await sl.reset();
        final storage = LocalStorageService();
        await storage.init();
        await storage.clearAllUserData();
        sl.registerSingleton<LocalStorageService>(storage);

        final ctrl = FocusSessionController();
        await FocusAlarmService().dismissAlarm();
        ctrl.abandonSession();

        // Simulate an active running Pomodoro that finished 30s ago while app was closed
        final started = DateTime.now().subtract(const Duration(minutes: 25, seconds: 30));
        final ended = DateTime.now().subtract(const Duration(seconds: 30));
        await storage.setPreference('focus_active_timer', {
          'hasActiveSession': true,
          'isRunning': true,
          'isBreakPhase': false,
          'mode': 'pomodoro',
          'subMode': 'pomodoroCycle',
          'focusCategory': 'Deep Work',
          'taskTitle': 'Cold Start Recovery Test',
          'totalPlannedSeconds': 1500,
          'displaySeconds': 120,
          'accumulatedFocusSeconds': 0,
          'currentRound': 1,
          'totalRounds': 1,
          'pomodoroFocusMinutes': 25,
          'pomodoroBreakMinutes': 5,
          'enableAudioOnFinish': false,
          'sessionStartedAtMs': started.millisecondsSinceEpoch,
          'phaseStartedAtMs': started.millisecondsSinceEpoch,
          'phaseTargetEndAtMs': ended.millisecondsSinceEpoch,
        });

        await ctrl.restoreFromStorage();

        // Expired countdown automatically triggers persistent alarm and clears persisted timer!
        expect(FocusAlarmService().isRinging, isTrue);
        expect(storage.getPreference('focus_active_timer'), isNull);

        await FocusAlarmService().dismissAlarm();
        ctrl.abandonSession();
      } finally {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });

    test('SyncManager flushes parent habits before dependent habit_completions', () async {
      final tempDir = Directory.systemTemp.createTempSync('orbito_fk_order_');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => tempDir.path);

      try {
        await sl.reset();
        final storage = LocalStorageService();
        await storage.init();
        await storage.clearAllUserData();

        // Queue completion alphabetically BEFORE habit to verify dependency sorting
        await storage.addToSyncQueue('aaa_comp_first', {
          'table': 'habit_completions',
          'action': 'upsert',
          'owner_id': 'user_fk',
          'data': {'id': 'c1', 'habit_id': 'h1', 'completion_date': '2026-12-02'},
        });
        await storage.addToSyncQueue('zzz_habit_second', {
          'table': 'habits',
          'action': 'upsert',
          'owner_id': 'user_fk',
          'data': {'id': 'h1', 'title': 'Deep Work'},
        });

        final pushOrder = <String>[];
        final sync = SyncManager(
          storage: storage,
          supabase: SupabaseService(),
          userIdResolver: () => 'user_fk',
          tableUpserter: (table, data) async => pushOrder.add(table),
          tableFetcher: (table, userId) async => [],
        );

        final ok = await sync.synchronize();
        expect(ok, isTrue);
        expect(pushOrder, ['habits', 'habit_completions']);
      } finally {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });

    test('AppPreferencesController.resetProfileForSignOut resets all account preferences', () async {
      final tempDir = Directory.systemTemp.createTempSync('orbito_prefs_reset_');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => tempDir.path);

      try {
        await sl.reset();
        final storage = LocalStorageService();
        await storage.init();
        await storage.clearAllUserData();
        sl.registerSingleton<LocalStorageService>(storage);

        final prefs = AppPreferencesController();
        await prefs.setDisplayName('Account One', notifyCloud: false);
        await prefs.setThemeMode(ThemeMode.dark, notifyCloud: false);
        await prefs.setFocusQuotas(dailyMinutes: 240, weeklyMinutes: 1200, notifyCloud: false);
        await prefs.setRhymeConfiguration(
          style: FocusRhymeStyle.custom,
          customRhyme: 'Private mantra',
          autoStartBreak: true,
          notifyCloud: false,
        );

        await prefs.resetProfileForSignOut();

        expect(prefs.displayName, 'Explorer');
        expect(prefs.hasCompletedOnboarding, isFalse);
        expect(prefs.themeMode, ThemeMode.system);
        expect(prefs.dailyFocusQuotaMinutes, 120);
        expect(prefs.weeklyFocusQuotaMinutes, 600);
        expect(prefs.rhymeStyle, FocusRhymeStyle.executive);
        expect(prefs.customFocusRhyme, isEmpty);
        expect(prefs.autoStartBreakOnDismiss, isFalse);
      } finally {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });
  });

  group('DayPart Division & Focus+Task Period Analytics', () {
    test('DayPart parses named slots and clock hours and updates Habit/Task cleanly', () {
      expect(DayPart.fromTaskDueTime('morning'), DayPart.morning);
      expect(DayPart.fromTaskDueTime('afternoon'), DayPart.afternoon);
      expect(DayPart.fromTaskDueTime('evening'), DayPart.evening);
      expect(DayPart.fromTaskDueTime('night'), DayPart.night);
      expect(DayPart.fromTaskDueTime('08:30'), DayPart.morning);
      expect(DayPart.fromTaskDueTime('14:15'), DayPart.afternoon);
      expect(DayPart.fromTaskDueTime('18:45'), DayPart.evening);
      expect(DayPart.fromTaskDueTime('22:00'), DayPart.night);
      expect(DayPart.fromTaskDueTime('3pm'), DayPart.afternoon);
      expect(DayPart.fromTaskDueTime(null), DayPart.anytime);

      final habit = Habit(
        id: 'h_slot',
        title: 'Stretch',
        startDate: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 1),
      );
      expect(habit.dayPart, DayPart.anytime);
      final eveningHabit = habit.copyWith(dayPart: DayPart.evening);
      expect(eveningHabit.iconName, 'slot_evening');
      expect(eveningHabit.dayPart, DayPart.evening);

      final task = TaskItem(
        id: 't_slot',
        title: 'Write specs',
        plannedDate: '2026-12-03',
        createdAt: DateTime(2026, 12, 3),
      );
      expect(task.dayPart, DayPart.anytime);
      final afternoonTask = task.copyWith(dayPart: DayPart.afternoon);
      expect(afternoonTask.dueTime, 'afternoon');
      expect(afternoonTask.dayPart, DayPart.afternoon);
      final clearedTask = afternoonTask.copyWith(clearDueTime: true);
      expect(clearedTask.dueTime, isNull);
      expect(clearedTask.dayPart, DayPart.anytime);
    });

    test('computePeriodSummary and getMonthlyFocusHeatmap aggregate Focus & Tasks accurately', () {
      final ref = DateTime(2026, 12, 3, 15, 0); // Thursday Dec 3, 2026
      final sessions = [
        FocusSession(
          id: 's1',
          taskTitle: 'Architecture Deep Dive',
          mode: FocusMode.pomodoro,
          subMode: FocusSubMode.pomodoroCycle,
          plannedDurationSeconds: 3000,
          actualDurationSeconds: 3000, // 50m
          focusCategory: 'Deep Work',
          achievedTagId: 'pomodoro_striker',
          achievedTagName: 'Pomodoro Striker',
          xpEarned: 120,
          sessionDate: '2026-12-01',
          startedAt: DateTime(2026, 12, 1, 9, 0),
          completedAt: DateTime(2026, 12, 1, 9, 50),
        ),
        FocusSession(
          id: 's2',
          taskTitle: 'Algorithms Practice',
          mode: FocusMode.customOwn,
          subMode: FocusSubMode.openFlowStopwatch,
          plannedDurationSeconds: 2400,
          actualDurationSeconds: 2400, // 40m
          focusCategory: 'Study',
          achievedTagId: 'iron_will',
          achievedTagName: 'Iron Will',
          xpEarned: 80,
          sessionDate: '2026-12-03',
          startedAt: DateTime(2026, 12, 3, 14, 0),
          completedAt: DateTime(2026, 12, 3, 14, 40),
        ),
        FocusSession(
          id: 's3_other_month',
          taskTitle: 'Reading Sprint',
          mode: FocusMode.customOwn,
          subMode: FocusSubMode.customCountdown,
          plannedDurationSeconds: 1800,
          actualDurationSeconds: 1800, // 30m in Nov
          focusCategory: 'Reading',
          achievedTagId: 'spark_igniter',
          achievedTagName: 'Spark Igniter',
          xpEarned: 60,
          sessionDate: '2026-11-20',
          startedAt: DateTime(2026, 11, 20, 10, 0),
          completedAt: DateTime(2026, 11, 20, 10, 30),
        ),
      ];

      final tasks = [
        TaskItem(
          id: 't1',
          title: 'Done Task 1',
          plannedDate: '2026-12-01',
          status: TaskStatus.completed,
          createdAt: DateTime(2026, 12, 1),
        ),
        TaskItem(
          id: 't2',
          title: 'Done Task 2',
          plannedDate: '2026-12-03',
          status: TaskStatus.completed,
          createdAt: DateTime(2026, 12, 3),
        ),
        TaskItem(
          id: 't3',
          title: 'Pending Task',
          plannedDate: '2026-12-03',
          status: TaskStatus.notStarted,
          createdAt: DateTime(2026, 12, 3),
        ),
      ];

      final weekSummary = FocusAnalyticsEngine.computePeriodSummary(
        sessions: sessions,
        tasks: tasks,
        isWeekly: true,
        referenceDate: ref,
      );

      expect(weekSummary.totalFocusMinutes, 90);
      expect(weekSummary.sessionCount, 2);
      expect(weekSummary.totalXp, 200);
      expect(weekSummary.activeFocusDays, 2);
      expect(weekSummary.topCategory, 'Deep Work');
      expect(weekSummary.peakDay, DateTime(2026, 12, 1));
      expect(weekSummary.tasksPlanned, 3);
      expect(weekSummary.tasksCompleted, 2);

      final prevMonthSummary = FocusAnalyticsEngine.computePeriodSummary(
        sessions: sessions,
        tasks: tasks,
        isWeekly: false,
        periodOffset: -1,
        referenceDate: ref,
      );
      expect(prevMonthSummary.totalFocusMinutes, 30);
      expect(prevMonthSummary.topCategory, 'Reading');

      final decHeatmap = FocusAnalyticsEngine.getMonthlyFocusHeatmap(
        sessions: sessions,
        tasks: tasks,
        year: 2026,
        month: 12,
      );
      expect(decHeatmap.length, 31);
      expect(decHeatmap[0].focusMinutes, 50); // Dec 1
      expect(decHeatmap[0].tasksCompleted, 1);
      expect(decHeatmap[2].focusMinutes, 40); // Dec 3
      expect(decHeatmap[2].tasksPlanned, 2);
      expect(decHeatmap[2].tasksCompleted, 1);
    });

    test('VoiceBriefingGenerator summarizes Morning, Afternoon, and Evening task blocks', () {
      final now = DateTime(2026, 12, 4, 8, 30);
      final script = VoiceBriefingGenerator.generateMorningBriefing(
        userName: 'Saumya',
        date: now,
        todayTasks: [
          TaskItem(
            id: 'tb1',
            title: 'Deep Code',
            plannedDate: '2026-12-04',
            dueTime: 'morning',
            createdAt: now,
          ),
          TaskItem(
            id: 'tb2',
            title: 'Sprint Sync',
            plannedDate: '2026-12-04',
            dueTime: '14:30',
            createdAt: now,
          ),
          TaskItem(
            id: 'tb3',
            title: 'Evening Read',
            plannedDate: '2026-12-04',
            dueTime: 'evening',
            createdAt: now,
          ),
        ],
        scheduledHabits: const [],
        todayCompletions: const [],
      );

      expect(script.fullSpeechText, contains('1 in the Morning'));
      expect(script.fullSpeechText, contains('1 in the Afternoon'));
      expect(script.fullSpeechText, contains('1 in the Evening'));
      expect(script.bulletPoints.any((b) => b.contains('Morning Block: Deep Code')), isTrue);
    });
  });
}
