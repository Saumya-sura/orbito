import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/attachment_research_section.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/orbito_ambient_canvas.dart';
import '../../../../shared/widgets/orbito_logo_mark.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../../shared/widgets/streak_pill.dart';
import '../../../../features/assistant/data/repositories/assistant_repository.dart';
import '../../../../features/assistant/domain/services/assistant_intelligence_engine.dart';
import '../../../../features/assistant/presentation/widgets/smart_capture_bar.dart';
import '../../../../features/assistant/presentation/widgets/workload_reality_banner.dart';
import '../../../../features/assistant/presentation/widgets/read_later_resurfacer_card.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/habits/domain/services/streak_calculator.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/assistant/domain/services/voice_briefing_generator.dart';
import 'package:orbito/features/insights/presentation/widgets/standup_worklog_sheet.dart';
import 'package:orbito/features/assistant/presentation/widgets/audio_briefing_player_sheet.dart';
import 'package:orbito/features/assistant/presentation/widgets/voice_capture_sheet.dart';
import 'package:orbito/features/assistant/domain/models/ghost_task.dart';
import 'package:orbito/features/assistant/domain/services/next_best_action_engine.dart';
import 'package:orbito/features/assistant/presentation/widgets/ghost_task_triage_dialog.dart';
import 'package:orbito/features/assistant/presentation/widgets/next_best_action_card.dart';
import 'package:orbito/features/assistant/presentation/widgets/pre_task_dossier_sheet.dart';
import 'package:orbito/features/assistant/presentation/widgets/focus_sprint_dialog.dart';
import 'package:orbito/features/goals/data/repositories/goal_repository.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'package:orbito/features/goals/domain/services/goal_progress_linker.dart';
import 'package:orbito/features/habits/data/repositories/habit_repository.dart';
import 'package:orbito/features/knowledge_base/data/repositories/note_repository.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/focus/data/repositories/focus_repository.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/services/focus_alarm_service.dart';
import '../../../../core/services/focus_session_controller.dart';
import '../../../../core/services/home_widget_service.dart';
import '../../../../core/services/voice_speech_service.dart';
import '../../../../core/services/web_focus_bridge.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../shared/widgets/quick_capture_dialog.dart';
import '../../../settings/presentation/widgets/cloud_auth_dialog.dart';
import '../../../settings/presentation/widgets/onboarding_dialog.dart';
import '../../../settings/presentation/widgets/sync_conflict_diff_sheet.dart';
import 'package:go_router/go_router.dart';
import '../../../../features/progress/domain/models/progress_snapshot.dart';
import '../../../../features/progress/domain/services/progress_tracker_engine.dart';
import '../../../../features/progress/presentation/widgets/orbital_progress_hub_section.dart';
import '../../../../features/vault/data/repositories/vault_repository.dart';

class DashboardScreen extends StatefulWidget {
  final String? initialAction;
  final String? initialUrl;
  final String? initialTitle;

