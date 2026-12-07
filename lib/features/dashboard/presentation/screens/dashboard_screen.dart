import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/calm_card.dart';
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
import 'package:orbito/features/assistant/presentation/widgets/audio_briefing_player_sheet.dart';
import 'package:orbito/features/assistant/presentation/widgets/jarvis_console_dialog.dart';
import 'package:orbito/features/assistant/presentation/widgets/voice_capture_sheet.dart';
import 'package:orbito/features/assistant/domain/models/ghost_task.dart';
import 'package:orbito/features/assistant/domain/services/next_best_action_engine.dart';
import 'package:orbito/features/assistant/presentation/widgets/ghost_task_triage_dialog.dart';
import 'package:orbito/features/assistant/presentation/widgets/next_best_action_card.dart';
import 'package:orbito/features/assistant/presentation/widgets/pre_task_dossier_sheet.dart';
import 'package:orbito/features/assistant/presentation/widgets/jarvis_focus_sprint_dialog.dart';
import 'package:orbito/features/goals/data/repositories/goal_repository.dart';
import 'package:orbito/features/habits/data/repositories/habit_repository.dart';
import 'package:orbito/features/knowledge_base/data/repositories/note_repository.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/focus/data/repositories/focus_repository.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/services/focus_alarm_service.dart';
import '../../../../core/services/home_widget_service.dart';
import '../../../../core/services/jarvis_voice_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../shared/widgets/quick_capture_dialog.dart';
import '../../../settings/presentation/widgets/cloud_auth_dialog.dart';
import '../../../settings/presentation/widgets/onboarding_dialog.dart';
import 'package:go_router/go_router.dart';

class DashboardScreen extends StatefulWidget {
  final String? initialAction;

  const DashboardScreen({super.key, this.initialAction});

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

  int _lastWidgetActionSeq = 0;

