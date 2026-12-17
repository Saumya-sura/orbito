import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/orbito_ambient_canvas.dart';
import '../../../focus/data/repositories/focus_repository.dart';
import '../../../focus/presentation/widgets/focus_task_period_summary_card.dart';
import '../../../habits/data/repositories/habit_repository.dart';
import '../../../habits/domain/models/habit_completion.dart';
import '../../../habits/domain/services/streak_calculator.dart';
import '../../../habits/presentation/widgets/calendar_habit_heatmap.dart';
import '../../../habits/presentation/widgets/habit_period_summary_card.dart';
import '../../../planner/data/repositories/planner_repository.dart';
import '../../../progress/domain/models/progress_snapshot.dart';
import '../../../progress/domain/services/progress_tracker_engine.dart';
import '../../../progress/presentation/widgets/orbital_progress_hub_section.dart';
import '../../data/repositories/insights_repository.dart';
import '../cubit/insights_cubit.dart';
import '../cubit/insights_state.dart';
import '../widgets/ai_report_card.dart';
import '../widgets/coach_chat_sheet.dart';
import '../widgets/orbital_weekly_review_sheet.dart';
import '../widgets/peak_focus_heat_clock.dart';
import '../widgets/standup_worklog_sheet.dart';
import '../widgets/weekday_consistency_chart.dart';

class InsightsScreen extends StatelessWidget {
  final String? initialAction;
  final String? initialTab;

  const InsightsScreen({super.key, this.initialAction, this.initialTab});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => InsightsCubit(sl<InsightsRepository>())..loadInsights(),
      child: _InsightsView(
        initialAction: initialAction,
        initialTab: initialTab,
      ),
    );
  }
}

class _InsightsView extends StatefulWidget {
  final String? initialAction;
  final String? initialTab;

  const _InsightsView({this.initialAction, this.initialTab});

  @override
  State<_InsightsView> createState() => _InsightsViewState();
}

