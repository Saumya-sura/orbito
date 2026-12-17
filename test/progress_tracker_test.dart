import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:orbito/core/services/home_widget_service.dart';
import 'package:orbito/core/theme/calm_theme.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/models/goal_milestone.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/progress/domain/services/progress_tracker_engine.dart';
import 'package:orbito/features/progress/presentation/widgets/day_flow_energy_card.dart';
import 'package:orbito/features/progress/presentation/widgets/goal_pace_burnup_card.dart';
import 'package:orbito/features/progress/presentation/widgets/life_balance_radar_card.dart';
import 'package:orbito/features/progress/presentation/widgets/momentum_curve_card.dart';
import 'package:orbito/features/progress/presentation/widgets/orbit_rings_card.dart';
import 'package:orbito/features/progress/presentation/widgets/orbital_progress_hub_section.dart';
import 'package:orbito/features/progress/presentation/widgets/planned_vs_completed_card.dart';
import 'package:orbito/features/settings/presentation/widgets/android_widget_preview.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final refNow = DateTime(2026, 12, 16, 10, 30);
  final fmt = DateFormat('yyyy-MM-dd');
  final todayStr = fmt.format(refNow);
  final yesterdayStr = fmt.format(refNow.subtract(const Duration(days: 1)));

  final habits = [
    Habit(
      id: 'h1',
      title: 'Morning Walk',
      iconName: 'slot_morning',
      startDate: refNow.subtract(const Duration(days: 14)),
      createdAt: refNow.subtract(const Duration(days: 14)),
    ),
  ];

  final completions = [
    HabitCompletion(
      id: 'h1_$todayStr',
      habitId: 'h1',
      completionDate: todayStr,
      completedAt: refNow,
    ),
    HabitCompletion(
      id: 'h1_$yesterdayStr',
      habitId: 'h1',
      completionDate: yesterdayStr,
      completedAt: refNow.subtract(const Duration(days: 1)),
    ),
  ];

  final tasks = [
    TaskItem(
      id: 't1',
      title: 'Design Progress Trackers',
      plannedDate: todayStr,
      dueTime: 'morning',
      estimatedDurationMinutes: 60,
      actualDurationMinutes: 60,
      status: TaskStatus.completed,
      isTopPriority: true,
      completedAt: refNow,
      createdAt: refNow.subtract(const Duration(hours: 2)),
    ),
    TaskItem(
      id: 't2',
      title: 'Overloaded backlog item',
      plannedDate: yesterdayStr,
      dueTime: 'afternoon',
      estimatedDurationMinutes: 90,
      postponedCount: 2,
      status: TaskStatus.notStarted,
      createdAt: refNow.subtract(const Duration(days: 2)),
    ),
  ];

  final sessions = [
    FocusSession(
      id: 's1',
      mode: FocusMode.pomodoro,
      subMode: FocusSubMode.pomodoroCycle,
      taskTitle: 'Design Progress Trackers',
      plannedDurationSeconds: 3600,
      actualDurationSeconds: 3600,
      achievedTagId: 'pomodoro_striker',
      achievedTagName: 'Pomodoro Striker',
      xpEarned: 60,
      sessionDate: todayStr,
      startedAt: refNow.subtract(const Duration(minutes: 60)),
      completedAt: refNow,
    ),
  ];

  final goals = [
    Goal(
      id: 'g1',
      title: 'Launch Orbito Progress Hub',
      timeframe: GoalTimeframe.monthly,
      targetDate: refNow.add(const Duration(days: 10)),
      progressPercentage: 75,
      milestones: const [
        GoalMilestone(
          id: 'm1',
          goalId: 'g1',
          title: 'Charts Engine',
          isCompleted: true,
        ),
        GoalMilestone(
          id: 'm2',
          goalId: 'g1',
          title: 'Android Widgets',
          isCompleted: true,
        ),
        GoalMilestone(
          id: 'm3',
          goalId: 'g1',
          title: 'Release',
          isCompleted: false,
        ),
      ],
      createdAt: refNow.subtract(const Duration(days: 20)),
      updatedAt: refNow,
    ),
  ];

  final notes = [
    Note(
      id: 'n1',
      title: 'Telemetry Spec',
      content: 'Track all 7 progress dimensions cleanly.',
      tags: const ['analytics'],
      createdAt: refNow.subtract(const Duration(days: 1)),
      updatedAt: refNow,
    ),
  ];

  group('ProgressTrackerEngine & All 7 Charts', () {
    test('computes all 7 telemetry pillars and valid widget payloads', () {
      final snap = ProgressTrackerEngine.compute(
        tasks: tasks,
        habits: habits,
        completions: completions,
        focusSessions: sessions,
        goals: goals,
        notes: notes,
        dailyFocusQuotaMinutes: 60,
        referenceDate: refNow,
      );

      expect(snap.momentum90d.length, 90);
      expect(snap.momentumForRange(7).length, 7);
      expect(snap.momentumForRange(30).length, 30);
      expect(snap.currentMomentumScore, greaterThan(50));
      expect(snap.balanceAxes.length, 6);
      expect(snap.goalBurnups.length, 1);
      expect(snap.workloadWeek.length, 7);
      expect(snap.dayFlow14d.length, 14);
      expect(snap.orbitRingsWeek.length, 7);
      expect(snap.orbitRingsWeek.last.allRingsClosed, isTrue);

      final payloads = ProgressTrackerEngine.encodeWidgetPayloads(snap);
      expect(payloads.length, 7);
      for (final raw in payloads.values) {
        expect(() => jsonDecode(raw), returnsNormally);
      }
    });

    test('HomeWidgetService registers all 16 catalog widgets & routes progress deep link', () {
      expect(HomeWidgetService.androidWidgetCatalog.length, 16);
      expect(
        HomeWidgetService.resolveWidgetRoute(
          Uri.parse('orbito://insights?tab=progress'),
        ),
        '/insights?tab=progress',
      );
    });

    testWidgets(
      'All 7 Flutter charts & 7 widget previews render cleanly at 320px width without overflows',
      (tester) async {
        final errors = <String>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (d) {
          errors.add(d.exceptionAsString());
        };
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;

        final snap = ProgressTrackerEngine.compute(
          tasks: tasks,
          habits: habits,
          completions: completions,
          focusSessions: sessions,
          goals: goals,
          notes: notes,
          dailyFocusQuotaMinutes: 60,
          referenceDate: refNow,
        );

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: CalmTheme.darkThemeFor(OrbitoVisualTheme.spatial),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                    OrbitRingsCard(snapshot: snap),
                    const SizedBox(height: 8),
                    MomentumCurveCard(snapshot: snap),
                    const SizedBox(height: 8),
                    LifeBalanceRadarCard(snapshot: snap),
                    const SizedBox(height: 8),
                    GoalPaceBurnupCard(snapshot: snap),
                    const SizedBox(height: 8),
                    PlannedVsCompletedCard(snapshot: snap),
                    const SizedBox(height: 8),
                    DayFlowEnergyCard(snapshot: snap),
                    const SizedBox(height: 8),
                    OrbitalProgressHubSection(
                      snapshot: snap,
                      compactHeader: true,
                    ),
                    const SizedBox(height: 8),
                    const AndroidWidgetPreviewCard(
                      providerName: HomeWidgetService.progressHubWidgetProvider,
                    ),
                    const SizedBox(height: 6),
                    const AndroidWidgetPreviewCard(
                      providerName: HomeWidgetService.orbitRingsWidgetProvider,
                    ),
                    const SizedBox(height: 6),
                    const AndroidWidgetPreviewCard(
                      providerName: HomeWidgetService.momentumWidgetProvider,
                    ),
                    const SizedBox(height: 6),
                    const AndroidWidgetPreviewCard(
                      providerName: HomeWidgetService.radarWidgetProvider,
                    ),
                    const SizedBox(height: 6),
                    const AndroidWidgetPreviewCard(
                      providerName: HomeWidgetService.goalBurnupWidgetProvider,
                    ),
                    const SizedBox(height: 6),
                    const AndroidWidgetPreviewCard(
                      providerName: HomeWidgetService.workloadWidgetProvider,
                    ),
                    const SizedBox(height: 6),
                    const AndroidWidgetPreviewCard(
                      providerName: HomeWidgetService.dayFlowWidgetProvider,
                    ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));

          // Verify interactive range switch inside MomentumCurveCard & DayFlowEnergyCard
          await tester.ensureVisible(find.text('7D').first);
          await tester.tap(find.text('7D').first);
          await tester.pump();
          await tester.ensureVisible(find.text('Tasks').first);
          await tester.tap(find.text('Tasks').first);
          await tester.pump();
        } finally {
          FlutterError.onError = prevOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }

        expect(errors, isEmpty);
      },
    );
  });
}