  @override
  void initState() {
    super.initState();
    _storage = sl<LocalStorageService>();
    FocusAlarmService().isRingingNotifier.addListener(_onAlarmChanged);
    AppPreferencesController().addListener(_onAlarmChanged);
    HomeWidgetService.pendingWidgetActionNotifier.addListener(_onWidgetActionChanged);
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
        _handleInitialAction(widget.initialAction);
      }
    });
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialAction != null && widget.initialAction != oldWidget.initialAction) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleInitialAction(widget.initialAction);
      });
    }
  }

  void _onWidgetActionChanged() {
    final pending = HomeWidgetService.pendingWidgetActionNotifier.value;
    if (pending == null || pending.seq == _lastWidgetActionSeq || !mounted) return;
    _lastWidgetActionSeq = pending.seq;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleInitialAction(pending.action);
    });
  }

  void _handleInitialAction(String? action) {
    if (!mounted || action == null) return;
    if (action == 'jarvis') {
      _openJarvisConsole(autoStartListening: false);
    } else if (action == 'jarvis_listen') {
      _openJarvisConsole(autoStartListening: true);
    } else if (action == 'voice_capture') {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => VoiceCaptureSheet(
          onItemsCommitted: _loadData,
          autoStartListening: true,
        ),
      );
    } else if (action == 'capture') {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => const QuickCaptureDialog(),
      );
    }
  }

  void _onAlarmChanged() {
    if (mounted) _loadData();
  }

  @override
  void dispose() {
    FocusAlarmService().isRingingNotifier.removeListener(_onAlarmChanged);
    AppPreferencesController().removeListener(_onAlarmChanged);
    HomeWidgetService.pendingWidgetActionNotifier.removeListener(_onWidgetActionChanged);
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
    final lastDigestDate = _storage.getPreference('last_eod_digest_date') as String?;

    if (nowMins >= shutdownMins && !_isEveningDone && lastDigestDate != todayStr) {
      await _storage.setPreference('last_eod_digest_date', todayStr);
      if (!mounted) return;

      final doneTasks = _todayTasks.where((t) => t['status'] == TaskStatus.completed.name).length;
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
              Text(digestText, style: const TextStyle(fontSize: 13, height: 1.45)),
              if (tagsList.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: tagsList
                      .map(
                        (tag) => Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(tag, style: const TextStyle(fontSize: 11)),
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () => JarvisVoiceService().speak(digestText),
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

    final activeHabits = allHabits.where((h) => h['is_active'] != false).toList();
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
    });

    HomeWidgetService.syncAllWidgets();
  }

  Future<void> _toggleHabit(String habitId) async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (sl.isRegistered<HabitRepository>()) {
      await sl<HabitRepository>().toggleCompletion(habitId: habitId, dateStr: today);
    } else {
      final existing = _storage.getCompletion(habitId, today);
      if (existing != null) {
        await _storage.removeCompletion(habitId, today);
      } else {
        await _storage.saveCompletion(habitId, today, {
          'id': const Uuid().v4(),
          'habit_id': habitId,
          'completion_date': today,
          'status': 'completed',
          'completed_at': DateTime.now().toIso8601String(),
        });
      }
    }
    _loadData();
  }

  Future<void> _toggleTaskStatus(Map<String, dynamic> task) async {
    final existing = TaskItem.fromMap(task);
    final newStatus = existing.isCompleted ? TaskStatus.notStarted : TaskStatus.completed;
    final updated = existing.copyWith(
      status: newStatus,
      completedAt: newStatus == TaskStatus.completed ? DateTime.now() : null,
      clearCompletedAt: newStatus != TaskStatus.completed,
    );

    if (sl.isRegistered<PlannerRepository>()) {
      await sl<PlannerRepository>().saveTask(updated);
    } else {
      await _storage.saveTask(updated.id, updated.toMap());
    }
    _loadData();
  }

  void _openJarvisConsole({bool autoStartListening = false}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => JarvisConsoleDialog(
        onStateModified: _loadData,
        autoStartListening: autoStartListening,
      ),
    );
  }

  void _openAudioBriefing() {
    final now = DateTime.now();
    final today = DateFormat('yyyy-MM-dd').format(now);
    final allHabits = _storage.getAllHabits().map((h) => Habit.fromMap(h)).toList();
    final allCompletions = _storage.getCompletionsForDate(today).map((c) => HabitCompletion.fromMap(c)).toList();
    final allTasks = _storage.getTasksForDate(today).map((t) => TaskItem.fromMap(t)).toList();
    final allFocus = sl.isRegistered<FocusRepository>()
        ? sl<FocusRepository>().getAllSessions()
        : <FocusSession>[];

    final script = now.hour < 18
        ? VoiceBriefingGenerator.generateMorningBriefing(
            userName: AppPreferencesController().displayName,
            date: now,
            todayTasks: allTasks,
            scheduledHabits: allHabits,
            todayCompletions: allCompletions,
            focusSessions: allFocus,
          )
        : VoiceBriefingGenerator.generateEveningDebrief(
            userName: AppPreferencesController().displayName,
            date: now,
            todayTasks: allTasks,
            scheduledHabits: allHabits,
            todayCompletions: allCompletions,
            notesCreatedToday: _storage
                .getAllNotes()
                .where((n) => (n['created_at']?.toString() ?? '').startsWith(today))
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
      builder: (ctx) => GhostTaskTriageDialog(
        ghostTasks: ghostTasks,
        onTriaged: _loadData,
      ),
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
      builder: (ctx) => JarvisFocusSprintDialog(
        taskTitle: task.title,
        sprintMinutes: task.estimatedDurationMinutes > 0 ? task.estimatedDurationMinutes : 45,
      ),
    );
  }

  Widget _buildSyncStatusBadge(BuildContext context, bool isDark, Color primaryColor) {
    final supabase = sl.isRegistered<SupabaseService>() ? sl<SupabaseService>() : null;
    final syncManager = sl.isRegistered<SyncManager>() ? sl<SyncManager>() : null;
    final isAuthenticated = supabase?.isAuthenticated == true;
    final isRealtime = syncManager?.isRealtimeActive == true;
    final isSyncing = syncManager?.status == SyncStatus.syncing;
    final hasPendingOrError = (syncManager?.pendingQueueCount ?? 0) > 0 ||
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
      bgColor = isDark ? CalmColors.darkPrimaryTint : CalmColors.lightPrimaryTint;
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
        message: isAuthenticated ? 'Cloud Sync & Account Settings' : 'Local-only mode • Tap to Sign In',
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
                decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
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

  Widget _buildJarvisTriggerPill() {
    return InkWell(
      onTap: _openJarvisConsole,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF131815),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF8EAA97).withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: Color(0xFF8EAA97),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: Color(0xFF8EAA97), blurRadius: 6, spreadRadius: 1),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              'JARVIS',
              style: TextStyle(
                color: Color(0xFF8EAA97),
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateStr = DateFormat('EEEE, MMMM d').format(now);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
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
    final completedTasks = _todayTasks.where((t) => t['status'] == TaskStatus.completed.name).length;
    
    final totalItems = totalHabits + totalTasks;
    final completedItems = completedHabits + completedTasks;
    final progress = totalItems > 0 ? (completedItems / totalItems) : 0.0;

    // Top 3 Priorities
    final priorities = _todayTasks.where((t) => t['is_top_priority'] == true).take(3).toList();

    // Advanced Assistant: Next Best Action & Ghost Tasks
    final taskObjects = _todayTasks.map((t) => TaskItem.fromMap(t)).toList();
    final ghostTasks = GhostTaskDetector.detectGhostTasks(taskObjects);
    final nextBestAction = NextBestActionEngine.computeNextBestAction(
      todayTasks: taskObjects,
      currentHour: now.hour,
    );

    return Scaffold(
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
                    Expanded(
                      child: Text(
                        dateStr.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                        ),
                      ),
                    ),
                    _buildJarvisTriggerPill(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.headphones_outlined, size: 19),
                      tooltip: 'Listen to Daily Executive Briefing',
                      onPressed: _openAudioBriefing,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.center_focus_strong_outlined, size: 19),
                      tooltip: 'Focus Centre',
                      onPressed: () => context.go('/focus'),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.settings_outlined, size: 19),
                      tooltip: 'Settings & Profile',
                      onPressed: () => context.go('/settings'),
                    ),
                    const SizedBox(width: 4),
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
                              color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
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
                        _buildJarvisTriggerPill(),
                        const SizedBox(width: 6),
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

              // Prompt to sign in with Email when running Local-Only
              if (!_syncBannerDismissed &&
                  sl.isRegistered<SupabaseService>() &&
                  !sl<SupabaseService>().isAuthenticated) ...[
                CalmCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_off_rounded, size: 18, color: Colors.amber),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Local only • Sign in with email to sync Mobile & Web',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final ok = await CloudAuthDialog.show(context);
                          if (ok && mounted) _loadData();
                        },
                        child: const Text('Sign In', style: TextStyle(fontSize: 12)),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.close, size: 16, color: Colors.grey),
                        onPressed: () => setState(() => _syncBannerDismissed = true),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Smart Personal Assistant Quick Capture Bar
              SmartCaptureBar(
                onSubmit: (val) async {
                  await sl<AssistantRepository>().createFromNaturalLanguage(val);
                  _loadData();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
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
              InkWell(
                onTap: () => context.go('/focus'),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF101612), Color(0xFF1A231D)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF8EAA97).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF8EAA97).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.center_focus_strong, size: 13, color: Color(0xFF8EAA97)),
                                SizedBox(width: 5),
                                Text(
                                  'FOCUS CENTRE',
                                  style: TextStyle(
                                    color: Color(0xFF8EAA97),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          if (_focusStats != null)
                            Text(
                              'LVL ${_focusStats!.rankProfile.level} • ${_focusStats!.rankProfile.rankTitle}',
                              style: const TextStyle(
                                color: Color(0xFFD4A253),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _focusStats != null && _focusStats!.today.sessionCount > 0
                            ? 'Today: ${_focusStats!.today.formattedDuration} • Week: ${_focusStats!.thisWeek.formattedDuration} • Month: ${_focusStats!.thisMonth.formattedDuration}'
                            : 'Choose Pomodoro cycles or Focus On My Own to earn Achievement Tags & XP',
                        style: const TextStyle(color: Color(0xFFE0EBE4), fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => context.go('/focus?mode=pomodoro'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF8EAA97),
                                foregroundColor: const Color(0xFF0C100D),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.timelapse, size: 16),
                              label: const Text('Pomodoro', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => context.go('/focus?mode=customOwn'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFD4A253),
                                side: const BorderSide(color: Color(0xFFD4A253)),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.self_improvement, size: 16),
                              label: const Text('Focus On My Own', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Routine Banner: Morning Startup or Evening Shutdown
              if (!_isMorningDone)
                CalmCard(
                  padding: const EdgeInsets.all(16),
                  backgroundColor: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isDark ? CalmColors.darkPrimaryTint : CalmColors.lightPrimaryTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.wb_sunny_outlined, color: primaryColor, size: 22),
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
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Start', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                )
              else if (!_isEveningDone &&
                  (hour > AppPreferencesController().eveningShutdownTime.hour ||
                      (hour == AppPreferencesController().eveningShutdownTime.hour &&
                          now.minute >= AppPreferencesController().eveningShutdownTime.minute) ||
                      hour >= 18))
                CalmCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: CalmColors.lightLavender.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.nightlight_round, color: CalmColors.lightLavender, size: 22),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'EVENING SHUTDOWN',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8),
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
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Reflect', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              if (_workloadEvaluation != null && _workloadEvaluation!.isOverloaded) ...[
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
                    final now = DateTime.now();
                    final nextSunday = now.add(Duration(days: (7 - now.weekday) % 7));
                    final nextSundayStr = DateFormat('yyyy-MM-dd').format(nextSunday);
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
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Scheduled "${item.note.title}" for Sunday!')),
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
                        const Text(
                          'DAILY PROGRESS',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1),
                        ),
                        Text(
                          '${(progress * 100).toInt()}% Done',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: primaryColor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                        valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$completedHabits of $totalHabits habits completed',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                          ),
                        ),
                        Text(
                          '$completedTasks of $totalTasks tasks finished',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Ghost Task Procrastination Alert Banner
              if (ghostTasks.isNotEmpty) ...[
                const SizedBox(height: 16),
                CalmCard(
                  padding: const EdgeInsets.all(14),
                  backgroundColor: isDark ? const Color(0xFF1E1712) : const Color(0xFFFDF6F0),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.psychology_alt_outlined, color: Colors.amber, size: 20),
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
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text('Triage', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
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
                  onStartSprint: () => _launchFocusSprint(nextBestAction.recommendedTask),
                  onOpenDossier: () => _openDossierSheet(nextBestAction.recommendedTask),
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
                  final part = DayPart.fromHabitIcon(h['icon_name']?.toString());
                  final isDone = _todayCompletions.any((c) => c['habit_id'] == hId);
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
                          child: Icon(currentPart.icon, size: 19, color: accent),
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
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
                          child: const Text('Open', style: TextStyle(fontSize: 12)),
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
                        Icon(Icons.flag_outlined, size: 28, color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted),
                        const SizedBox(height: 8),
                        const Text(
                          'No top priorities selected for today',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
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
                  final isDone = task['status'] == TaskStatus.completed.name;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CalmCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      onTap: () => _toggleTaskStatus(task),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: isDark ? CalmColors.darkPrimaryTint : CalmColors.lightPrimaryTint,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '$idx',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: primaryColor),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  task['title'] ?? '',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    decoration: isDone ? TextDecoration.lineThrough : null,
                                    color: isDone ? Colors.grey : null,
                                  ),
                                ),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (task['estimated_duration_minutes'] != null)
                                      Text(
                                        '${task['estimated_duration_minutes']} min',
                                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                                      ),
                                    if (DayPart.fromTaskDueTime(task['due_time']?.toString()) !=
                                        DayPart.anytime)
                                      DayPartBadge(
                                        dayPart: DayPart.fromTaskDueTime(task['due_time']?.toString()),
                                        compact: true,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          PriorityChip(priority: Priority.fromString(task['priority'])),
                          const SizedBox(width: 4),
                          IconButton(
                            icon: const Icon(Icons.article_outlined, size: 16),
                            tooltip: 'Executive Dossier',
                            visualDensity: VisualDensity.compact,
                            color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                            onPressed: () => _openDossierSheet(TaskItem.fromMap(task)),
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
                  child: const Text('All Habits', style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(height: 8),

              if (_habits.isEmpty)
                CalmCard(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Column(
                      children: [
                        const Icon(Icons.spa_outlined, size: 28, color: Colors.grey),
                        const SizedBox(height: 8),
                        const Text('No habits created yet', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 6),
                        ElevatedButton(
                          onPressed: () => context.go('/habits'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Text('Create your first habit'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ..._habits.map((habit) {
                  final habitId = habit['id'];
                  final isDone = _todayCompletions.any((c) => c['habit_id'] == habitId);
                  final rate = (_habitRates[habitId] ?? 0).toStringAsFixed(0);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: CalmCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                                color: isDone ? primaryColor : (isDark ? CalmColors.darkBorder : CalmColors.lightBorder),
                                width: 1.5,
                              ),
                            ),
                            child: isDone
                                ? Icon(Icons.check, size: 16, color: isDark ? Colors.black : Colors.white)
                                : null,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  habit['title'] ?? '',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    decoration: isDone ? TextDecoration.lineThrough : null,
                                    color: isDone ? Colors.grey : null,
                                  ),
                                ),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      '${habit['category'] ?? 'General'} • $rate% (30d)',
                                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                                    ),
                                    if (DayPart.fromHabitIcon(habit['icon_name']?.toString()) !=
                                        DayPart.anytime)
                                      DayPartBadge(
                                        dayPart: DayPart.fromHabitIcon(habit['icon_name']?.toString()),
                                        compact: true,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          StreakPill(
                            streakDays: _habitStreaks[habitId] ?? 0,
                            bestStreakDays: _habitBestStreaks[habitId],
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
