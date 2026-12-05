import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/assistant/domain/models/ghost_task.dart';
import 'package:orbito/features/assistant/domain/services/executive_dossier_service.dart';
import 'package:orbito/features/assistant/domain/services/jarvis_protocol_engine.dart';
import 'package:orbito/features/assistant/domain/services/next_best_action_engine.dart';
import 'package:orbito/features/assistant/domain/services/smart_url_metadata_service.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/models/goal_milestone.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  group('SmartUrlMetadataService Tests', () {
    test('Analyzes GitHub repository URL', () {
      final res = SmartUrlMetadataService.analyzeUrl('https://github.com/flutter/flutter');
      expect(res.cleanTitle, contains('GitHub: flutter/flutter'));
      expect(res.estimatedReadingMinutes, equals(4));
      expect(res.readingTimeLabel, equals('4-min read'));
      expect(res.derivedTags, containsAll(['reading_list', 'development', 'code']));
      expect(res.domain, equals('github.com'));
    });

    test('Analyzes GitHub issue URL', () {
      final res = SmartUrlMetadataService.analyzeUrl('https://github.com/flutter/flutter/issues/12345');
      expect(res.cleanTitle, contains('GitHub Issue #12345 (flutter/flutter)'));
      expect(res.derivedTags, contains('development'));
    });

    test('Analyzes ArXiv research paper URL', () {
      final res = SmartUrlMetadataService.analyzeUrl('https://arxiv.org/abs/2401.09999');
      expect(res.cleanTitle, contains('ArXiv Research Paper: 2401.09999'));
      expect(res.estimatedReadingMinutes, equals(15));
      expect(res.derivedTags, containsAll(['research', 'paper', 'academic']));
    });

    test('Analyzes Kubernetes and Flutter documentation URLs', () {
      final k8s = SmartUrlMetadataService.analyzeUrl('https://kubernetes.io/docs/concepts/services-networking/ingress/');
      expect(k8s.cleanTitle, contains('Ingress'));
      expect(k8s.derivedTags, containsAll(['devops', 'infrastructure', 'docs']));

      final flt = SmartUrlMetadataService.analyzeUrl('https://flutter.dev/docs/development/ui/widgets');
      expect(flt.cleanTitle, contains('Flutter Guide: Widgets'));
      expect(flt.derivedTags, containsAll(['flutter', 'dart', 'mobile']));
    });

    test('Analyzes Medium article URL', () {
      final article = SmartUrlMetadataService.analyzeUrl('https://medium.com/@dev/building-agentic-ai-architectures');
      expect(article.cleanTitle, contains('Building Agentic Ai Architectures'));
      expect(article.derivedTags, containsAll(['article', 'thought_leadership']));
    });
  });

  group('ExecutiveDossierService Tests', () {
    final testNote = Note(
      id: 'note-1',
      title: 'Kubernetes Ingress Architectures',
      content: '# Architecture Overview\nIngress-NGINX routes multi-tenant microservices to local cluster pods.\nConfigure TLS certificates via Cert-Manager.',
      tags: ['devops', 'k8s'],
      connectedTaskIds: ['task-101'],
      connectedGoalIds: [],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final testGoal = Goal(
      id: 'goal-g1',
      title: 'DevOps Cloud Modernization',
      timeframe: GoalTimeframe.weekly,
      targetDate: DateTime(2026, 12, 5),
      milestones: [
        GoalMilestone(id: 'm1', goalId: 'goal-g1', title: 'Deploy Ingress Controller', isCompleted: false),
        GoalMilestone(id: 'm2', goalId: 'goal-g1', title: 'Automate TLS Rotation', isCompleted: false),
      ],
      progressPercentage: 35,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    test('Compiles comprehensive 3-bullet dossier with subtasks, note snippet, and goal milestone', () {
      final task = TaskItem(
        id: 'task-101',
        title: 'Configure Ingress NGINX Controller',
        plannedDate: '2026-11-28',
        estimatedDurationMinutes: 45,
        priority: Priority.high,
        status: TaskStatus.notStarted,
        connectedGoalId: 'goal-g1',
        subtasks: [
          TaskSubtask(id: 's1', title: 'Apply Helm chart', isCompleted: true),
          TaskSubtask(id: 's2', title: 'Configure NodePort & ClusterIP', isCompleted: false),
          TaskSubtask(id: 's3', title: 'Verify health checks', isCompleted: false),
        ],
        createdAt: DateTime.now(),
      );

      final dossier = ExecutiveDossierService.compileDossier(
        task: task,
        allNotes: [testNote],
        allGoals: [testGoal],
      );

      expect(dossier.taskId, equals('task-101'));
      expect(dossier.totalSubtasks, equals(3));
      expect(dossier.completedSubtasks, equals(1));
      expect(dossier.nextSubtaskTitle, equals('Configure NodePort & ClusterIP'));

      // Progress bullet
      expect(dossier.progressBullet, contains('Completed 1 of 3 subtasks'));
      expect(dossier.progressBullet, contains('Configure NodePort & ClusterIP'));

      // Second Brain bullet
      expect(dossier.secondBrainBullet, contains('Kubernetes Ingress Architectures'));
      expect(dossier.secondBrainBullet, contains('Ingress-NGINX routes multi-tenant microservices'));

      // Strategic Goal bullet
      expect(dossier.strategicAlignmentBullet, contains('DevOps Cloud Modernization'));
      expect(dossier.strategicAlignmentBullet, contains('Deploy Ingress Controller'));

      // Spoken briefing
      expect(dossier.spokenBriefing, contains('Configure Ingress NGINX Controller'));
      expect(dossier.spokenBriefing, contains('Zero ramp-up friction'));
    });
  });

  group('GhostTaskDetector & Procrastination Interceptor Tests', () {
    final tasks = [
      TaskItem(
        id: 't1',
        title: 'Rewrite legacy billing microservice',
        plannedDate: '2026-11-28',
        estimatedDurationMinutes: 180,
        postponedCount: 4,
        status: TaskStatus.notStarted,
        priority: Priority.high,
        createdAt: DateTime.now(),
      ),
      TaskItem(
        id: 't2',
        title: 'Clean desk cables',
        plannedDate: '2026-11-28',
        estimatedDurationMinutes: 20,
        postponedCount: 3,
        status: TaskStatus.notStarted,
        priority: Priority.low,
        createdAt: DateTime.now(),
      ),
      TaskItem(
        id: 't3',
        title: 'Review pull request #42',
        plannedDate: '2026-11-28',
        estimatedDurationMinutes: 25,
        postponedCount: 1, // Below threshold
        status: TaskStatus.notStarted,
        priority: Priority.medium,
        createdAt: DateTime.now(),
      ),
      TaskItem(
        id: 't4',
        title: 'Old archived item',
        plannedDate: '2026-11-27',
        estimatedDurationMinutes: 30,
        postponedCount: 5,
        status: TaskStatus.completed, // Already completed
        createdAt: DateTime.now(),
      ),
    ];

    test('Detects only incomplete tasks postponed >= 3 times', () {
      final ghosts = GhostTaskDetector.detectGhostTasks(tasks);
      expect(ghosts.length, equals(2));
      expect(ghosts.first.originalTask.id, equals('t1')); // 4 postpones first
      expect(ghosts[1].originalTask.id, equals('t2')); // 3 postpones second

      // Diagnosis check
      expect(ghosts.first.frictionDiagnosis, contains('High duration (180m) creates psychological resistance'));
      expect(ghosts[1].frictionDiagnosis, contains('Candidates for Someday backlog'));
    });

    test('Slices ghost task into a 10m micro-starter', () {
      final ghosts = GhostTaskDetector.detectGhostTasks(tasks);
      final microStarter = ghosts.first.createMicroStarter();

      expect(microStarter.title, equals('10m Starter: Rewrite legacy billing microservice'));
      expect(microStarter.estimatedDurationMinutes, equals(10));
      expect(microStarter.postponedCount, equals(0));
      expect(microStarter.description, contains('Micro-starter to break procrastination inertia'));
    });

    test('Relegates ghost task to Someday backlog', () {
      final ghosts = GhostTaskDetector.detectGhostTasks(tasks);
      final relegated = ghosts[1].relegateToSomeday('2026-12-12');

      expect(relegated.plannedDate, equals('2026-12-12'));
      expect(relegated.isTopPriority, isFalse);
      expect(relegated.priority, equals(Priority.low));
      expect(relegated.postponedCount, equals(0));
    });
  });

  group('NextBestActionEngine Tests', () {
    final tasks = [
      TaskItem(
        id: 'task-regular',
        title: 'Inbox cleanup',
        plannedDate: '2026-11-28',
        estimatedDurationMinutes: 15,
        status: TaskStatus.notStarted,
        priority: Priority.low,
        createdAt: DateTime.now(),
      ),
      TaskItem(
        id: 'task-strategic',
        title: 'Core Engine Refactor',
        plannedDate: '2026-11-28',
        estimatedDurationMinutes: 45,
        status: TaskStatus.notStarted,
        priority: Priority.urgent,
        isTopPriority: true,
        connectedGoalId: 'goal-g1',
        createdAt: DateTime.now(),
      ),
      TaskItem(
        id: 'task-done',
        title: 'Morning stretch',
        plannedDate: '2026-11-28',
        estimatedDurationMinutes: 10,
        status: TaskStatus.completed,
        createdAt: DateTime.now(),
      ),
    ];

    test('Computes Next Best Action based on priority and strategic goal bonus', () {
      final recommendation = NextBestActionEngine.computeNextBestAction(
        todayTasks: tasks,
        currentAvailableWindowMinutes: 50,
        currentHour: 10,
      );

      expect(recommendation, isNotNull);
      expect(recommendation!.recommendedTask.id, equals('task-strategic'));
      expect(recommendation.headline, equals('Core Engine Refactor'));
      expect(recommendation.impactBadge, equals('HIGHEST STRATEGIC LEVERAGE'));
      expect(recommendation.targetSprintMinutes, equals(45));
    });

    test('Recommends quick momentum win when short task fits open window in the afternoon', () {
      final quickTasks = [
        TaskItem(
          id: 'task-quick',
          title: 'Review pull request',
          plannedDate: '2026-11-28',
          estimatedDurationMinutes: 20,
          status: TaskStatus.notStarted,
          priority: Priority.medium,
          createdAt: DateTime.now(),
        ),
      ];

      final rec = NextBestActionEngine.computeNextBestAction(
        todayTasks: quickTasks,
        currentAvailableWindowMinutes: 25,
        currentHour: 15,
      );

      expect(rec, isNotNull);
      expect(rec!.impactBadge, equals('QUICK MOMENTUM WIN'));
      expect(rec.targetSprintMinutes, equals(20));
    });

    test('Returns null when no pending tasks remain', () {
      final completedOnly = [
        TaskItem(
          id: 'done-1',
          title: 'All done',
          plannedDate: '2026-11-28',
          estimatedDurationMinutes: 30,
          status: TaskStatus.completed,
          createdAt: DateTime.now(),
        ),
      ];

      final rec = NextBestActionEngine.computeNextBestAction(todayTasks: completedOnly);
      expect(rec, isNull);
    });
  });

  group('Jarvis Schedule & Life Telemetry Awareness Tests', () {
    final tasks = [
      TaskItem(
        id: 'j-t1',
        title: 'Design API Gateway',
        plannedDate: '2026-11-28',
        estimatedDurationMinutes: 60,
        status: TaskStatus.notStarted,
        priority: Priority.high,
        isTopPriority: true,
        createdAt: DateTime.now(),
      ),
      TaskItem(
        id: 'j-t2',
        title: 'Database indexing migration',
        plannedDate: '2026-11-28',
        estimatedDurationMinutes: 30,
        status: TaskStatus.notStarted,
        priority: Priority.urgent,
        createdAt: DateTime.now(),
      ),
      TaskItem(
        id: 'j-t3',
        title: 'Team standup',
        plannedDate: '2026-11-28',
        estimatedDurationMinutes: 15,
        status: TaskStatus.completed,
        priority: Priority.medium,
        createdAt: DateTime.now(),
      ),
    ];

    final habits = [
      Habit(
        id: 'h-meditation',
        title: 'Morning Meditation',
        startDate: DateTime.now(),
        createdAt: DateTime.now(),
      ),
      Habit(
        id: 'h-reading',
        title: 'Technical Reading',
        startDate: DateTime.now(),
        createdAt: DateTime.now(),
      ),
    ];

    final completions = [
      HabitCompletion(
        id: 'c1',
        habitId: 'h-meditation',
        completionDate: '2026-11-28',
        completedAt: DateTime.now(),
      ),
    ];

    final goals = [
      Goal(
        id: 'g-weekly-1',
        title: 'Ship Mobile Beta',
        timeframe: GoalTimeframe.weekly,
        targetDate: DateTime(2026, 11, 30),
        progressPercentage: 65,
        milestones: [
          GoalMilestone(id: 'm-w1', goalId: 'g-weekly-1', title: 'Internal testing passes', isCompleted: true),
          GoalMilestone(id: 'm-w2', goalId: 'g-weekly-1', title: 'Submit TestFlight build', isCompleted: false),
        ],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      Goal(
        id: 'g-monthly-1',
        title: 'Reach 1,000 Active Users',
        timeframe: GoalTimeframe.monthly,
        targetDate: DateTime(2026, 12, 31),
        progressPercentage: 40,
        milestones: [
          GoalMilestone(id: 'm-m1', goalId: 'g-monthly-1', title: 'Launch marketing sprint', isCompleted: false),
        ],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    ];

    test('queryRemainingWork details pending tasks and unlogged habits', () {
      final summary = JarvisProtocolEngine.queryRemainingWork(
        userName: 'Saumya',
        tasks: tasks,
        habits: habits,
        completions: completions,
      );

      expect(summary, contains('2 pending tasks totaling 1.5 hours'));
      expect(summary, contains('Design API Gateway'));
      expect(summary, contains('Database indexing migration'));
      expect(summary, contains('1 habits remain unlogged: Technical Reading'));
    });

    test('queryGoalsStatus reports weekly and monthly goal milestones', () {
      final report = JarvisProtocolEngine.queryGoalsStatus(
        userName: 'Saumya',
        allGoals: goals,
      );

      expect(report, contains('Ship Mobile Beta (65% progress, next milestone: "Submit TestFlight build")'));
      expect(report, contains('Reach 1,000 Active Users targeted for Dec 31 at 40% completion'));
    });

    test('predictDayCompletionTime accurately projects finishing timestamp', () {
      final now = DateTime(2026, 11, 28, 14, 0); // 2:00 PM
      final prediction = JarvisProtocolEngine.predictDayCompletionTime(
        userName: 'Saumya',
        tasks: tasks,
        referenceTime: now,
      );

      // Remaining tasks: 60m + 30m = 90m (1.5 hrs). From 14:00 -> 15:30 (3:30 PM).
      expect(prediction, contains('1.5 hours of remaining work'));
      expect(prediction, contains('3:30 PM'));
    });

    test('processCommand dispatches remaining schedule question', () {
      final res = JarvisProtocolEngine.processCommand(
        input: 'What am I remaining with today?',
        userName: 'Saumya',
        tasks: tasks,
        habits: habits,
        completions: completions,
        notes: [],
        goals: goals,
        streaks: {},
        isMorningDone: true,
        isEveningDone: false,
      );

      expect(res.actionType, equals(JarvisActionType.remainingSchedule));
      expect(res.spokenDialogue, contains('remaining flight path for today'));
      expect(res.spokenDialogue, contains('Design API Gateway'));
    });

    test('processCommand dispatches goal status query', () {
      final res = JarvisProtocolEngine.processCommand(
        input: 'What are my weekly goals?',
        userName: 'Saumya',
        tasks: tasks,
        habits: habits,
        completions: completions,
        notes: [],
        goals: goals,
        streaks: {},
        isMorningDone: true,
        isEveningDone: false,
      );

      expect(res.actionType, equals(JarvisActionType.goalsStatus));
      expect(res.spokenDialogue, contains('Ship Mobile Beta'));
    });

    test('processCommand dispatches day completion time prediction query', () {
      final res = JarvisProtocolEngine.processCommand(
        input: 'Can I finish on time today?',
        userName: 'Saumya',
        tasks: tasks,
        habits: habits,
        completions: completions,
        notes: [],
        goals: goals,
        streaks: {},
        isMorningDone: true,
        isEveningDone: false,
        referenceTime: DateTime(2026, 11, 28, 14, 0),
      );

      expect(res.actionType, equals(JarvisActionType.timePrediction));
      expect(res.spokenDialogue, contains('hours of remaining work'));
    });
  });
}
