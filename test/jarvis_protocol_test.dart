import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/assistant/domain/services/jarvis_protocol_engine.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  final now = DateTime(2026, 11, 28);

  group('Jarvis Protocol Engine - Telemetry & Readiness', () {
    test('computes calibrated readiness index with telemetry cards', () {
      final tasks = [
        TaskItem(
          id: 't1',
          title: 'Learn Kubernetes Deployment',
          plannedDate: '2026-11-28',
          isTopPriority: true,
          estimatedDurationMinutes: 90,
          createdAt: now,
        ),
        TaskItem(
          id: 't2',
          title: 'Refactor Auth Bloc',
          plannedDate: '2026-11-28',
          isTopPriority: true,
          estimatedDurationMinutes: 60,
          createdAt: now,
        ),
      ];

      final habits = [
        Habit(
          id: 'h1',
          title: 'Morning Yoga',
          startDate: now,
          frequencyType: FrequencyType.daily,
          createdAt: now,
        ),
      ];

      final completions = [
        HabitCompletion(
          id: 'c1',
          habitId: 'h1',
          completionDate: '2026-11-28',
          completedAt: now,
        ),
      ];

      final report = JarvisProtocolEngine.computeReadinessIndex(
        userName: 'Saumya',
        todayTasks: tasks,
        scheduledHabits: habits,
        todayCompletions: completions,
        isMorningDone: true,
        isEveningDone: false,
        capacityHours: 4.5,
      );

      expect(report.overallScore >= 80, isTrue);
      expect(report.statusGrade, 'OPTIMAL');
      expect(report.workloadHours, 2.5);
      expect(report.spokenTelemetry.contains('Systems online, Saumya'), isTrue);
      expect(report.telemetryCards.length, 4);
    });
  });

  group('Jarvis Protocol Engine - Collision Detection & Friction Interceptor', () {
    test('proactively deflects when 4th top priority is proposed to prevent dilution', () {
      final tasks = [
        TaskItem(id: 't1', title: 'Task 1', plannedDate: '2026-11-28', isTopPriority: true, createdAt: now),
        TaskItem(id: 't2', title: 'Task 2', plannedDate: '2026-11-28', isTopPriority: true, createdAt: now),
        TaskItem(id: 't3', title: 'Task 3', plannedDate: '2026-11-28', isTopPriority: true, createdAt: now),
      ];

      final collision = JarvisProtocolEngine.checkWorkloadCollision(
        currentTasks: tasks,
        additionalMinutes: 60,
        isProposedTopPriority: true,
      );

      expect(collision.hasCollision, isTrue);
      expect(collision.collisionType, 'PRIORITY_CAP_REACHED');
      expect(collision.spokenAdvice.contains('capped at three anchors'), isTrue);
    });

    test('issues collision warning when planned workload exceeds 135% of capacity', () {
      final tasks = [
        TaskItem(id: 't1', title: 'Task 1', plannedDate: '2026-11-28', estimatedDurationMinutes: 300, createdAt: now), // 5h
      ];

      final collision = JarvisProtocolEngine.checkWorkloadCollision(
        currentTasks: tasks,
        additionalMinutes: 120, // +2h -> 7h total > 4.5 * 1.35 = 6.075h
        isProposedTopPriority: false,
        capacityHours: 4.5,
      );

      expect(collision.hasCollision, isTrue);
      expect(collision.collisionType, 'CAPACITY_EXCEEDED');
      expect(collision.spokenAdvice.contains('Collision warning'), isTrue);
    });

    test('approves clean flight path when workload and priorities are within limits', () {
      final collision = JarvisProtocolEngine.checkWorkloadCollision(
        currentTasks: const [],
        additionalMinutes: 90,
        isProposedTopPriority: true,
        capacityHours: 4.5,
      );

      expect(collision.hasCollision, isFalse);
      expect(collision.spokenAdvice.contains('Flight path clear'), isTrue);
    });
  });

  group('Jarvis Protocol Engine - Autonomous Sweep (Clear the Decks)', () {
    test('relegates non-critical backlog to tomorrow while preserving top priorities', () {
      final tasks = [
        TaskItem(id: 't1', title: 'Top Priority 1', plannedDate: '2026-11-28', isTopPriority: true, createdAt: now),
        TaskItem(id: 't2', title: 'Top Priority 2', plannedDate: '2026-11-28', isTopPriority: true, createdAt: now),
        TaskItem(id: 't3', title: 'Low Priority Clean Desk', plannedDate: '2026-11-28', isTopPriority: false, priority: Priority.low, createdAt: now),
        TaskItem(id: 't4', title: 'Read Documentation', plannedDate: '2026-11-28', isTopPriority: false, priority: Priority.medium, createdAt: now),
      ];

      final sweep = JarvisProtocolEngine.executeClearTheDecks(tasks: tasks);

      expect(sweep.tasksRescheduledToTomorrow, 2);
      expect(sweep.topPrioritiesPreserved, 2);
      expect(sweep.spokenSummary.contains('Protocol: Clear the Decks'), isTrue);
    });
  });

  group('Jarvis Protocol Engine - Second Brain Knowledge Recall', () {
    test('retrieves relevant notes and extracts executive voice snippet', () {
      final notes = [
        Note(
          id: 'n1',
          title: 'Redis Cluster Architecture',
          content: '# Redis Cluster\nRequires minimum of 3 master nodes and gossip protocol on port 16379 for high availability.',
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final recall = JarvisProtocolEngine.querySecondBrain(
        query: 'Jarvis, what did I note down about Redis?',
        notes: notes,
      );

      expect(recall.found, isTrue);
      expect(recall.noteTitle, 'Redis Cluster Architecture');
      expect(recall.spokenRecall.contains('minimum of 3 master nodes'), isTrue);
    });
  });

  group('Jarvis Protocol Engine - Conversational Habit Check-in', () {
    test('logs habit and computes distance to all-time streak record', () {
      final habits = [
        Habit(id: 'h1', title: 'Morning Meditation', startDate: now, frequencyType: FrequencyType.daily, createdAt: now),
      ];
      final streaks = {'h1': 14};

      final res = JarvisProtocolEngine.processHabitVoiceLog(
        transcript: 'I finished Morning Meditation',
        habits: habits,
        streaks: streaks,
        recordHistoricalStreak: 21,
      );

      expect(res.success, isTrue);
      expect(res.currentStreak, 15);
      expect(res.spokenFeedback.contains('6 days away from matching your historical record of 21'), isTrue);
    });
  });

  group('Jarvis Protocol Engine - Unified Command Dispatcher', () {
    test('correctly dispatches readiness command', () {
      final resp = JarvisProtocolEngine.processCommand(
        input: 'Jarvis, what is my telemetry status?',
        userName: 'Saumya',
        tasks: const [],
        habits: const [],
        completions: const [],
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );

      expect(resp.actionType, JarvisActionType.telemetryReport);
      expect(resp.spokenDialogue.contains('Systems online'), isTrue);
    });

    test('correctly dispatches focus protocol command', () {
      final tasks = [
        TaskItem(id: 't1', title: 'Deploy Microservices', plannedDate: '2026-11-28', isTopPriority: true, createdAt: now),
      ];

      final resp = JarvisProtocolEngine.processCommand(
        input: 'Jarvis, initiate focus protocol on Deploy Microservices',
        userName: 'Saumya',
        tasks: tasks,
        habits: const [],
        completions: const [],
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );

      expect(resp.actionType, JarvisActionType.initiateFocus);
      expect(resp.spokenDialogue.contains('Focus protocol activated for "Deploy Microservices"'), isTrue);
    });

    test('correctly dispatches evening debrief and tomorrow staging command', () {
      final tasks = [
        TaskItem(id: 't1', title: 'Finish Architecture', plannedDate: '2026-11-28', status: TaskStatus.completed, isTopPriority: true, createdAt: now),
        TaskItem(id: 't2', title: 'Minor Style Fixes', plannedDate: '2026-11-28', status: TaskStatus.notStarted, priority: Priority.low, createdAt: now),
      ];
      final habits = [
        Habit(id: 'h1', title: 'Meditation', startDate: now, frequencyType: FrequencyType.daily, createdAt: now),
      ];
      final completions = [
        HabitCompletion(id: 'c1', habitId: 'h1', completionDate: '2026-11-28', completedAt: now),
      ];

      final resp = JarvisProtocolEngine.processCommand(
        input: 'Jarvis, wrap up the day and stage tomorrow',
        userName: 'Saumya',
        tasks: tasks,
        habits: habits,
        completions: completions,
        notes: const [],
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );

      expect(resp.actionType, JarvisActionType.eveningDebriefAndStaging);
      expect(resp.spokenDialogue.contains('Evening debrief initialized for Saumya'), isTrue);
      expect(resp.spokenDialogue.contains('1 objectives secured today'), isTrue);
      expect(resp.spokenDialogue.contains('Tomorrow\'s top 3 focus anchors are staged'), isTrue);
      expect(resp.metadata['swept'], 1);
    });

    test('correctly dispatches Second Brain cross-entity synthesis ("Connect the Dots")', () {
      final notes = [
        Note(
          id: 'n1',
          title: 'Redis Caching Strategy',
          content: 'Redis memory buffers reduce query latencies by 80%.',
          tags: ['backend', 'infrastructure'],
          createdAt: now,
          updatedAt: now,
        ),
      ];
      final goals = [
        Goal(
          id: 'g1',
          title: 'Infrastructure Scaling',
          targetDate: DateTime(2026, 12, 31),
          timeframe: GoalTimeframe.monthly,
          progressPercentage: 65,
          createdAt: now,
          updatedAt: now,
        ),
      ];
      final tasks = [
        TaskItem(
          id: 't1',
          title: 'Benchmark Redis write latency',
          plannedDate: '2026-11-28',
          createdAt: now,
        ),
      ];

      final resp = JarvisProtocolEngine.processCommand(
        input: 'Jarvis, connect what I noted about Redis with my goals',
        userName: 'Saumya',
        tasks: tasks,
        habits: const [],
        completions: const [],
        notes: notes,
        goals: goals,
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );

      expect(resp.actionType, JarvisActionType.crossEntitySynthesis);
      expect(resp.spokenDialogue.contains('Cross-referencing intelligence on "redis"'), isTrue);
      expect(resp.spokenDialogue.contains('Redis Caching Strategy'), isTrue);
      expect(resp.spokenDialogue.contains('Infrastructure Scaling'), isTrue);
      expect(resp.metadata['found'], isTrue);
    });

    test('recommends specific non-priority task to defer on flight collision', () {
      final tasks = [
        TaskItem(id: 't1', title: 'Top Priority Deep Work', plannedDate: '2026-11-28', isTopPriority: true, estimatedDurationMinutes: 180, createdAt: now),
        TaskItem(id: 't2', title: 'Long Documentation Review', plannedDate: '2026-11-28', isTopPriority: false, priority: Priority.medium, estimatedDurationMinutes: 120, createdAt: now),
        TaskItem(id: 't3', title: 'Short Quick Fix', plannedDate: '2026-11-28', isTopPriority: false, priority: Priority.low, estimatedDurationMinutes: 30, createdAt: now),
      ];

      // Current workload is 330 mins (5.5h) + 60 min new task = 6.5h > 4.5h * 1.35 (6.075h)
      final collision = JarvisProtocolEngine.checkWorkloadCollision(
        currentTasks: tasks,
        additionalMinutes: 60,
        isProposedTopPriority: false,
        capacityHours: 4.5,
      );

      expect(collision.hasCollision, isTrue);
      expect(collision.collisionType, 'CAPACITY_EXCEEDED');
      expect(collision.taskToDeferTitle, 'Long Documentation Review');
      expect(collision.spokenAdvice.contains('Suggest deferring "Long Documentation Review"'), isTrue);
    });

    test('habit voice logging triggers intelligent habit stacking suggestion', () {
      final habits = [
        Habit(id: 'h1', title: 'Morning Meditation', startDate: now, frequencyType: FrequencyType.daily, createdAt: now),
        Habit(id: 'h2', title: 'Deep Reading', startDate: now, frequencyType: FrequencyType.daily, createdAt: now),
        Habit(id: 'h3', title: 'Afternoon Workout', startDate: now, frequencyType: FrequencyType.daily, createdAt: now),
      ];

      final res = JarvisProtocolEngine.processHabitVoiceLog(
        transcript: 'Finished morning meditation',
        habits: habits,
        streaks: {'h1': 14},
        todayCompletions: const [],
      );

      expect(res.success, isTrue);
      expect(res.currentStreak, 15);
      expect(res.stackedHabitSuggestion, 'Deep Reading');
      expect(res.spokenFeedback.contains('Habit Stack triggered: Next recommended anchor is "Deep Reading"'), isTrue);
    });

    test('auditCognitiveDebt calculates psychic debt hours and flags heaviest resistance task', () {
      final tasks = [
        TaskItem(id: 't1', title: 'Legacy Billing Migration', plannedDate: '2026-11-28', postponedCount: 5, estimatedDurationMinutes: 120, createdAt: now),
        TaskItem(id: 't2', title: 'Update Kubernetes Manifests', plannedDate: '2026-11-28', postponedCount: 3, estimatedDurationMinutes: 60, createdAt: now),
        TaskItem(id: 't3', title: 'Normal Active Task', plannedDate: '2026-11-28', postponedCount: 1, estimatedDurationMinutes: 45, createdAt: now),
      ];

      final audit = JarvisProtocolEngine.auditCognitiveDebt(
        userName: 'Saumya',
        tasks: tasks,
        shouldPurge: false,
      );

      expect(audit.ghostTaskCount, 2);
      expect(audit.totalDebtHours, 3.0);
      expect(audit.oldestGhostTaskTitle, 'Legacy Billing Migration');
      expect(audit.highestPostponedCount, 5);
      expect(audit.spokenAudit.contains('3.0 hours of unacknowledged psychic drag across 2 ghost tasks'), isTrue);
      expect(audit.spokenAudit.contains('Legacy Billing Migration'), isTrue);
    });

    test('auditCognitiveDebt purge mode returns clean purge feedback', () {
      final tasks = [
        TaskItem(id: 't1', title: 'Legacy Billing Migration', plannedDate: '2026-11-28', postponedCount: 5, estimatedDurationMinutes: 120, createdAt: now),
      ];

      final audit = JarvisProtocolEngine.auditCognitiveDebt(
        userName: 'Saumya',
        tasks: tasks,
        shouldPurge: true,
      );

      expect(audit.isPurged, isTrue);
      expect(audit.spokenAudit.contains('Cognitive debt purge protocol executed'), isTrue);
      expect(audit.spokenAudit.contains('Relegated 1 ghost tasks'), isTrue);
    });

    test('resurfaceVaultIdea matches archived idea with active goals and pitches promotion', () {
      final pastDate = DateTime(2026, 11, 10);
      final notes = [
        Note(
          id: 'n1',
          title: 'Cache Invalidation Strategies',
          content: 'Event-driven invalidation guarantees sub-second consistency across regional nodes.',
          tags: ['idea', 'incubator', 'infrastructure'],
          createdAt: pastDate,
          updatedAt: pastDate,
        ),
      ];
      final goals = [
        Goal(
          id: 'g1',
          title: 'Infrastructure Scaling',
          targetDate: DateTime(2026, 12, 31),
          timeframe: GoalTimeframe.monthly,
          progressPercentage: 65,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final resurface = JarvisProtocolEngine.resurfaceVaultIdea(
        userName: 'Saumya',
        notes: notes,
        activeGoals: goals,
        referenceTime: now,
      );

      expect(resurface.found, isTrue);
      expect(resurface.ideaTitle, 'Cache Invalidation Strategies');
      expect(resurface.alignedGoalTitle, 'Infrastructure Scaling');
      expect(resurface.daysInVault, 18);
      expect(resurface.spokenPitch.contains('18 days ago you banked a concept titled "Cache Invalidation Strategies"'), isTrue);
      expect(resurface.spokenPitch.contains('Infrastructure Scaling'), isTrue);
    });

    test('correctly dispatches cognitive debt audit and vault resurfacer commands', () {
      final tasks = [
        TaskItem(id: 't1', title: 'Lingering Task', plannedDate: '2026-11-28', postponedCount: 4, estimatedDurationMinutes: 90, createdAt: now),
      ];
      final notes = [
        Note(
          id: 'n1',
          title: 'Neural Audio Engine',
          content: 'Low-latency streaming audio for desktop agents.',
          tags: ['vault', 'concept'],
          createdAt: DateTime(2026, 11, 14),
          updatedAt: DateTime(2026, 11, 14),
        ),
      ];

      // Dispatch audit
      final respAudit = JarvisProtocolEngine.processCommand(
        input: 'Jarvis, audit my cognitive debt',
        userName: 'Saumya',
        tasks: tasks,
        habits: const [],
        completions: const [],
        notes: notes,
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );
      expect(respAudit.actionType, JarvisActionType.cognitiveDebtAudit);
      expect(respAudit.metadata['isPurged'], isFalse);

      // Dispatch purge
      final respPurge = JarvisProtocolEngine.processCommand(
        input: 'Jarvis, purge cognitive debt',
        userName: 'Saumya',
        tasks: tasks,
        habits: const [],
        completions: const [],
        notes: notes,
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
      );
      expect(respPurge.actionType, JarvisActionType.cognitiveDebtAudit);
      expect(respPurge.metadata['isPurged'], isTrue);

      // Dispatch vault resurfacer
      final respVault = JarvisProtocolEngine.processCommand(
        input: 'Jarvis, resurface an idea from the vault',
        userName: 'Saumya',
        tasks: tasks,
        habits: const [],
        completions: const [],
        notes: notes,
        streaks: const {},
        isMorningDone: true,
        isEveningDone: false,
        referenceTime: now,
      );
      expect(respVault.actionType, JarvisActionType.incubatorVaultResurfacer);
      expect(respVault.spokenDialogue.contains('Idea incubator radar online'), isTrue);
      expect(respVault.metadata['found'], isTrue);
    });
  });
}