class _InsightsViewState extends State<_InsightsView> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ProgressSnapshot? _progressSnapshot;

  @override
  void initState() {
    super.initState();
    final startIdx = switch (widget.initialTab?.toLowerCase()) {
      'progress' => 1,
      'metrics' => 2,
      _ => 0,
    };
    _tabController = TabController(length: 3, vsync: this, initialIndex: startIdx);
    _reloadProgressSnapshot();
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.addListener(_onRemoteSync);
    }
    if (widget.initialAction == 'worklog') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) StandupWorklogSheet.show(context);
      });
    }
  }

  void _reloadProgressSnapshot() {
    if (!sl.isRegistered<LocalStorageService>()) return;
    _progressSnapshot = ProgressTrackerEngine.computeFromStorage(
      sl<LocalStorageService>(),
    );
  }

  void _onRemoteSync() {
    if (mounted) {
      setState(_reloadProgressSnapshot);
      context.read<InsightsCubit>().loadInsights();
    }
  }

  @override
  void dispose() {
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.removeListener(_onRemoteSync);
    }
    _tabController.dispose();
    super.dispose();
  }

  void _openCoachChat(BuildContext context, dynamic metrics) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CoachChatSheet(metrics: metrics),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Scaffold(
      backgroundColor: context.orbitoScaffoldBg,
      appBar: AppBar(
        title: const Text('Personal Insights'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: primaryColor,
          indicatorColor: primaryColor,
          labelPadding: const EdgeInsets.symmetric(horizontal: 6),
          tabs: const [
            Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text('AI Coach Report'))),
            Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text('Progress Hub (7)'))),
            Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text('Verified Metrics'))),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.assignment_turned_in_outlined),
            tooltip: 'Standup Worklog & Brag Sheet (Copy & Paste)',
            onPressed: () => StandupWorklogSheet.show(context),
          ),
          if (MediaQuery.sizeOf(context).width < 800) ...[
            IconButton(
              icon: const Icon(Icons.center_focus_strong_outlined),
              tooltip: 'Focus Centre',
              onPressed: () => context.go('/focus'),
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: 'Settings & Sync',
              onPressed: () => context.go('/settings'),
            ),
          ],
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Generate / Refresh Analysis',
            onPressed: () {
              setState(_reloadProgressSnapshot);
              context.read<InsightsCubit>().generateNewReport();
            },
          ),
        ],
      ),
      body: BlocBuilder<InsightsCubit, InsightsState>(
        builder: (context, state) {
          if (state is InsightsLoading) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Synthesizing behavioral metrics & generating report...', style: TextStyle(fontSize: 13, color: Colors.grey)),
                ],
              ),
            );
          }

          if (state is InsightsError) {
            return Center(child: Text('Error: ${state.message}'));
          }

          if (state is InsightsLoaded) {
            final m = state.metrics;
            final latest = state.latestReport;

            return TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: AI Coach Report
                ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    16,
                    20,
                    MediaQuery.sizeOf(context).width < 800 ? 96 : 32,
                  ),
                  children: [
                    CalmCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: primaryColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.content_paste_go_rounded, color: primaryColor, size: 20),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Standup Worklog & Brag Sheet',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'Copy today\'s done tasks, Slack updates, or weekly wins in 1 tap.',
                                  style: TextStyle(fontSize: 11.5, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () => StandupWorklogSheet.show(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: isDark ? Colors.black : Colors.white,
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            child: const Text('Copy & Export', style: TextStyle(fontSize: 11.5)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    CalmCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF9C8CE0).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF9C8CE0), size: 20),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Weekly Orbital Review',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'Swipe Focus, Habits, Goals & archive into Knowledge Base.',
                                  style: TextStyle(fontSize: 11.5, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () => OrbitalWeeklyReviewSheet.show(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF9C8CE0),
                              foregroundColor: Colors.white,
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            child: const Text('Open Story', style: TextStyle(fontSize: 11.5)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (latest == null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.auto_awesome, size: 48, color: primaryColor),
                              const SizedBox(height: 14),
                              const Text('No Analysis Generated Yet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 6),
                              const Text('Generate your first executive review analyzing habits, tasks, and routines.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: () => context.read<InsightsCubit>().generateNewReport(),
                                style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                                icon: const Icon(Icons.bolt, size: 16),
                                label: const Text('Generate Weekly Analysis'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      AiReportCard(report: latest),
                  ],
                ),

                // Tab 2: All 7 Interactive Progress Trackers
                ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    16,
                    20,
                    MediaQuery.sizeOf(context).width < 800 ? 96 : 32,
                  ),
                  children: [
                    if (_progressSnapshot != null)
                      OrbitalProgressHubSection(
                        snapshot: _progressSnapshot!,
                        defaultExpandAll: true,
                        onOpenGoals: () => context.go('/planner?tab=goals'),
                      ),
                  ],
                ),

                // Tab 3: Verified Hard Metrics
                ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    16,
                    20,
                    MediaQuery.sizeOf(context).width < 800 ? 96 : 32,
                  ),
                  children: [
                    // Focus Centre Day / Week / Month Summary Card
                    CalmCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'FOCUS CENTRE TELEMETRY',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => context.go('/focus'),
                                icon: const Icon(Icons.timer_outlined, size: 14),
                                label: const Text('Open Focus Centre', style: TextStyle(fontSize: 11)),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _FocusMetricTile(
                                label: 'TODAY',
                                value: _formatMinutesCompact(m.focusMinutesToday),
                                color: primaryColor,
                              ),
                              const SizedBox(width: 10),
                              _FocusMetricTile(
                                label: 'THIS WEEK',
                                value: _formatMinutesCompact(m.focusMinutesWeek),
                                color: primaryColor,
                              ),
                              const SizedBox(width: 10),
                              _FocusMetricTile(
                                label: 'THIS MONTH',
                                value: _formatMinutesCompact(m.focusMinutesMonth),
                                color: CalmColors.priorityHigh,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Rank: ${m.focusRankTitle} (${m.focusTotalXp} XP) • ${m.focusTagsEarnedCount} achievement tags unlocked',
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Weekday consistency bar chart
                    WeekdayConsistencyChart(rates: m.weekdayHabitCompletionRates),
                    const SizedBox(height: 16),

                    // Weekly & Monthly Habit Summary + Streak Leaderboard
                    if (sl.isRegistered<HabitRepository>() && sl.isRegistered<LocalStorageService>()) ...[
                      HabitPeriodSummaryCard(
                        habits: sl<HabitRepository>().getHabits(),
                        allCompletions: sl<LocalStorageService>()
                            .getAllCompletions()
                            .map((c) => HabitCompletion.fromMap(c))
                            .toList(),
                      ),
                      const SizedBox(height: 16),
                      CalendarHabitHeatmap(
                        habits: sl<HabitRepository>().getHabits(),
                        allCompletions: sl<LocalStorageService>()
                            .getAllCompletions()
                            .map((c) => HabitCompletion.fromMap(c))
                            .toList(),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Weekly & Monthly Focus + Task Summary & Focus Heatmap
                    if (sl.isRegistered<FocusRepository>() &&
                        sl.isRegistered<PlannerRepository>()) ...[
                      FocusTaskPeriodSummaryCard(
                        sessions: sl<FocusRepository>().getAllSessions(),
                        tasks: sl<PlannerRepository>().getAllTasks(),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 24-Hour Peak Focus Heat Clock (#34)
                    if (sl.isRegistered<FocusRepository>()) ...[
                      PeakFocusHeatClock(
                        sessions: sl<FocusRepository>().getAllSessions(),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Habit Freeze / Skip Pattern Tags Breakdown (#28)
                    if (sl.isRegistered<LocalStorageService>()) ...[
                      Builder(
                        builder: (context) {
                          final completions = sl<LocalStorageService>()
                              .getAllCompletions()
                              .map((c) => HabitCompletion.fromMap(c))
                              .toList();
                          final patterns = StreakCalculator.summarizeFreezePatterns(completions);
                          if (patterns.isEmpty) return const SizedBox.shrink();
                          final totalFreezes = patterns.fold<int>(0, (sum, p) => sum + p.count);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: CalmCard(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.shield_moon_outlined,
                                        size: 16,
                                        color: Colors.amber,
                                      ),
                                      const SizedBox(width: 8),
                                      const Expanded(
                                        child: Text(
                                          'STREAK SHIELD PATTERNS',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 1.1,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '$totalFreezes shielded ${totalFreezes == 1 ? 'day' : 'days'}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.amber,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Why streaks needed protection — spot energy & schedule bottlenecks early.',
                                    style: TextStyle(fontSize: 11.5, color: Colors.grey),
                                  ),
                                  const SizedBox(height: 12),
                                  ...patterns.map((entry) {
                                    final fraction = totalFreezes > 0
                                        ? (entry.count / totalFreezes).clamp(0.08, 1.0)
                                        : 0.0;
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                entry.reason,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              Text(
                                                '${entry.count}x',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.amber,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(4),
                                            child: LinearProgressIndicator(
                                              value: fraction,
                                              minHeight: 6,
                                              backgroundColor:
                                                  Colors.amber.withValues(alpha: 0.12),
                                              valueColor: const AlwaysStoppedAnimation<Color>(
                                                Colors.amber,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],

                    // Planning correlation stats
                    CalmCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('PLANNING IMPACT CORRELATION', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Planned Days', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                    const SizedBox(height: 2),
                                    Text('${m.taskCompletionOnPlannedDays.toInt()}% Done', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor)),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Unplanned Days', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                    const SizedBox(height: 2),
                                    Text('${m.taskCompletionOnUnplannedDays.toInt()}% Done', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.amber)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Days with Morning Startup complete yield an average +${(m.taskCompletionOnPlannedDays - m.taskCompletionOnUnplannedDays).abs().toInt()}% higher task completion rate.',
                            style: const TextStyle(fontSize: 12, color: Colors.grey, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Frequently Postponed Tasks
                    CalmCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('FREQUENTLY POSTPONED TASKS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
                              Text('${m.frequentlyPostponedTasks.length} tasks', style: const TextStyle(fontSize: 11, color: Colors.amber)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (m.frequentlyPostponedTasks.isEmpty)
                            const Text('No tasks postponed > 2 times. Excellent task sizing!', style: TextStyle(fontSize: 12, color: Colors.grey))
                          else
                            ...m.frequentlyPostponedTasks.map((t) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.arrow_forward, size: 14, color: Colors.amber),
                                      const SizedBox(width: 6),
                                      Expanded(child: Text(t.title, style: const TextStyle(fontSize: 13))),
                                      Text('Moved ${t.postponedCount}x', style: const TextStyle(fontSize: 11, color: Colors.amber)),
                                    ],
                                  ),
                                )),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            );
          }

          return const SizedBox();
        },
      ),
      floatingActionButton: BlocBuilder<InsightsCubit, InsightsState>(
        builder: (context, state) {
          if (state is InsightsLoaded) {
            return FloatingActionButton.extended(
              onPressed: () => _openCoachChat(context, state.metrics),
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
              label: const Text('Ask Coach'),
            );
          }
          return const SizedBox();
        },
      ),
    );
  }
}

String _formatMinutesCompact(int minutes) {
  if (minutes < 60) return '${minutes}m';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

class _FocusMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _FocusMetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 0.8)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }
}
