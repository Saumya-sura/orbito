import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../habits/data/repositories/habit_repository.dart';
import '../../../habits/domain/models/habit_completion.dart';
import '../../../planner/data/repositories/planner_repository.dart';
import '../../../focus/domain/models/focus_session.dart';
import '../../domain/models/ai_report.dart';
import '../../domain/models/deterministic_metrics.dart';
import '../../domain/services/deterministic_analytics_engine.dart';

class InsightsRepository {
  final LocalStorageService _storage;
  final SupabaseService _supabase;
  final HabitRepository _habitRepo;
  final PlannerRepository _plannerRepo;

  InsightsRepository({
    required LocalStorageService storage,
    required SupabaseService supabase,
    required HabitRepository habitRepo,
    required PlannerRepository plannerRepo,
  })  : _storage = storage,
        _supabase = supabase,
        _habitRepo = habitRepo,
        _plannerRepo = plannerRepo;

  DeterministicMetrics computeCurrentMetrics({int lookbackDays = 14}) {
    final habits = _habitRepo.getHabits();
    final completions = _storage
        .getAllCompletions()
        .map((c) => HabitCompletion.fromMap(c))
        .where((c) => c.habitId.isNotEmpty && c.completionDate.isNotEmpty)
        .toList();
    final tasks = _plannerRepo.getAllTasks();

    final now = DateTime.now();
    final morningList = <dynamic>[];
    final eveningList = <dynamic>[];
    for (int i = 0; i < lookbackDays; i++) {
      final d = DateFormat('yyyy-MM-dd').format(now.subtract(Duration(days: i)));
      final m = _plannerRepo.getMorningStartup(d);
      if (m != null) morningList.add(m);
      final e = _plannerRepo.getEveningShutdown(d);
      if (e != null) eveningList.add(e);
    }

    final focusSessions = _storage
        .getAllFocusSessions()
        .map((m) => FocusSession.fromMap(m))
        .toList();

    return DeterministicAnalyticsEngine.analyze(
      habits: habits,
      completions: completions,
      tasks: tasks,
      morningRoutines: morningList.cast(),
      eveningRoutines: eveningList.cast(),
      focusSessions: focusSessions,
      lookbackDays: lookbackDays,
    );
  }

  List<AiReport> getSavedReports() {
    return _storage
        .getAllAiReports()
        .map((m) => AiReport.fromMap(m))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<AiReport> generateWeeklyReport() async {
    final now = DateTime.now();
    final periodStart = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 14)));
    final periodEnd = DateFormat('yyyy-MM-dd').format(now);
    final metrics = computeCurrentMetrics(lookbackDays: 14);

    // 100% deterministic local intelligence report (zero external LLM dependency)
    final report = _generateLocalStructuredReport(metrics, periodStart, periodEnd);
    await _storage.saveAiReport(report.id, report.toMap());

    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
      try {
        final payload = Map<String, dynamic>.from(report.toMap());
        payload['user_id'] = _supabase.currentUser!.id;
        await _supabase.client!.from('ai_analysis_reports').upsert(payload);
      } catch (_) {
        await _storage.addToSyncQueue('ai_report_${report.id}', {
          'table': 'ai_analysis_reports',
          'action': 'upsert',
          'owner_id': _supabase.currentUser!.id,
          'data': report.toMap(),
        });
      }
    } else {
      await _storage.addToSyncQueue('ai_report_${report.id}', {
        'table': 'ai_analysis_reports',
        'action': 'upsert',
        'owner_id': _supabase.currentUser?.id ?? 'guest',
        'data': report.toMap(),
      });
    }

    return report;
  }

  AiReport _generateLocalStructuredReport(DeterministicMetrics metrics, String start, String end) {
    final observations = <String>[];
    final whatIsWorking = <String>[];
    final frictionPoints = <String>[];
    final adjustments = <String>[];

    // Habit insights
    if (metrics.mostConsistentHabitTitle != null) {
      whatIsWorking.add('Your habit "${metrics.mostConsistentHabitTitle}" is your strongest daily anchor with top consistency.');
    }
    if (metrics.averageHabitCompletion >= 70) {
      whatIsWorking.add('Overall habit completion maintained at ${metrics.averageHabitCompletion.toStringAsFixed(0)}% across the last 14 days.');
    } else {
      observations.add('Average habit completion is currently at ${metrics.averageHabitCompletion.toStringAsFixed(0)}%. Focus on consolidating 2 core habits.');
    }

    // Weekday patterns
    final satRate = metrics.weekdayHabitCompletionRates[6] ?? 0;
    final sunRate = metrics.weekdayHabitCompletionRates[7] ?? 0;
    final monRate = metrics.weekdayHabitCompletionRates[1] ?? 0;
    if ((satRate + sunRate) / 2 < (monRate * 0.7)) {
      frictionPoints.add('Weekend habit execution drops significantly compared to weekdays (Weekends avg ${((satRate + sunRate) / 2).toInt()}%, Mon $monRate%).');
      adjustments.add('Scale back weekend targets from full daily load to 2 essential rest-aligned habits to prevent burnout.');
    }

    // Postponed tasks
    if (metrics.frequentlyPostponedTasks.isNotEmpty) {
      final titles = metrics.frequentlyPostponedTasks.take(2).map((t) => '"${t.title}"').join(' and ');
      frictionPoints.add('Tasks including $titles were postponed 2+ times, indicating task friction or scope mismatch.');
      adjustments.add('Break repeatedly postponed tasks into 15-minute starter subtasks during your Morning Startup.');
    }

    // Planning correlation
    if (metrics.taskCompletionOnPlannedDays > metrics.taskCompletionOnUnplannedDays) {
      whatIsWorking.add('Days where Morning Startup was completed achieved a ${metrics.taskCompletionOnPlannedDays.toStringAsFixed(0)}% task completion rate vs ${metrics.taskCompletionOnUnplannedDays.toStringAsFixed(0)}% on unplanned days.');
    }
    if (metrics.morningStartupConsistency < 60) {
      adjustments.add('Complete the 2-minute Morning Startup routine on at least 5 days next week to maintain focus.');
    }

    // Focus Centre Telemetry
    if (metrics.focusMinutesWeek > 0 || metrics.focusMinutesMonth > 0) {
      whatIsWorking.add(
        'Focus Centre logged ${metrics.focusMinutesToday}m today, ${metrics.focusMinutesWeek}m this week, and ${metrics.focusMinutesMonth}m this month (${metrics.focusRankTitle} rank).',
      );
    }

    final summary = 'Over the 14-day analysis period ($start to $end), your productivity shows strong momentum on planned weekdays '
        'with ${metrics.focusMinutesWeek}m focused this week and ${metrics.focusMinutesMonth}m this month. '
        'Consolidating your weekend routine and breaking down frequently deferred tasks will yield the highest consistency boost next week.';

    return AiReport(
      id: const Uuid().v4(),
      periodStart: start,
      periodEnd: end,
      keyObservations: observations.isEmpty ? ['Strong foundational habits tracked.'] : observations,
      whatIsWorking: whatIsWorking.isEmpty ? ['Consistent tracking logged.'] : whatIsWorking,
      frictionPoints: frictionPoints.isEmpty ? ['No major friction points observed.'] : frictionPoints,
      recommendedAdjustments: adjustments.isEmpty ? ['Maintain current routine and review weekly.'] : adjustments,
      rawSummary: summary,
      createdAt: DateTime.now(),
    );
  }
}
