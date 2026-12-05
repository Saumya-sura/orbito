import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../../../shared/widgets/quick_capture_dialog.dart';
import '../../data/repositories/planner_repository.dart';
import '../../domain/models/task_item.dart';
import '../cubit/planner_cubit.dart';
import '../cubit/planner_state.dart';
import '../widgets/evening_shutdown_dialog.dart';
import '../widgets/morning_startup_dialog.dart';
import '../widgets/task_tile.dart';
import '../../../goals/data/repositories/goal_repository.dart';
import '../../../goals/domain/models/goal.dart';
import '../../../goals/presentation/widgets/goal_card.dart';
import '../../../goals/presentation/widgets/goal_form_dialog.dart';
import '../../../assistant/data/repositories/assistant_repository.dart';
import '../../../assistant/domain/services/assistant_intelligence_engine.dart';
import '../../../assistant/presentation/widgets/smart_capture_bar.dart';
import '../../../assistant/presentation/widgets/workload_reality_banner.dart';
import '../../../assistant/presentation/widgets/weekly_focus_contract_dialog.dart';
import '../../../assistant/presentation/widgets/pre_task_dossier_sheet.dart';
import '../../../knowledge_base/data/repositories/note_repository.dart';

class PlannerScreen extends StatelessWidget {
  final String? routine;
  final String? initialTab;

  const PlannerScreen({super.key, this.routine, this.initialTab});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PlannerCubit(sl<PlannerRepository>())..loadDate(DateTime.now()),
      child: _PlannerView(initialRoutine: routine, initialTab: initialTab),
    );
  }
}

class _PlannerView extends StatefulWidget {
  final String? initialRoutine;
  final String? initialTab;

  const _PlannerView({this.initialRoutine, this.initialTab});

  @override
  State<_PlannerView> createState() => _PlannerViewState();
}

class _PlannerViewState extends State<_PlannerView> with SingleTickerProviderStateMixin {
  late TabController _viewTabController;
  DateTime _currentDate = DateTime.now();
  bool _showTimeBlocks = false;
  DayPart? _selectedDayPartFilter;
  final Set<DayPart> _collapsedStacks = {};
  late GoalRepository _goalRepo;
  List<Goal> _goals = [];