  const DashboardScreen({
    super.key,
    this.initialAction,
    this.initialUrl,
    this.initialTitle,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late LocalStorageService _storage;
  List<Map<String, dynamic>> _habits = [];
  List<Map<String, dynamic>> _todayCompletions = [];
  List<Map<String, dynamic>> _todayTasks = [];
  bool _isMorningDone = false;
  bool _isEveningDone = false;
  WorkloadRealityEvaluation? _workloadEvaluation;
  List<StaleReadLaterItem> _staleReadLater = [];
  FocusStatsSummary? _focusStats;
  Map<String, int> _habitStreaks = {};
  Map<String, int> _habitBestStreaks = {};
  Map<String, double> _habitRates = {};
  bool _syncBannerDismissed = false;
  ProgressSnapshot? _progressSnapshot;

  int _lastWidgetActionSeq = 0;

  @override
  void initState() {
    super.initState();
    _storage = sl<LocalStorageService>();
    FocusAlarmService().isRingingNotifier.addListener(_onAlarmChanged);
    AppPreferencesController().addListener(_onAlarmChanged);
    HomeWidgetService.pendingWidgetActionNotifier.addListener(
      _onWidgetActionChanged,
    );
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.addListener(_onAlarmChanged);
    }
    _loadData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkOnboardingAndEveningDigest();
      final pending = HomeWidgetService.pendingWidgetActionNotifier.value;
      if (pending != null && pending.seq != _lastWidgetActionSeq) {
        _lastWidgetActionSeq = pending.seq;
        _handleInitialAction(pending.action);
      } else {
        final searchParams = kIsWeb
            ? WebFocusBridge.readCurrentSearchParams()
            : const <String, String>{};
        final normalizedShare = HomeWidgetService.normalizeSharedCaptureParams(
          url: widget.initialUrl ?? searchParams['url'],
          text: searchParams['text'],
          title: widget.initialTitle ?? searchParams['title'],
        );
        final effAction =
            widget.initialAction ??
            searchParams['action'] ??
            ((normalizedShare.url != null || normalizedShare.title != null)
                ? 'capture'
                : null);
        if (kIsWeb && searchParams.isNotEmpty) {
          WebFocusBridge.clearCurrentSearchParams();
        }
        _handleInitialAction(
          effAction,
          url: normalizedShare.url,
          title: normalizedShare.title,
        );
      }
    });
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.initialAction != null &&
            widget.initialAction != oldWidget.initialAction) ||
        (widget.initialUrl != null &&
            widget.initialUrl != oldWidget.initialUrl) ||
        (widget.initialTitle != null &&
            widget.initialTitle != oldWidget.initialTitle)) {
      final normalized = HomeWidgetService.normalizeSharedCaptureParams(
        url: widget.initialUrl,
        title: widget.initialTitle,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleInitialAction(
          widget.initialAction ?? 'capture',
          url: normalized.url,
          title: normalized.title,
        );
      });
    }
  }

  void _onWidgetActionChanged() {
    final pending = HomeWidgetService.pendingWidgetActionNotifier.value;
    if (pending == null || pending.seq == _lastWidgetActionSeq || !mounted) {
      return;
    }
    _lastWidgetActionSeq = pending.seq;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleInitialAction(pending.action);
    });
  }

  void _handleInitialAction(String? action, {String? url, String? title}) {
      if (!mounted ||
          (action == null &&
              (url == null || url.trim().isEmpty) &&
              (title == null || title.trim().isEmpty))) {
        return;
      }
    if (action == 'voice_capture') {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => VoiceCaptureSheet(
          onItemsCommitted: _loadData,
          autoStartListening: true,
        ),
      );
    } else if (action == 'capture' ||
        (url != null && url.trim().isNotEmpty) ||
        (title != null && title.trim().isNotEmpty)) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) =>
            QuickCaptureDialog(initialUrl: url, initialTitle: title),
      );
    } else if (action == 'briefing') {
      _openAudioBriefing();
    } else if (action == 'worklog') {
      StandupWorklogSheet.show(context);
    }
  }

  void _onAlarmChanged() {
    if (mounted) _loadData();
  }

  @override
  void dispose() {
    FocusAlarmService().isRingingNotifier.removeListener(_onAlarmChanged);
    AppPreferencesController().removeListener(_onAlarmChanged);
    HomeWidgetService.pendingWidgetActionNotifier.removeListener(
      _onWidgetActionChanged,
    );
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.removeListener(_onAlarmChanged);
    }
    super.dispose();
  }

  Future<void> _checkOnboardingAndEveningDigest() async {
    if (!mounted) return;
    final prefs = AppPreferencesController();

    // 1. First-run personalization onboarding if never configured on a fresh install
    if (!prefs.hasCompletedOnboarding &&
        _storage.getPreference('onboarding_completed') == null &&
        _habits.isEmpty &&
        _todayTasks.isEmpty) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => OnboardingDialog(onCompleted: _loadData),
      );
      return;
    }

    // 2. End-of-Day Automatic Focus + Life Digest Popup (once daily after shutdown window)
    final now = DateTime.now();
    final shutdown = prefs.eveningShutdownTime;
    final nowMins = now.hour * 60 + now.minute;
    final shutdownMins = shutdown.hour * 60 + shutdown.minute;
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final lastDigestDate =
        _storage.getPreference('last_eod_digest_date') as String?;

    if (nowMins >= shutdownMins &&
        !_isEveningDone &&
        lastDigestDate != todayStr) {
      await _storage.setPreference('last_eod_digest_date', todayStr);
      if (!mounted) return;

      final doneTasks = _todayTasks
          .where((t) => t['status'] == TaskStatus.completed.name)
          .length;
      final doneHabits = _todayCompletions.length;
      final summary = _focusStats;
      final tagsList = summary?.today.earnedTags ?? [];
      final digestText =
          'Evening Digest for ${prefs.displayName}: You focused for ${summary?.today.formattedDuration ?? "0m"} today '
          '(${summary?.thisWeek.formattedDuration ?? "0m"} this week, ${summary?.thisMonth.formattedDuration ?? "0m"} this month), '
          'completed $doneTasks/${_todayTasks.length} tasks and $doneHabits/${_habits.length} habits'
          '${tagsList.isNotEmpty ? ', unlocking tags: ${tagsList.join(", ")}' : ''}.';

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.nightlight_round, color: Color(0xFFD4A253), size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'End-of-Day Focus Digest',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                digestText,
                style: const TextStyle(fontSize: 13, height: 1.45),
              ),
              if (tagsList.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: tagsList
                      .map(
                        (tag) => Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            tag,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () => VoiceSpeechService().speak(digestText),
              icon: const Icon(Icons.volume_up, size: 16),
              label: const Text('Speak'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Dismiss'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                context.go('/planner?routine=evening');
              },
              child: const Text('Stand Down'),
            ),
          ],
        ),
      );
    }
  }

  void _loadData() {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final allHabits = _storage.getAllHabits();
    final completions = _storage.getCompletionsForDate(today);
    final tasks = _storage.getTasksForDate(today);
    final morning = _storage.getMorningStartup(today);
    final evening = _storage.getEveningShutdown(today);

    final assistantRepo = sl<AssistantRepository>();
    final workload = assistantRepo.evaluateTodayWorkload(today);
    final staleItems = assistantRepo.getStaleReadLaterItems();
    final focusStats = sl.isRegistered<FocusRepository>()
        ? sl<FocusRepository>().getStatsSummary()
        : null;

    final activeHabits = allHabits
        .where((h) => h['is_active'] != false)
        .toList();
    final allCompletionsRaw = _storage.getAllCompletions();
    final computedStreaks = <String, int>{};
    final computedBestStreaks = <String, int>{};
    final computedRates = <String, double>{};
    for (final hMap in activeHabits) {
      final habit = Habit.fromMap(hMap);
      final hCompletions = allCompletionsRaw
          .where((c) => c['habit_id'] == habit.id)
          .map((c) => HabitCompletion.fromMap(c))
          .toList();
      computedStreaks[habit.id] = StreakCalculator.calculateCurrentStreak(
        habit: habit,
        completions: hCompletions,
      );
      computedBestStreaks[habit.id] = StreakCalculator.calculateLongestStreak(
        habit: habit,
        completions: hCompletions,
      );
      computedRates[habit.id] = StreakCalculator.calculateCompletionRate(
        habit: habit,
        completions: hCompletions,
      );
    }

    final progressSnapshot = ProgressTrackerEngine.computeFromStorage(_storage);

    setState(() {
      _habits = activeHabits;
      _todayCompletions = completions;
      _todayTasks = tasks;
      _isMorningDone = morning?['is_completed'] == true;
      _isEveningDone = evening?['is_completed'] == true;
      _workloadEvaluation = workload;
      _staleReadLater = staleItems;
      _focusStats = focusStats;
      _habitStreaks = computedStreaks;
      _habitBestStreaks = computedBestStreaks;
      _habitRates = computedRates;
      _progressSnapshot = progressSnapshot;
    });

    HomeWidgetService.syncAllWidgets();
  }

  Future<void> _toggleHabit(String habitId) async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    bool completedNow = false;
    if (sl.isRegistered<HabitRepository>()) {
      completedNow = await sl<HabitRepository>().toggleCompletion(
        habitId: habitId,
        dateStr: today,
      );
    } else {
      final existing = _storage.getCompletion(habitId, today);
      if (existing != null) {
        await _storage.removeCompletion(habitId, today);
      } else {
        completedNow = true;
        await _storage.saveCompletion(habitId, today, {
          'id': const Uuid().v4(),
          'habit_id': habitId,
          'completion_date': today,
          'status': 'completed',
          'completed_at': DateTime.now().toIso8601String(),
        });
      }
    }
    if (completedNow) {
      await GoalProgressLinker.advanceGoalsForCompletedHabit(habitId);
    }
    _loadData();
  }

  Future<void> _toggleTaskStatus(Map<String, dynamic> task) async {
    final existing = TaskItem.fromMap(task);
    final newStatus = existing.isCompleted
        ? TaskStatus.notStarted
        : TaskStatus.completed;
    final updated = existing.copyWith(
      status: newStatus,
      completedAt: newStatus == TaskStatus.completed ? DateTime.now() : null,
      clearCompletedAt: newStatus != TaskStatus.completed,
    );

    if (sl.isRegistered<PlannerRepository>()) {
      await sl<PlannerRepository>().saveTask(updated);
      if (newStatus == TaskStatus.completed) {
        await sl<PlannerRepository>().scheduleNextRecurrenceIfNeeded(updated);
      }
    } else {
      await _storage.saveTask(updated.id, updated.toMap());
    }
    if (newStatus == TaskStatus.completed) {
      await GoalProgressLinker.advanceGoalForCompletedTask(updated);
    }
    _loadData();
  }

  void _openAudioBriefing() {
    final now = DateTime.now();
    final today = DateFormat('yyyy-MM-dd').format(now);
    final allHabits = _storage
        .getAllHabits()
        .map((h) => Habit.fromMap(h))
        .toList();
    final allCompletions = _storage
        .getCompletionsForDate(today)
        .map((c) => HabitCompletion.fromMap(c))
        .toList();
    final allTasks = _storage
        .getTasksForDate(today)
        .map((t) => TaskItem.fromMap(t))
        .toList();
    final allFocus = sl.isRegistered<FocusRepository>()
        ? sl<FocusRepository>().getAllSessions()
        : <FocusSession>[];
    final activeGoals = sl.isRegistered<GoalRepository>()
        ? sl<GoalRepository>()
              .getAllGoals()
              .where((g) => g.status == GoalStatus.active)
              .toList()
        : <Goal>[];

    final script = now.hour < 18
        ? VoiceBriefingGenerator.generateMorningBriefing(
            userName: AppPreferencesController().displayName,
            date: now,
            todayTasks: allTasks,
            scheduledHabits: allHabits,
            todayCompletions: allCompletions,
            focusSessions: allFocus,
            activeGoals: activeGoals,
          )
        : VoiceBriefingGenerator.generateEveningDebrief(
            userName: AppPreferencesController().displayName,
            date: now,
            todayTasks: allTasks,
            scheduledHabits: allHabits,
            todayCompletions: allCompletions,
            notesCreatedToday: _storage
                .getAllNotes()
                .where(
                  (n) => (n['created_at']?.toString() ?? '').startsWith(today),
                )
                .length,
            focusSessions: allFocus,
          );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AudioBriefingPlayerSheet(
        script: script,
        onComplete: () {
          if (now.hour < 18) {
            _storage.saveMorningStartup(today, {
              'id': const Uuid().v4(),
              'routine_date': today,
              'is_completed': true,
              'completed_at': DateTime.now().toIso8601String(),
            });
          } else {
            _storage.saveEveningShutdown(today, {
              'id': const Uuid().v4(),
              'routine_date': today,
              'is_completed': true,
              'completed_at': DateTime.now().toIso8601String(),
            });
          }
          _loadData();
        },
      ),
    );
  }

  void _openGhostTriage(List<GhostTaskItem> ghostTasks) {
    showDialog(
      context: context,
      builder: (ctx) =>
          GhostTaskTriageDialog(ghostTasks: ghostTasks, onTriaged: _loadData),
    );
  }

  void _openDossierSheet(TaskItem task) {
    final noteRepo = sl<NoteRepository>();
    final goalRepo = sl<GoalRepository>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PreTaskDossierSheet(
        task: task,
        allNotes: noteRepo.getAllNotes(),
        allGoals: goalRepo.getAllGoals(),
      ),
    );
  }

  void _launchFocusSprint(TaskItem task) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => FocusSprintDialog(
        taskTitle: task.title,
        sprintMinutes: task.estimatedDurationMinutes > 0
            ? task.estimatedDurationMinutes
            : 45,
      ),
    );
  }

  Widget _buildSyncStatusBadge(
    BuildContext context,
    bool isDark,
    Color primaryColor,
  ) {
    final supabase = sl.isRegistered<SupabaseService>()
        ? sl<SupabaseService>()
        : null;
    final syncManager = sl.isRegistered<SyncManager>()
        ? sl<SyncManager>()
        : null;
    final isAuthenticated = supabase?.isAuthenticated == true;
    final isRealtime = syncManager?.isRealtimeActive == true;
    final isSyncing = syncManager?.status == SyncStatus.syncing;
    final hasPendingOrError =
        (syncManager?.pendingQueueCount ?? 0) > 0 ||
        syncManager?.status == SyncStatus.error;

    late final String label;
    late final Color dotColor;
    late final Color bgColor;

    if (!isAuthenticated) {
      label = 'Local';
      dotColor = Colors.amber;
      bgColor = Colors.amber.withValues(alpha: 0.14);
    } else if (isRealtime) {
      label = 'Live';
      dotColor = const Color(0xFF4CAF7D);
      bgColor = const Color(0xFF4CAF7D).withValues(alpha: 0.14);
    } else if (isSyncing) {
      label = 'Syncing';
      dotColor = Colors.amber;
      bgColor = Colors.amber.withValues(alpha: 0.14);
    } else if (hasPendingOrError) {
      label = 'Pending';
      dotColor = Colors.amber;
      bgColor = Colors.amber.withValues(alpha: 0.14);
    } else {
      label = 'Synced';
      dotColor = primaryColor;
      bgColor = isDark
          ? CalmColors.darkPrimaryTint
          : CalmColors.lightPrimaryTint;
    }

    return InkWell(
      onTap: () async {
        if (!isAuthenticated) {
          final signedIn = await CloudAuthDialog.show(context);
          if (signedIn && mounted) _loadData();
        } else {
          context.go('/settings');
        }
      },
      borderRadius: BorderRadius.circular(20),
      child: Tooltip(
        message: isAuthenticated
            ? 'Cloud Sync & Account Settings'
            : 'Local-only mode • Tap to Sign In',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: dotColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateStr = DateFormat('EEEE, MMMM d').format(now);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? CalmColors.darkPrimary
        : CalmColors.lightPrimary;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompactMobile = screenWidth < 600;
    final isMobileShell = screenWidth < 800;

    // Greeting logic
    final hour = now.hour;
    final greeting = hour < 12
        ? 'Good morning'
        : (hour < 17 ? 'Good afternoon' : 'Good evening');

    // Progress metrics
    final totalHabits = _habits.length;
    final completedHabits = _todayCompletions.length;
    final totalTasks = _todayTasks.length;
    final completedTasks = _todayTasks
        .where((t) => t['status'] == TaskStatus.completed.name)
        .length;

    final totalItems = totalHabits + totalTasks;
    final completedItems = completedHabits + completedTasks;
    final progress = totalItems > 0 ? (completedItems / totalItems) : 0.0;

    // Top Priorities & Stacked Pending-First Ordering
    final sortedPriorityMaps =
        _todayTasks.where((t) => t['is_top_priority'] == true).toList()
          ..sort((a, b) {
            final ta = TaskItem.fromMap(a);
            final tb = TaskItem.fromMap(b);
            return ItemStackSorter.compare(
              aDone: ta.isCompleted,
              bDone: tb.isCompleted,
              aTop: ta.isTopPriority,
              bTop: tb.isTopPriority,
              aStatus: ta.status,
              bStatus: tb.status,
              aPriority: ta.priority,
              bPriority: tb.priority,
              aStackOrder: ta.stackOrder,
              bStackOrder: tb.stackOrder,
              aCreatedAt: ta.createdAt,
              bCreatedAt: tb.createdAt,
            );
          });
    final priorities = sortedPriorityMaps.take(3).toList();

    final sortedHabits = List<Map<String, dynamic>>.from(_habits)
      ..sort((a, b) {
        final ha = Habit.fromMap(a);
        final hb = Habit.fromMap(b);
        final aComp = _todayCompletions
            .where((c) => c['habit_id'] == ha.id)
            .firstOrNull;
        final bComp = _todayCompletions
            .where((c) => c['habit_id'] == hb.id)
            .firstOrNull;
        final aDone =
            aComp?['status']?.toString() == 'completed' ||
            (aComp != null && aComp['status'] == null);
        final bDone =
            bComp?['status']?.toString() == 'completed' ||
            (bComp != null && bComp['status'] == null);
        return ItemStackSorter.compare(
          aDone: aDone,
          bDone: bDone,
          aTop: ha.priority == Priority.urgent || ha.priority == Priority.high,
          bTop: hb.priority == Priority.urgent || hb.priority == Priority.high,
          aStatus: ha.status,
          bStatus: hb.status,
          aPriority: ha.priority,
          bPriority: hb.priority,
          aStackOrder: ha.stackOrder,
          bStackOrder: hb.stackOrder,
          aCreatedAt: ha.createdAt,
          bCreatedAt: hb.createdAt,
        );
      });

    // Advanced Assistant: Next Best Action & Ghost Tasks
    final taskObjects = _todayTasks.map((t) => TaskItem.fromMap(t)).toList();
    final ghostTasks = GhostTaskDetector.detectGhostTasks(taskObjects);
    final nextBestAction = NextBestActionEngine.computeNextBestAction(
      todayTasks: taskObjects,
      currentHour: now.hour,
    );

    return Scaffold(
      backgroundColor: context.orbitoScaffoldBg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => _loadData(),
          color: primaryColor,
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, 20, 20, isMobileShell ? 96 : 32),
            children: [
              // Top Bar: Date, Greeting & Cloud Sync status
              if (isCompactMobile) ...[
                Row(
                  children: [
                    const OrbitoLogoMark(size: 22),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        dateStr.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: isDark
                              ? CalmColors.darkTextMuted
                              : CalmColors.lightTextMuted,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.assignment_turned_in_outlined,
                        size: 17,
                      ),
                      tooltip: 'Copy Today\'s Done & Brag Sheet',
                      onPressed: () => StandupWorklogSheet.show(context),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.headphones_outlined, size: 17),
                      tooltip: 'Listen to Daily Executive Briefing',
                      onPressed: _openAudioBriefing,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.center_focus_strong_outlined,
                        size: 17,
                      ),
                      tooltip: 'Focus Centre',
                      onPressed: () => context.go('/focus'),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.settings_outlined, size: 17),
                      tooltip: 'Settings & Profile',
                      onPressed: () => context.go('/settings'),
                    ),
                    const SizedBox(width: 2),
                    _buildSyncStatusBadge(context, isDark, primaryColor),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '$greeting, ${AppPreferencesController().displayName}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
              ] else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dateStr.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              color: isDark
                                  ? CalmColors.darkTextMuted
                                  : CalmColors.lightTextMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$greeting, ${AppPreferencesController().displayName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.assignment_turned_in_outlined,
                            size: 20,
                          ),
                          tooltip:
                              'Standup Worklog & Brag Sheet (Copy & Paste)',
                          onPressed: () => StandupWorklogSheet.show(context),
                        ),
                        IconButton(
                          icon: const Icon(Icons.headphones_outlined, size: 20),
                          tooltip: 'Listen to Daily Executive Briefing',
                          onPressed: _openAudioBriefing,
                        ),
                        const SizedBox(width: 4),
                        _buildSyncStatusBadge(context, isDark, primaryColor),
                      ],
                    ),
                  ],
                ),
              const SizedBox(height: 16),

              // #39 Cross-Device Active Focus Session Handoff Banner
              if (FocusSessionController().pendingRemoteHandoff != null) ...[
                Builder(
                  builder: (_) {
                    final handoff =
                        FocusSessionController().pendingRemoteHandoff!;
                    final taskTitle =
                        handoff['taskTitle']?.toString() ?? 'Focus Sprint';
                    final plat =
                        handoff['sourcePlatform']?.toString() ?? 'other device';
                    final secs =
                        (handoff['displaySeconds'] as num?)?.toInt() ?? 0;
                    final mm = (secs ~/ 60).toString().padLeft(2, '0');
                    final ss = (secs % 60).toString().padLeft(2, '0');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: CalmCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        borderColor: const Color(
                          0xFF38BDF8,
                        ).withValues(alpha: 0.45),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.phonelink_rounded,
                              size: 19,
                              color: Color(0xFF38BDF8),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Active Focus on $plat ($mm:$ss)',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    taskTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ElevatedButton(
                              onPressed: () async {
                                await FocusSessionController()
                                    .adoptRemoteHandoff(handoff);
                                if (context.mounted) context.go('/focus');
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF38BDF8),
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                              ),
                              child: const Text(
                                'Resume Here',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],

              // #B Offline Sync Conflict Diff Alert
              if (sl.isRegistered<SyncManager>() &&
                  sl<SyncManager>().getPendingConflicts().isNotEmpty) ...[
                CalmCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  borderColor: CalmColors.warning.withValues(alpha: 0.55),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.compare_arrows_rounded,
                        size: 19,
                        color: CalmColors.warning,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${sl<SyncManager>().getPendingConflicts().length} offline sync conflict(s) awaiting side-by-side review',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await SyncConflictDiffSheet.show(context);
                          if (mounted) _loadData();
                        },
                        child: const Text(
                          'Resolve',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // #21 Vacation / Pause Streak Shield Status Badge
              if (AppPreferencesController().isDateInVacation(now)) ...[
                CalmCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  borderColor: const Color(0xFF38BDF8).withValues(alpha: 0.35),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.beach_access_rounded,
                        size: 18,
                        color: Color(0xFF38BDF8),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Pause / Vacation Shield active today — Habit streaks are safely protected.',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/habits'),
                        child: const Text(
                          'Manage',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Prompt to sign in with Email when running Local-Only
              if (!_syncBannerDismissed &&
                  sl.isRegistered<SupabaseService>() &&
                  !sl<SupabaseService>().isAuthenticated) ...[
                CalmCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.cloud_off_rounded,
                        size: 18,
                        color: Colors.amber,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Local only • Sign in with email to sync Mobile & Web',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final ok = await CloudAuthDialog.show(context);
                          if (ok && mounted) _loadData();
                        },
                        child: const Text(
                          'Sign In',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.grey,
                        ),
                        onPressed: () =>
                            setState(() => _syncBannerDismissed = true),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Smart Personal Assistant Quick Capture Bar
              SmartCaptureBar(
                onSubmit: (val) async {
                  final messenger = ScaffoldMessenger.of(context);
                  await sl<AssistantRepository>().createFromNaturalLanguage(
                    val,
                  );
                  _loadData();
                  if (mounted) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Captured! Scheduled & prioritized.'),
                        behavior: SnackBarBehavior.floating,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 16),

              // Focus Centre Executive Card (Pomodoro & Solo Flow + Gamified Rank)
              Builder(
                builder: (context) {
                  final spec = context.orbitoTheme;
                  final p = spec.palette;
                  final cardTextColor = p.textMain;
                  return InkWell(
                    onTap: () => context.go('/focus'),
                    borderRadius: BorderRadius.circular(p.cardRadius),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.alphaBlend(
                              p.glowStart,
                              p.usesGlass ? p.glassSurface : p.surface,
                            ),
                            Color.alphaBlend(p.glowEnd, p.surfaceInset),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(p.cardRadius),
                        border: Border.all(
                          color: p.primary.withValues(
                            alpha: spec.isDark ? 0.38 : 0.28,
                          ),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: p.primary.withValues(
                              alpha: spec.isDark ? 0.14 : 0.08,
                            ),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: p.primaryTint,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.center_focus_strong,
                                      size: 13,
                                      color: p.primary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'FOCUS CENTRE',
                                      style: TextStyle(
                                        color: p.primary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (_focusStats != null) ...[
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'LVL ${_focusStats!.rankProfile.level} • ${_focusStats!.rankProfile.rankTitle}',
                                    textAlign: TextAlign.end,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.secondary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _focusStats != null &&
                                    _focusStats!.today.sessionCount > 0
                                ? 'Today: ${_focusStats!.today.formattedDuration} • Week: ${_focusStats!.thisWeek.formattedDuration} • Month: ${_focusStats!.thisMonth.formattedDuration}'
                                : 'Choose Pomodoro cycles or Focus On My Own to earn Achievement Tags & XP',
                            style: TextStyle(
                              color: cardTextColor,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () =>
                                      context.go('/focus?mode=pomodoro'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: p.primary,
                                    foregroundColor: p.onPrimary,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  icon: const Icon(Icons.timelapse, size: 16),
                                  label: const Text(
                                    'Pomodoro',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      context.go('/focus?mode=customOwn'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: p.secondary,
                                    side: BorderSide(
                                      color: p.secondary.withValues(alpha: 0.7),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.self_improvement,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Focus On My Own',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // Routine Banner: Morning Startup or Evening Shutdown
              if (!_isMorningDone)
                CalmCard(
                  padding: const EdgeInsets.all(16),
                  backgroundColor: isDark
                      ? CalmColors.darkSurface
                      : CalmColors.lightSurface,
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isDark
                              ? CalmColors.darkPrimaryTint
                              : CalmColors.lightPrimaryTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.wb_sunny_outlined,
                          color: primaryColor,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MORNING STARTUP',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                                color: primaryColor,
                              ),
                            ),
                            const Text(
                              'Consciously review yesterday and set today\'s 3 priorities.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () => context.go('/planner?routine=morning'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: isDark ? Colors.black : Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Start',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (!_isEveningDone &&
                  (hour > AppPreferencesController().eveningShutdownTime.hour ||
                      (hour ==
                              AppPreferencesController()
                                  .eveningShutdownTime
                                  .hour &&
                          now.minute >=
                              AppPreferencesController()
                                  .eveningShutdownTime
                                  .minute) ||
                      hour >= 18))
                CalmCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: CalmColors.lightLavender.withValues(
                            alpha: 0.15,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.nightlight_round,
                          color: CalmColors.lightLavender,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'EVENING SHUTDOWN',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                            Text(
                              'Close your day, reflect on wins, and prepare tomorrow.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () => context.go('/planner?routine=evening'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: CalmColors.lightLavender,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Reflect',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_workloadEvaluation != null &&
                  _workloadEvaluation!.isOverloaded) ...[
                const SizedBox(height: 16),
                WorkloadRealityBanner(
                  evaluation: _workloadEvaluation!,
                  onTriage: () => context.go('/planner'),
                ),
              ],
              if (_staleReadLater.isNotEmpty) ...[
                const SizedBox(height: 16),
                ReadLaterResurfacerCard(
                  items: _staleReadLater,
                  onScheduleForSunday: (item) async {
                    final messenger = ScaffoldMessenger.of(context);
                    final now = DateTime.now();
                    final nextSunday = now.add(
                      Duration(days: (7 - now.weekday) % 7),
                    );
                    final nextSundayStr = DateFormat(
                      'yyyy-MM-dd',
                    ).format(nextSunday);
                    final newTask = TaskItem(
                      id: const Uuid().v4(),
                      title: 'Read & review: ${item.note.title}',
                      plannedDate: nextSundayStr,
                      estimatedDurationMinutes: 25,
                      createdAt: DateTime.now(),
                    );
                    if (sl.isRegistered<PlannerRepository>()) {
                      await sl<PlannerRepository>().saveTask(newTask);
                    } else {
                      await _storage.saveTask(newTask.id, newTask.toMap());
                    }
                    _loadData();
                    if (mounted) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            'Scheduled "${item.note.title}" for Sunday!',
                          ),
                        ),
                      );
                    }
                  },
                  onArchive: (item) async {
                    final archived = item.note.copyWith(
                      isArchived: true,
                      updatedAt: DateTime.now(),
                    );
                    if (sl.isRegistered<NoteRepository>()) {
                      await sl<NoteRepository>().saveNote(archived);
                    } else {
                      await _storage.saveNote(archived.id, archived.toMap());
                    }
                    _loadData();
                  },
                ),
              ],
              const SizedBox(height: 16),

              // Daily Progress Card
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
                            'DAILY PROGRESS',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(progress * 100).toInt()}% Done',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: isDark
                            ? CalmColors.darkSurfaceInset
                            : CalmColors.lightSurfaceInset,
                        valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Text(
                            '$completedHabits of $totalHabits habits completed',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? CalmColors.darkTextMuted
                                  : CalmColors.lightTextMuted,
                            ),
                          ),
                          Text(
                            '$completedTasks of $totalTasks tasks finished',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? CalmColors.darkTextMuted
                                  : CalmColors.lightTextMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_progressSnapshot != null) ...[
                const SizedBox(height: 16),
                OrbitalProgressHubSection(
                  snapshot: _progressSnapshot!,
                  compactHeader: true,
                  onOpenFullInsights: () =>
                      context.go('/insights?tab=progress'),
                  onOpenGoals: () => context.go('/planner?tab=goals'),
                ),
              ],
              const SizedBox(height: 14),
              CalmCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.folder_shared_outlined,
                        color: primaryColor,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DOCUMENT & PDF VAULT (${sl.isRegistered<VaultRepository>() ? sl<VaultRepository>().getDocuments().length : 0})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: primaryColor,
                            ),
                          ),
                          const Text(
                            'Save resumes, PDFs & docs once and open across Laptop & Phone.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => context.go('/notes?tab=vault'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      child: const Text(
                        'Open Vault',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
              // Ghost Task Procrastination Alert Banner
              if (ghostTasks.isNotEmpty) ...[
                const SizedBox(height: 16),
                CalmCard(
                  padding: const EdgeInsets.all(14),
                  backgroundColor: isDark
                      ? const Color(0xFF1E1712)
                      : const Color(0xFFFDF6F0),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.psychology_alt_outlined,
                          color: Colors.amber,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GHOST TASKS DETECTED (${ghostTasks.length})',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                                color: Colors.orange,
                              ),
                            ),
                            Text(
                              '"${ghostTasks.first.originalTask.title}" deferred 3+ times. Triage with 1-tap.',
                              style: const TextStyle(fontSize: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () => _openGhostTriage(ghostTasks),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Triage',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Next Best Action Engine Recommendation
              if (nextBestAction != null) ...[
                const SizedBox(height: 16),
                NextBestActionCard(
                  recommendation: nextBestAction,
                  onStartSprint: () =>
                      _launchFocusSprint(nextBestAction.recommendedTask),
                  onOpenDossier: () =>
                      _openDossierSheet(nextBestAction.recommendedTask),
                ),
              ],

              // Active Time-of-Day Block Snapshot (Morning / Afternoon / Evening / Night)
              ...() {
                final currentPart = DayPart.current(now);
                final accent = currentPart.accentColor(isDark);
                final windowTasks = taskObjects
                    .where((t) => t.dayPart == currentPart && !t.isCompleted)
                    .toList();
                final windowHabits = _habits.where((h) {
                  final hId = h['id'];
                  final part = DayPart.fromHabitIcon(
                    h['icon_name']?.toString(),
                  );
                  final isDone = _todayCompletions.any(
                    (c) => c['habit_id'] == hId,
                  );
                  return part == currentPart && !isDone;
                }).toList();
                if (windowTasks.isEmpty && windowHabits.isEmpty) {
                  return <Widget>[];
                }
                return <Widget>[
                  const SizedBox(height: 16),
                  CalmCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            currentPart.icon,
                            size: 19,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${currentPart.displayName.toUpperCase()} STACK NOW',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${windowTasks.length} task${windowTasks.length == 1 ? '' : 's'} & ${windowHabits.length} habit${windowHabits.length == 1 ? '' : 's'} queued (${currentPart.timeRangeLabel})',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go(
                            windowTasks.isNotEmpty ? '/planner' : '/habits',
                          ),
                          child: const Text(
                            'Open',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ];
              }(),

              const SizedBox(height: 24),

              // Today's Priorities
              SectionHeader(
                title: 'Today\'s Priorities',
                subtitle: 'The 3 most important outcomes for today',
                trailing: TextButton(
                  onPressed: () => context.go('/planner'),
                  child: const Text('View All', style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(height: 8),

              if (priorities.isEmpty)
                CalmCard(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.flag_outlined,
                          size: 28,
                          color: isDark
                              ? CalmColors.darkTextMuted
                              : CalmColors.lightTextMuted,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'No top priorities selected for today',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Pick 3 focus tasks in Morning Startup to guide your day.',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...priorities.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final task = entry.value;
                  final taskObj = TaskItem.fromMap(task);
                  final isDone = taskObj.isCompleted;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CalmCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      onTap: () => _toggleTaskStatus(task),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? CalmColors.darkPrimaryTint
                                  : CalmColors.lightPrimaryTint,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: isDone
                                ? Icon(
                                    Icons.check,
                                    size: 14,
                                    color: primaryColor,
                                  )
                                : Text(
                                    '$idx',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: primaryColor,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  taskObj.title,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    decoration: isDone
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: isDone ? Colors.grey : null,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      '${taskObj.estimatedDurationMinutes} min',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    ItemStatusChip(
                                      status: taskObj.status,
                                      compact: true,
                                    ),
                                    if (taskObj.dayPart != DayPart.anytime)
                                      DayPartBadge(
                                        dayPart: taskObj.dayPart,
                                        compact: true,
                                      ),
                                  ],
                                ),
                                if (taskObj.attachments.isNotEmpty ||
                                    taskObj.connectedNoteIds.isNotEmpty ||
                                    taskObj.urlLink != null) ...[
                                  const SizedBox(height: 5),
                                  EmbeddedAttachmentsStrip(
                                    attachments: taskObj.attachments,
                                    connectedNoteIds: taskObj.connectedNoteIds,
                                    urlLink: taskObj.urlLink,
                                    compact: true,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!isDone)
                            IconButton(
                              icon: Icon(
                                Icons.timer_outlined,
                                size: 17,
                                color: primaryColor,
                              ),
                              tooltip:
                                  'Start ${taskObj.effectivePomodoroMinutes}m Pomodoro',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              onPressed: () {
                                final title = Uri.encodeComponent(
                                  taskObj.title,
                                );
                                context.go(
                                  '/focus?mode=pomodoro&taskId=${taskObj.id}&title=$title&minutes=${taskObj.effectivePomodoroMinutes}',
                                );
                              },
                            ),
                          PriorityChip(priority: taskObj.priority),
                          const SizedBox(width: 4),
                          IconButton(
                            icon: const Icon(Icons.article_outlined, size: 16),
                            tooltip: 'Executive Dossier',
                            visualDensity: VisualDensity.compact,
                            color: isDark
                                ? CalmColors.darkTextMuted
                                : CalmColors.lightTextMuted,
                            onPressed: () => _openDossierSheet(taskObj),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 20),

              // Today's Habits Overview
              SectionHeader(
                title: 'Today\'s Habits',
                subtitle: 'Daily consistency checklist',
                trailing: TextButton(
                  onPressed: () => context.go('/habits'),
                  child: const Text(
                    'All Habits',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              if (_habits.isEmpty)
                CalmCard(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Column(
                      children: [
                        const Icon(
                          Icons.spa_outlined,
                          size: 28,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'No habits created yet',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ElevatedButton(
                          onPressed: () => context.go('/habits'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text('Create your first habit'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...sortedHabits.map((habitMap) {
                  final habit = Habit.fromMap(habitMap);
                  final habitId = habit.id;
                  final comp = _todayCompletions
                      .where((c) => c['habit_id'] == habitId)
                      .firstOrNull;
                  final isDone =
                      comp != null &&
                      (comp['status'] == null || comp['status'] == 'completed');
                  final rate = (_habitRates[habitId] ?? 0).toStringAsFixed(0);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: CalmCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      onTap: () => _toggleHabit(habitId),
                      child: Row(
                        children: [
                          // Custom Calm Rounded Checkbox
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: isDone ? primaryColor : Colors.transparent,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isDone
                                    ? primaryColor
                                    : (isDark
                                          ? CalmColors.darkBorder
                                          : CalmColors.lightBorder),
                                width: 1.5,
                              ),
                            ),
                            child: isDone
                                ? Icon(
                                    Icons.check,
                                    size: 16,
                                    color: isDark ? Colors.black : Colors.white,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  habit.title,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    decoration: isDone
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: isDone ? Colors.grey : null,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      '${habit.category} • $rate% (30d)',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    if (habit.priority != Priority.medium)
                                      PriorityChip(priority: habit.priority),
                                    if (habit.status != TaskStatus.notStarted)
                                      ItemStatusChip(
                                        status: isDone
                                            ? TaskStatus.completed
                                            : habit.status,
                                        compact: true,
                                      ),
                                    if (habit.dayPart != DayPart.anytime)
                                      DayPartBadge(
                                        dayPart: habit.dayPart,
                                        compact: true,
                                      ),
                                  ],
                                ),
                                if (habit.attachments.isNotEmpty ||
                                    habit.connectedNoteIds.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  EmbeddedAttachmentsStrip(
                                    attachments: habit.attachments,
                                    connectedNoteIds: habit.connectedNoteIds,
                                    compact: true,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!isDone)
                            IconButton(
                              icon: Icon(
                                Icons.timer_outlined,
                                size: 17,
                                color: primaryColor,
                              ),
                              tooltip:
                                  'Start ${habit.pomodoroMinutes}m Pomodoro',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              onPressed: () {
                                final title = Uri.encodeComponent(habit.title);
                                context.go(
                                  '/focus?mode=pomodoro&title=$title&minutes=${habit.pomodoroMinutes}',
                                );
                              },
                            ),
                          const SizedBox(width: 4),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 96),
                            child: StreakPill(
                              streakDays: _habitStreaks[habitId] ?? 0,
                              bestStreakDays: _habitBestStreaks[habitId],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