  @override
  void initState() {
    super.initState();
    final initialIndex = switch (widget.initialTab) {
      'goals' => 1,
      'calendar' => 2,
      _ => 0,
    };
    _viewTabController = TabController(length: 3, vsync: this, initialIndex: initialIndex);
    _goalRepo = sl<GoalRepository>();
    _loadGoals();
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.addListener(_onRemoteSync);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialRoutine == 'morning') {
        _openMorningStartup();
      } else if (widget.initialRoutine == 'evening') {
        _openEveningShutdown();
      }
    });
  }

  void _onRemoteSync() {
    if (!mounted) return;
    _loadGoals();
    context.read<PlannerCubit>().loadDate(_currentDate);
  }

  void _loadGoals() {
    setState(() {
      _goals = _goalRepo.getAllGoals();
    });
  }

  @override
  void dispose() {
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.removeListener(_onRemoteSync);
    }
    _viewTabController.dispose();
    super.dispose();
  }

  void _setDate(DateTime date) {
    setState(() => _currentDate = date);
    context.read<PlannerCubit>().loadDate(date);
  }

  void _openMorningStartup() {
    final state = context.read<PlannerCubit>().state;
    if (state is! PlannerLoaded) return;

    showDialog(
      context: context,
      builder: (ctx) => MorningStartupDialog(
        unfinishedYesterday: state.unfinishedYesterdayTasks,
        todayTasks: state.tasksForDate,
        onReschedule: (taskId, newDate) {
          context.read<PlannerCubit>().rescheduleTask(taskId, newDate);
        },
        onUpdateTask: (updatedTask) {
          context.read<PlannerCubit>().saveTask(updatedTask);
        },
        onComplete: (startup) {
          context.read<PlannerCubit>().completeMorningStartup(startup);
        },
      ),
    );
  }

  void _openEveningShutdown() {
    final state = context.read<PlannerCubit>().state;
    if (state is! PlannerLoaded) return;

    showDialog(
      context: context,
      builder: (ctx) => EveningShutdownDialog(
        completedToday: state.tasksForDate.where((t) => t.isCompleted).toList(),
        incompleteToday: state.tasksForDate.where((t) => !t.isCompleted).toList(),
        onComplete: (shutdown) {
          context.read<PlannerCubit>().completeEveningShutdown(shutdown);
        },
      ),
    );
  }

  void _openAddTask(BuildContext context, {DayPart? initialDayPart}) {
    final cubit = context.read<PlannerCubit>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => QuickCaptureDialog(initialDayPart: initialDayPart),
    ).then((_) {
      if (mounted) cubit.loadDate(_currentDate);
    });
  }

  void _assignTaskDayPart(BuildContext context, TaskItem task, DayPart part) {
    context.read<PlannerCubit>().saveTask(
          task.copyWith(
            dayPart: part,
            clearDueTime: part == DayPart.anytime,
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

  void _openCreateGoal(GoalTimeframe tf) async {
    final newGoal = await showDialog<Goal>(
      context: context,
      builder: (ctx) => GoalFormDialog(defaultTimeframe: tf),
    );
    if (newGoal != null) {
      await _goalRepo.saveGoal(newGoal);
      _loadGoals();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Planner & Goals'),
        bottom: TabBar(
          controller: _viewTabController,
          labelColor: primaryColor,
          indicatorColor: primaryColor,
          tabs: const [
            Tab(text: 'Daily Plan'),
            Tab(text: 'Goals & Sprints'),
            Tab(text: 'Monthly Calendar'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.wb_sunny_outlined),
            tooltip: 'Morning Startup',
            onPressed: _openMorningStartup,
          ),
          IconButton(
            icon: const Icon(Icons.nightlight_outlined),
            tooltip: 'Evening Shutdown',
            onPressed: _openEveningShutdown,
          ),
          if (MediaQuery.sizeOf(context).width < 800) ...[
            IconButton(
              icon: const Icon(Icons.center_focus_strong_outlined),
              tooltip: 'Focus Centre',
              onPressed: () => context.go('/focus'),
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: 'Settings & Profile',
              onPressed: () => context.go('/settings'),
            ),
          ],
        ],
      ),
      body: TabBarView(
        controller: _viewTabController,
        children: [
          // Tab 1: Daily Plan
          _buildDailyView(primaryColor, isDark),
          // Tab 2: Weekly Goals
          _buildWeeklyGoalsView(primaryColor),
          // Tab 3: Monthly Calendar & Goals
          _buildMonthlyCalendarView(primaryColor, isDark),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (_viewTabController.index == 0) {
            _openAddTask(context);
          } else if (_viewTabController.index == 1) {
            _openCreateGoal(GoalTimeframe.weekly);
          } else {
            _openCreateGoal(GoalTimeframe.monthly);
          }
        },
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildDailyView(Color primaryColor, bool isDark) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    final isToday = _currentDate.year == today.year && _currentDate.month == today.month && _currentDate.day == today.day;
    final isTomorrow = _currentDate.year == tomorrow.year && _currentDate.month == tomorrow.month && _currentDate.day == tomorrow.day;

    return BlocBuilder<PlannerCubit, PlannerState>(
      builder: (context, state) {
        if (state is PlannerLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state is PlannerError) {
          return Center(child: Text('Error: ${state.message}'));
        }

        if (state is PlannerLoaded) {
          final tasks = state.tasksForDate;
          final top3 = state.topPriorities;
          final regular = state.regularTasks;

          final isMobile = MediaQuery.sizeOf(context).width < 800;
          return ListView(
            padding: EdgeInsets.fromLTRB(20, 16, 20, isMobile ? 96 : 32),
            children: [
              // Segmented Day Selector: [Today] [Tomorrow] [Date Picker]
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Today')),
                      selected: isToday,
                      onSelected: (sel) {
                        if (sel) _setDate(today);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Tomorrow')),
                      selected: isTomorrow,
                      onSelected: (sel) {
                        if (sel) _setDate(tomorrow);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    icon: const Icon(Icons.event, size: 20),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _currentDate,
                        firstDate: DateTime.now().subtract(const Duration(days: 90)),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) _setDate(picked);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Smart Assistant Quick Capture Bar
              SmartCaptureBar(
                onSubmit: (val) async {
                  await sl<AssistantRepository>().createFromNaturalLanguage(val);
                  if (mounted) {
                    context.read<PlannerCubit>().loadDate(_currentDate);
                  }
                },
              ),
              const SizedBox(height: 16),

              // Workload Reality Check Banner
              if (isToday) ...[
                Builder(
                  builder: (_) {
                    final workload = AssistantIntelligenceEngine.evaluateMorningWorkload(todayTasks: tasks);
                    if (workload.isOverloaded) {
                      return WorkloadRealityBanner(
                        evaluation: workload,
                        onTriage: _openMorningStartup,
                      );
                    }
                    return const SizedBox();
                  },
                ),
              ],

              // Routine Banner
              if (isToday)
                CalmCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      InkWell(
                        onTap: _openMorningStartup,
                        child: Row(
                          children: [
                            Icon(
                              state.morningStartup?.isCompleted == true ? Icons.check_circle : Icons.circle_outlined,
                              color: state.morningStartup?.isCompleted == true ? primaryColor : Colors.grey,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            const Text('Morning Startup', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 20, color: Colors.grey.withOpacity(0.3)),
                      InkWell(
                        onTap: _openEveningShutdown,
                        child: Row(
                          children: [
                            Icon(
                              state.eveningShutdown?.isCompleted == true ? Icons.check_circle : Icons.circle_outlined,
                              color: state.eveningShutdown?.isCompleted == true ? CalmColors.lightLavender : Colors.grey,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            const Text('Evening Shutdown', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // Top 3 Priorities vs Time-Blocking View Switcher
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _showTimeBlocks = false),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: !_showTimeBlocks
                              ? primaryColor.withValues(alpha: 0.14)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: !_showTimeBlocks
                                ? primaryColor
                                : Colors.grey.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.checklist_rounded,
                                size: 15,
                                color: !_showTimeBlocks ? primaryColor : Colors.grey),
                            const SizedBox(width: 6),
                            Text(
                              'Checklist',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: !_showTimeBlocks ? primaryColor : Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _showTimeBlocks = true),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _showTimeBlocks
                              ? primaryColor.withValues(alpha: 0.14)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _showTimeBlocks
                                ? primaryColor
                                : Colors.grey.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.view_timeline_outlined,
                                size: 15,
                                color: _showTimeBlocks ? primaryColor : Colors.grey),
                            const SizedBox(width: 6),
                            Text(
                              'Time Blocks',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _showTimeBlocks ? primaryColor : Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (_showTimeBlocks)
                _buildTimeBlocksView(tasks, primaryColor, isDark)
              else ...[
                // Top 3 Priorities
                if (top3.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('TOP 3 PRIORITIES', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
                      Text('${top3.where((t) => t.isCompleted).length} of ${top3.length} completed', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...top3.map((task) => TaskTile(
                        task: task,
                        onToggle: () => context.read<PlannerCubit>().toggleTaskStatus(task),
                        onToggleSubtask: (subId) => context.read<PlannerCubit>().toggleSubtask(task, subId),
                        onMoveToTomorrow: () => context.read<PlannerCubit>().rescheduleToTomorrow(task.id),
                        onDelete: () => context.read<PlannerCubit>().deleteTask(task.id),
                        onOpenDossier: () => _openDossierSheet(task),
                        onFocusTask: () => _focusTask(task),
                        onScheduleTime: () => _pickTaskTimeBlock(task),
                        onAssignDayPart: (part) => _assignTaskDayPart(context, task, part),
                      )),
                  const SizedBox(height: 16),
                ],

                // Scheduled Tasks + Time-of-Day Stacks
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'DAY FLOW • MORNING TO NIGHT',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text('${state.completedCount} of ${state.totalCount} done', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
                const SizedBox(height: 10),

                // Time-of-Day Filter Bar
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('All (${regular.length})'),
                          selected: _selectedDayPartFilter == null,
                          onSelected: (_) => setState(() => _selectedDayPartFilter = null),
                        ),
                      ),
                      ...DayPart.ordered.map((part) {
                        final count = regular.where((t) => t.dayPart == part).length;
                        final isSelected = _selectedDayPartFilter == part;
                        final accent = part.accentColor(isDark);
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            avatar: Icon(
                              part.icon,
                              size: 14,
                              color: isSelected ? Colors.white : accent,
                            ),
                            label: Text(
                              '${part.shortLabel} ($count)',
                              style: TextStyle(color: isSelected ? Colors.white : null),
                            ),
                            selected: isSelected,
                            selectedColor: accent,
                            onSelected: (_) => setState(() {
                              _selectedDayPartFilter = isSelected ? null : part;
                            }),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                if (tasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.checklist, size: 40, color: Colors.grey.withValues(alpha: 0.5)),
                          const SizedBox(height: 12),
                          Text(
                            isTomorrow ? 'No tasks planned for tomorrow yet.' : 'No tasks scheduled for this day.',
                            style: const TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            onPressed: () => _openAddTask(context, initialDayPart: _selectedDayPartFilter),
                            style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                            icon: const Icon(Icons.add, size: 16),
                            label: Text(_selectedDayPartFilter != null
                                ? 'Add to ${_selectedDayPartFilter!.displayName}'
                                : 'Add Task'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...() {
                    final currentPart = DayPart.current();
                    final partsToRender = _selectedDayPartFilter != null
                        ? [_selectedDayPartFilter!]
                        : [
                            ...DayPart.timeWindows,
                            if (regular.any((t) => t.dayPart == DayPart.anytime))
                              DayPart.anytime,
                          ];

                    return partsToRender.map((part) {
                      final blockTasks =
                          regular.where((t) => t.dayPart == part).toList();
                      final doneCount =
                          blockTasks.where((t) => t.isCompleted).length;
                      final plannedMins = blockTasks.fold<int>(
                          0, (sum, t) => sum + t.estimatedDurationMinutes);
                      final isNow = part == currentPart && !isTomorrow;
                      final isCollapsed = _collapsedStacks.contains(part);
                      final accent = part.accentColor(isDark);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => setState(() {
                                if (isCollapsed) {
                                  _collapsedStacks.remove(part);
                                } else {
                                  _collapsedStacks.add(part);
                                }
                              }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isNow
                                        ? accent.withValues(alpha: 0.6)
                                        : accent.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(part.icon, size: 17, color: accent),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  '${part.displayName} Block',
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (isNow) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 5,
                                                    vertical: 1,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: accent,
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: const Text(
                                                    'NOW',
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.w800,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          Text(
                                            blockTasks.isEmpty
                                                ? '${part.timeRangeLabel} • Open block'
                                                : '${part.timeRangeLabel} • $doneCount/${blockTasks.length} done • ${plannedMins}m',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Add task to ${part.displayName}',
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(Icons.add_circle_outline_rounded, size: 18, color: accent),
                                      onPressed: () => _openAddTask(
                                        context,
                                        initialDayPart: part,
                                      ),
                                    ),
                                    if (blockTasks.isNotEmpty)
                                      Icon(
                                        isCollapsed
                                            ? Icons.expand_more_rounded
                                            : Icons.expand_less_rounded,
                                        size: 18,
                                        color: Colors.grey,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            if (!isCollapsed && blockTasks.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              ...blockTasks.map((task) => TaskTile(
                                    task: task,
                                    onToggle: () => context.read<PlannerCubit>().toggleTaskStatus(task),
                                    onToggleSubtask: (subId) => context.read<PlannerCubit>().toggleSubtask(task, subId),
                                    onMoveToTomorrow: () => context.read<PlannerCubit>().rescheduleToTomorrow(task.id),
                                    onDelete: () => context.read<PlannerCubit>().deleteTask(task.id),
                                    onOpenDossier: () => _openDossierSheet(task),
                                    onFocusTask: () => _focusTask(task),
                                    onScheduleTime: () => _pickTaskTimeBlock(task),
                                    onAssignDayPart: (newPart) => _assignTaskDayPart(context, task, newPart),
                                  )),
                            ],
                          ],
                        ),
                      );
                    }).toList();
                  }(),
              ],
            ],
          );
        }

        return const SizedBox();
      },
    );
  }

  void _focusTask(TaskItem task) {
    final encodedTitle = Uri.encodeComponent(task.title);
    context.go('/focus?mode=pomodoro&taskId=${task.id}&title=$encodedTitle');
  }

  Future<void> _pickTaskTimeBlock(TaskItem task) async {
    final initial = _parseDueHourMinute(task.dueTime) ?? const TimeOfDay(hour: 9, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    final hhmm = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    await sl<PlannerRepository>().saveTask(task.copyWith(dueTime: hhmm));
    if (mounted) {
      context.read<PlannerCubit>().loadDate(_currentDate);
    }
  }

  static TimeOfDay? _parseDueHourMinute(String? due) {
    if (due == null || due.trim().isEmpty) return null;
    final lower = due.trim().toLowerCase();
    final m = RegExp(r'^(\d{1,2})(?::(\d{2}))?(?:\s*(am|pm))?$').firstMatch(lower);
    if (m != null && (m.group(2) != null || m.group(3) != null)) {
      var h = int.tryParse(m.group(1)!) ?? 9;
      final min = int.tryParse(m.group(2) ?? '0') ?? 0;
      final ampm = m.group(3);
      if (ampm == 'pm' && h < 12) h += 12;
      if (ampm == 'am' && h == 12) h = 0;
      return TimeOfDay(hour: h.clamp(0, 23), minute: min.clamp(0, 59));
    }
    return null;
  }

  Widget _buildTimeBlocksView(List<TaskItem> tasks, Color primaryColor, bool isDark) {
    final Map<int, List<TaskItem>> byHour = {};
    final List<TaskItem> unscheduled = [];

    for (final t in tasks) {
      final parsed = _parseDueHourMinute(t.dueTime);
      if (parsed == null) {
        unscheduled.add(t);
      } else {
        byHour.putIfAbsent(parsed.hour, () => []).add(t);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (unscheduled.isNotEmpty) ...[
          const Text(
            'UNSCHEDULED BACKLOG (TAP CLOCK TO BLOCK)',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          ...unscheduled.map(
            (t) => CalmCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            decoration: t.isCompleted ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        Text('${t.estimatedDurationMinutes}m estimate',
                            style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.schedule, size: 18),
                    tooltip: 'Assign Time Block',
                    onPressed: () => _pickTaskTimeBlock(t),
                  ),
                  if (!t.isCompleted)
                    IconButton(
                      icon: Icon(Icons.play_circle_outline, size: 19, color: primaryColor),
                      tooltip: 'Focus on Task',
                      onPressed: () => _focusTask(t),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        const Text(
          'DAILY TIME BLOCKS (06:00 – 22:00)',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: Colors.grey),
        ),
        const SizedBox(height: 8),
        for (int hour = 6; hour <= 22; hour++)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: (byHour[hour]?.isNotEmpty ?? false)
                  ? primaryColor.withValues(alpha: 0.08)
                  : (isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset).withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: (byHour[hour]?.isNotEmpty ?? false)
                    ? primaryColor.withValues(alpha: 0.35)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 52,
                  child: Text(
                    '${hour.toString().padLeft(2, '0')}:00',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: (byHour[hour]?.isNotEmpty ?? false) ? primaryColor : Colors.grey,
                    ),
                  ),
                ),
                Expanded(
                  child: (byHour[hour] == null || byHour[hour]!.isEmpty)
                      ? const Text('Open focus slot',
                          style: TextStyle(fontSize: 11, color: Colors.grey))
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: byHour[hour]!.map((t) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${t.title} (${t.estimatedDurationMinutes}m)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        decoration: t.isCompleted ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => _pickTaskTimeBlock(t),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 4),
                                      child: Icon(Icons.schedule, size: 15, color: Colors.grey),
                                    ),
                                  ),
                                  if (!t.isCompleted)
                                    InkWell(
                                      onTap: () => _focusTask(t),
                                      child: Padding(
                                        padding: const EdgeInsets.only(left: 4),
                                        child: Icon(Icons.play_circle_filled, size: 17, color: primaryColor),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildWeeklyGoalsView(Color primaryColor) {
    final weekly = _goals.where((g) => g.timeframe == GoalTimeframe.weekly).toList();
    final custom = _goals.where((g) => g.timeframe == GoalTimeframe.custom).toList();
    final isMobile = MediaQuery.sizeOf(context).width < 800;

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, isMobile ? 96 : 32),
      children: [
        // Smart Assistant Sunday Focus Contract Card
        CalmCard(
          padding: const EdgeInsets.all(14),
          backgroundColor: CalmColors.lightLavender.withValues(alpha: 0.1),
          borderColor: CalmColors.lightLavender.withValues(alpha: 0.4),
          child: Row(
            children: [
              const Icon(Icons.workspace_premium_outlined, color: CalmColors.lightLavender, size: 24),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SUNDAY FOCUS CONTRACT',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8, color: CalmColors.lightLavender),
                    ),
                    Text(
                      'Assistant draft: 3 non-negotiable strategic anchors for the week.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  final contract = sl<AssistantRepository>().getWeeklyFocusContract();
                  showDialog(
                    context: context,
                    builder: (ctx) => WeeklyFocusContractDialog(
                      contract: contract,
                      onApprove: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Weekly Focus Contract approved! Strategic focus locked in.'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: CalmColors.lightLavender,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Review', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            const Expanded(
              child: Text(
                'CUSTOM-DAY GOALS (10D, 15D, ANY SPAN)',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: () => _openCreateGoal(GoalTimeframe.custom),
              style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
              icon: const Icon(Icons.bolt_rounded, size: 14),
              label: const Text('New N-Day Goal', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (custom.isEmpty)
          CalmCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Set flexible 10-day, 15-day, or custom deadline sprint goals alongside weekly and monthly goals.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
                TextButton(
                  onPressed: () => _openCreateGoal(GoalTimeframe.custom),
                  child: const Text('Create'),
                ),
              ],
            ),
          )
        else
          ...custom.map((g) => GoalCard(
                goal: g,
                onToggleMilestone: (mId) async {
                  await _goalRepo.toggleMilestone(g.id, mId);
                  _loadGoals();
                },
                onEdit: () async {
                  final updated = await showDialog<Goal>(context: context, builder: (ctx) => GoalFormDialog(goal: g));
                  if (updated != null) {
                    await _goalRepo.saveGoal(updated);
                    _loadGoals();
                  }
                },
                onDelete: () async {
                  await _goalRepo.deleteGoal(g.id);
                  _loadGoals();
                },
              )),
        const SizedBox(height: 20),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'WEEKLY OBJECTIVES & TARGETS',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => _openCreateGoal(GoalTimeframe.weekly),
              style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
              icon: const Icon(Icons.add, size: 14),
              label: const Text('Add Weekly', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (weekly.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text('No weekly goals defined. Set 2-3 key outcomes for this week!', style: TextStyle(color: Colors.grey)),
            ),
          )
        else
          ...weekly.map((g) => GoalCard(
                goal: g,
                onToggleMilestone: (mId) async {
                  await _goalRepo.toggleMilestone(g.id, mId);
                  _loadGoals();
                },
                onEdit: () async {
                  final updated = await showDialog<Goal>(context: context, builder: (ctx) => GoalFormDialog(goal: g));
                  if (updated != null) {
                    await _goalRepo.saveGoal(updated);
                    _loadGoals();
                  }
                },
                onDelete: () async {
                  await _goalRepo.deleteGoal(g.id);
                  _loadGoals();
                },
              )),
      ],
    );
  }

  Widget _buildMonthlyCalendarView(Color primaryColor, bool isDark) {
    final monthly = _goals.where((g) => g.timeframe == GoalTimeframe.monthly).toList();
    final isMobile = MediaQuery.sizeOf(context).width < 800;

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, isMobile ? 96 : 32),
      children: [
        // Monthly Calendar
        CalmCard(
          padding: const EdgeInsets.all(12),
          child: TableCalendar(
            firstDay: DateTime.now().subtract(const Duration(days: 365)),
            lastDay: DateTime.now().add(const Duration(days: 365)),
            focusedDay: _currentDate,
            currentDay: DateTime.now(),
            selectedDayPredicate: (day) => isSameDay(_currentDate, day),
            onDaySelected: (selectedDay, _) {
              _setDate(selectedDay);
              _viewTabController.animateTo(0); // switch to daily view
            },
            calendarStyle: CalendarStyle(
              todayDecoration: BoxDecoration(
                color: primaryColor.withOpacity(0.3),
                shape: BoxShape.circle,
              ),
              selectedDecoration: BoxDecoration(
                color: primaryColor,
                shape: BoxShape.circle,
              ),
            ),
            headerStyle: const HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
            ),
          ),
        ),
        const SizedBox(height: 20),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('MONTHLY OBJECTIVES', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
            ElevatedButton.icon(
              onPressed: () => _openCreateGoal(GoalTimeframe.monthly),
              style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
              icon: const Icon(Icons.add, size: 14),
              label: const Text('Add Goal', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (monthly.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Center(
              child: Text('No monthly goals defined yet.', style: TextStyle(color: Colors.grey)),
            ),
          )
        else
          ...monthly.map((g) => GoalCard(
                goal: g,
                onToggleMilestone: (mId) async {
                  await _goalRepo.toggleMilestone(g.id, mId);
                  _loadGoals();
                },
                onEdit: () async {
                  final updated = await showDialog<Goal>(context: context, builder: (ctx) => GoalFormDialog(goal: g));
                  if (updated != null) {
                    await _goalRepo.saveGoal(updated);
                    _loadGoals();
                  }
                },
                onDelete: () async {
                  await _goalRepo.deleteGoal(g.id);
                  _loadGoals();
                },
              )),
      ],
    );
  }
}
