import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/services/global_undo_service.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/android_item_reminder_section.dart';
import '../../../../shared/widgets/attachment_research_section.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/day_part_kanban_board.dart';
import '../../../../shared/widgets/orbito_ambient_canvas.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../../../../shared/widgets/quick_capture_dialog.dart';
import '../../../../shared/widgets/ticket_keyboard_navigator.dart';
import '../../data/repositories/planner_repository.dart';
import '../../domain/models/task_item.dart';
import '../cubit/planner_cubit.dart';
import '../cubit/planner_state.dart';
import '../widgets/evening_shutdown_dialog.dart';
import '../widgets/morning_startup_dialog.dart';
import '../widgets/planner_jira_and_timeline_views.dart';
import '../widgets/planner_power_sheets.dart';
import '../widgets/task_edit_sheet.dart';
import '../widgets/task_tile.dart';
import '../../../goals/domain/services/goal_progress_linker.dart';
import '../../../habits/data/repositories/habit_repository.dart';
import '../../../habits/domain/models/habit_completion.dart';
import '../../../habits/presentation/cubit/habits_state.dart';
import '../../../goals/data/repositories/goal_repository.dart';
import '../../../goals/domain/models/goal.dart';
import '../../../goals/domain/models/goal_milestone.dart';
import '../../../goals/presentation/widgets/goal_card.dart';
import '../../../goals/presentation/widgets/goal_form_dialog.dart';
import '../../../goals/presentation/widgets/goals_momentum_banner.dart';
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
  String _dailyViewMode = 'checklist'; // 'checklist', 'stack', 'board', 'status', 'week', 'timeline', 'someday'
  DayPart? _selectedDayPartFilter;
  final Set<DayPart> _collapsedStacks = {};
  bool _showSplitReference = false;
  DateTime _selectedCalendarDay = DateTime.now();
  late GoalRepository _goalRepo;
  List<Goal> _goals = [];
  String? _selectedTaskId;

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
        onDropTask: (taskId) {
          context.read<PlannerCubit>().deleteTask(taskId);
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

  void _openAddTask(
    BuildContext context, {
    DayPart? initialDayPart,
    DateTime? initialDate,
  }) {
    final cubit = context.read<PlannerCubit>();
    final targetDate = initialDate ?? _currentDate;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => QuickCaptureDialog(
        initialDayPart: initialDayPart,
        initialDate: targetDate,
      ),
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

  List<TaskItem> _keyboardVisibleTasks(PlannerLoaded state) {
    if (_dailyViewMode == 'board') {
      return [
        for (final part in DayPart.ordered)
          ...state.orderedTasks.where((t) => t.dayPart == part),
      ];
    }
    if (_dailyViewMode == 'status') {
      return [
        for (final status in TaskStatus.values)
          ...state.orderedTasks.where((t) => t.status == status),
      ];
    }
    if (_dailyViewMode == 'checklist') {
      const checklistOrder = [
        DayPart.morning,
        DayPart.afternoon,
        DayPart.evening,
        DayPart.night,
        DayPart.anytime,
      ];
      final parts = _selectedDayPartFilter != null
          ? [_selectedDayPartFilter!]
          : checklistOrder;
      return [
        ...state.topPriorities,
        for (final part in parts)
          ...state.regularTasks.where((t) => t.dayPart == part),
      ];
    }
    return state.orderedTasks;
  }

  TaskItem? _resolveSelectedTask() {
    final cubitState = context.read<PlannerCubit>().state;
    if (cubitState is! PlannerLoaded) return null;
    return TicketKeyboardShortcutsScope.findSelectedItem<TaskItem>(
      items: _keyboardVisibleTasks(cubitState),
      idOf: (t) => t.id,
      currentId: _selectedTaskId,
    );
  }

  void _stepTaskSelection(int delta) {
    final cubitState = context.read<PlannerCubit>().state;
    if (cubitState is! PlannerLoaded) return;
    final nextId = TicketKeyboardShortcutsScope.stepSelectionId<TaskItem>(
      items: _keyboardVisibleTasks(cubitState),
      idOf: (t) => t.id,
      currentId: _selectedTaskId,
      delta: delta,
    );
    if (nextId != null && nextId != _selectedTaskId) {
      setState(() => _selectedTaskId = nextId);
    }
  }

  void _toggleSelectedTask() {
    final task = _resolveSelectedTask();
    if (task != null) {
      context.read<PlannerCubit>().toggleTaskStatus(task);
    }
  }

  Future<void> _moveSelectedTask() async {
    final task = _resolveSelectedTask();
    if (task == null) return;
    final picked = await showDayPartQuickMoveDialog(
      context,
      itemTitle: task.title,
      currentPart: task.dayPart,
    );
    if (picked != null && mounted) {
      _assignTaskDayPart(context, task, picked);
    }
  }

  void _focusSelectedTask() {
    final task = _resolveSelectedTask();
    if (task != null) {
      _focusTask(task);
    }
  }

  void _reorderSelectedTask(int delta) {
    final task = _resolveSelectedTask();
    if (task != null) {
      context.read<PlannerCubit>().stepTaskOrderInLane(
            task,
            delta,
            separateTopPriority: _dailyViewMode == 'checklist',
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return TicketKeyboardShortcutsScope(
      isEnabled: () => _viewTabController.index == 0,
      onStepSelection: _stepTaskSelection,
      onReorderSelected: _reorderSelectedTask,
      onToggleSelected: _toggleSelectedTask,
      onMoveSelected: _moveSelectedTask,
      onFocusSelected: _focusSelectedTask,
      child: Scaffold(
      backgroundColor: context.orbitoScaffoldBg,
      appBar: AppBar(
        title: const Text(
          'Planner & Goals',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        bottom: TabBar(
          controller: _viewTabController,
          labelColor: primaryColor,
          indicatorColor: primaryColor,
          labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          tabs: const [
            Tab(text: 'Daily Plan'),
            Tab(text: 'Goals'),
            Tab(text: 'Calendar'),
          ],
        ),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 960)
            IconButton(
              icon: Icon(
                _showSplitReference
                    ? Icons.vertical_split_rounded
                    : Icons.vertical_split_outlined,
                color: _showSplitReference ? primaryColor : null,
              ),
              tooltip: 'Split Reference Workspace (Goal / Note)',
              onPressed: () =>
                  setState(() => _showSplitReference = !_showSplitReference),
            ),
          if (MediaQuery.sizeOf(context).width >= 540) ...[
            IconButton(
              icon: const Icon(Icons.cleaning_services_outlined),
              tooltip: 'Spring Clean Stale Backlog',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => SpringCleanBroomDialog(
                    onChanged: () {
                      if (mounted) {
                        context.read<PlannerCubit>().loadDate(_currentDate);
                        _loadGoals();
                      }
                    },
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.print_outlined),
              tooltip: 'Print-Clean Daily Agenda',
              onPressed: () {
                final st = context.read<PlannerCubit>().state;
                final dayTasks = st is PlannerLoaded ? st.tasksForDate : <TaskItem>[];
                showDialog(
                  context: context,
                  builder: (_) => PrintableDailyAgendaDialog(
                    date: _currentDate,
                    tasks: dayTasks,
                    activeGoals: _goals.where((g) => g.status == GoalStatus.active).toList(),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.collections_bookmark_outlined),
              tooltip: 'Day & Week Blueprints',
              onPressed: () => _openBlueprintsSheet(context),
            ),
          ] else
            PopupMenuButton<String>(
              tooltip: 'Planner Tools & Routines',
              iconSize: 21,
              padding: EdgeInsets.zero,
              onSelected: (v) {
                if (v == 'morning') {
                  _openMorningStartup();
                } else if (v == 'evening') {
                  _openEveningShutdown();
                } else if (v == 'broom') {
                  showDialog(
                    context: context,
                    builder: (_) => SpringCleanBroomDialog(
                      onChanged: () {
                        if (mounted) {
                          context.read<PlannerCubit>().loadDate(_currentDate);
                          _loadGoals();
                        }
                      },
                    ),
                  );
                } else if (v == 'print') {
                  final st = context.read<PlannerCubit>().state;
                  final dayTasks = st is PlannerLoaded ? st.tasksForDate : <TaskItem>[];
                  showDialog(
                    context: context,
                    builder: (_) => PrintableDailyAgendaDialog(
                      date: _currentDate,
                      tasks: dayTasks,
                      activeGoals: _goals.where((g) => g.status == GoalStatus.active).toList(),
                    ),
                  );
                } else if (v == 'blueprints') {
                  _openBlueprintsSheet(context);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'morning',
                  child: Text('Morning Startup'),
                ),
                PopupMenuItem(
                  value: 'evening',
                  child: Text('Evening Shutdown'),
                ),
                PopupMenuItem(
                  value: 'blueprints',
                  child: Text('Day & Week Blueprints'),
                ),
                PopupMenuItem(
                  value: 'broom',
                  child: Text('Spring Clean Backlog'),
                ),
                PopupMenuItem(
                  value: 'print',
                  child: Text('Print-Clean Daily Agenda'),
                ),
              ],
            ),
          if (MediaQuery.sizeOf(context).width >= 480) ...[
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
          ],
          if (MediaQuery.sizeOf(context).width < 800) ...[
            IconButton(
              icon: const Icon(Icons.center_focus_strong_outlined),
              tooltip: 'Focus Centre',
              visualDensity: VisualDensity.compact,
              onPressed: () => context.go('/focus'),
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: 'Settings & Profile',
              visualDensity: VisualDensity.compact,
              onPressed: () => context.go('/settings'),
            ),
          ],
        ],
      ),
      body: Row(
        children: [
          Expanded(
            child: TabBarView(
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
          ),
          if (_showSplitReference && MediaQuery.sizeOf(context).width >= 960)
            SplitWorkspaceDock(
              goals: _goals,
              onClose: () => setState(() => _showSplitReference = false),
            ),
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
                defaultDate: _currentDate,
                onSubmit: (val) async {
                  final cubit = context.read<PlannerCubit>();
                  if (val.trim().isNotEmpty) {
                    await sl<AssistantRepository>().createFromNaturalLanguage(
                      val,
                      defaultPlannedDate: _currentDate,
                    );
                  }
                  if (mounted) {
                    cubit.loadDate(_currentDate);
                  }
                },
              ),
              const SizedBox(height: 12),

              // Daily Goal Achievement Pulse Strip
              DailyGoalsPulseStrip(
                goals: _goals,
                onOpenGoalsTab: () => _viewTabController.animateTo(1),
                onQuickCheckInOrStep: (g) async {
                  if (g.hasNumericTarget) {
                    await _goalRepo.incrementNumericTarget(g.id, 1);
                  } else {
                    await _goalRepo.toggleCheckInDate(g.id);
                  }
                  _loadGoals();
                },
              ),
              const SizedBox(height: 4),

              // Workload Reality Check Banner (respecting Weekday vs Weekend Auto-Profile)
              if (isToday) ...[
                Builder(
                  builder: (_) {
                    final cap = AppPreferencesController().effectiveDailyCapacityHours(_currentDate);
                    final workload = AssistantIntelligenceEngine.evaluateMorningWorkload(
                      todayTasks: tasks,
                      historicalCapacityHours: cap,
                    );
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
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: _openMorningStartup,
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  state.morningStartup?.isCompleted == true ? Icons.check_circle : Icons.circle_outlined,
                                  color: state.morningStartup?.isCompleted == true ? primaryColor : Colors.grey,
                                  size: 17,
                                ),
                                const SizedBox(width: 5),
                                const Flexible(
                                  child: Text(
                                    'Morning Startup',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Container(width: 1, height: 20, color: Colors.grey.withValues(alpha: 0.3)),
                      Expanded(
                        child: InkWell(
                          onTap: _openEveningShutdown,
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  state.eveningShutdown?.isCompleted == true ? Icons.check_circle : Icons.circle_outlined,
                                  color: state.eveningShutdown?.isCompleted == true ? CalmColors.lightLavender : Colors.grey,
                                  size: 17,
                                ),
                                const SizedBox(width: 5),
                                const Flexible(
                                  child: Text(
                                    'Evening Shutdown',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // Checklist vs Jira Day Board vs 7-Day Week Grid vs Timeline vs Someday
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _modeSwitchButton('checklist', 'Checklist', Icons.checklist_rounded, primaryColor),
                    const SizedBox(width: 6),
                    _modeSwitchButton('stack', 'Priority Stack', Icons.layers_rounded, primaryColor),
                    const SizedBox(width: 6),
                    _modeSwitchButton('board', 'Day Board', Icons.view_kanban_outlined, primaryColor),
                    const SizedBox(width: 6),
                    _modeSwitchButton('status', 'Status Board', Icons.view_column_rounded, primaryColor),
                    const SizedBox(width: 6),
                    _modeSwitchButton('week', 'Week Grid', Icons.calendar_view_week_rounded, primaryColor),
                    const SizedBox(width: 6),
                    _modeSwitchButton('timeline', 'Timeline', Icons.view_timeline_outlined, primaryColor),
                    const SizedBox(width: 6),
                    _modeSwitchButton('someday', 'Someday', Icons.inventory_2_outlined, primaryColor),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (!isMobile) ...[
                TicketKeyboardHintBar(
                  selectedTitle: TicketKeyboardShortcutsScope.findSelectedItem<TaskItem>(
                    items: _keyboardVisibleTasks(state),
                    idOf: (t) => t.id,
                    currentId: _selectedTaskId,
                  )?.title,
                  primaryColor: primaryColor,
                ),
                const SizedBox(height: 10),
              ],

              if (_dailyViewMode == 'board')
                PlannerDayBoardView(
                  tasks: tasks,
                  onMoveTaskToDayPart: (task, part) => _assignTaskDayPart(context, task, part),
                  onReorderTaskInLane: (dragged, target, {bool insertAfter = false}) =>
                      context.read<PlannerCubit>().reorderTaskInLane(
                            dragged,
                            target,
                            insertAfter: insertAfter,
                          ),
                  selectedTaskId: _selectedTaskId,
                  onSelectTask: (task) => setState(() => _selectedTaskId = task.id),
                  onToggleTask: (task) => context.read<PlannerCubit>().toggleTaskStatus(task),
                  onFocusTask: _focusTask,
                  onAddTaskInDayPart: (part) => _openAddTask(context, initialDayPart: part),
                )
              else if (_dailyViewMode == 'status')
                PlannerStatusBoardView(
                  tasks: tasks,
                  onMoveTaskToStatus: (task, targetStatus) async {
                    final cubit = context.read<PlannerCubit>();
                    await sl<PlannerRepository>().saveTask(
                      task.copyWith(
                        status: targetStatus,
                        completedAt:
                            targetStatus == TaskStatus.completed ? DateTime.now() : null,
                        clearCompletedAt: targetStatus != TaskStatus.completed,
                      ),
                    );
                    if (mounted) {
                      cubit.loadDate(_currentDate);
                    }
                  },
                  onToggleTask: (task) => context.read<PlannerCubit>().toggleTaskStatus(task),
                  onFocusTask: _focusTask,
                )
              else if (_dailyViewMode == 'stack')
                _buildUnifiedPriorityStack(context, tasks, primaryColor, isDark)
              else if (_dailyViewMode == 'week')
                PlannerWeekMatrixView(
                  referenceDate: _currentDate,
                  allTasks: sl<PlannerRepository>().getAllTasks(),
                  onMoveTaskToDate: (task, targetDateStr) => _moveTaskAcrossWeek(context, task, targetDateStr),
                  onToggleTask: (task) => context.read<PlannerCubit>().toggleTaskStatus(task),
                  onFocusTask: _focusTask,
                  onAddTaskOnDate: (d) => _openAddTask(context, initialDate: d),
                  onToggleSubtask: (task, subId) => context.read<PlannerCubit>().toggleSubtask(task, subId),
                  onScheduleTaskDateAndHour: (task, dStr, hour) =>
                      _scheduleTaskDateAndHour(context, task, dStr, hour),
                  onEditTask: (task) => _openTaskEditSheet(context, task),
                  dailyCapacityHours: AppPreferencesController().effectiveDailyCapacityHours(_currentDate),
                  habitsWithStats: _loadTodayHabitsWithStats(),
                  onToggleHabit: (habitId) => _toggleHabitQuick(context, habitId),
                  onFocusHabit: (hws) => _focusHabitQuick(hws.habit.title, hws.habit.pomodoroMinutes),
                )
              else if (_dailyViewMode == 'timeline')
                PlannerHourlyTimelineView(
                  tasks: tasks,
                  onScheduleTaskToHour: (task, hour) => _scheduleTaskToHour(context, task, hour),
                  onAutoScheduleDay: () => _autoScheduleDay(context, tasks),
                  onPickTime: _pickTaskTimeBlock,
                  onFocusTask: _focusTask,
                )
              else if (_dailyViewMode == 'someday')
                PlannerSomedayShelfView(
                  somedayTasks: sl<PlannerRepository>().getSomedayTasks(),
                  onAddSomedayTask: (title) => _addSomedayTask(context, title),
                  onPullToToday: (task) => _pullSomedayToToday(context, task),
                  onDeleteSomeday: (task) => context.read<PlannerCubit>().deleteTask(task.id),
                )
              else ...[
                // Top 3 Priorities
                if (top3.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'TOP 3 PRIORITIES',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('${top3.where((t) => t.isCompleted).length} of ${top3.length} completed', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...top3.map((task) => TaskTile(
                        task: task,
                        isSelected: _selectedTaskId == task.id,
                        onSelect: () => setState(() => _selectedTaskId = task.id),
                        onToggle: () => context.read<PlannerCubit>().toggleTaskStatus(task),
                        onToggleSubtask: (subId) => context.read<PlannerCubit>().toggleSubtask(task, subId),
                        onMoveToTomorrow: () => context.read<PlannerCubit>().rescheduleToTomorrow(task.id),
                        onDelete: () => context.read<PlannerCubit>().deleteTask(task.id),
                        onOpenDossier: () => _openDossierSheet(task),
                        onFocusTask: () => _focusTask(task),
                        onScheduleTime: () => _pickTaskTimeBlock(task),
                        onAssignDayPart: (part) => _assignTaskDayPart(context, task, part),
                        onParkSomeday: () => _parkTaskInSomeday(context, task),
                        onCycleStatus: () => context.read<PlannerCubit>().cycleTaskWorkflowStatus(task),
                        onEditDetails: () => _openTaskEditSheet(context, task),
                        onMoveUpStack: () => context.read<PlannerCubit>().moveTaskToTopOfStack(task),
                        onScheduleReminder: () => AndroidItemReminderSection.pickAndSchedule(
                          context,
                          itemId: task.id,
                          itemKind: 'task',
                          title: task.title,
                          category: task.category,
                          focusMinutes: task.effectivePomodoroMinutes,
                        ),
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
                        : const [
                            DayPart.morning,
                            DayPart.afternoon,
                            DayPart.evening,
                            DayPart.night,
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
                        child: DragTarget<TaskItem>(
                          onWillAcceptWithDetails: (details) => details.data.dayPart != part,
                          onAcceptWithDetails: (details) {
                            _assignTaskDayPart(context, details.data, part);
                            if (isCollapsed) {
                              setState(() => _collapsedStacks.remove(part));
                            }
                          },
                          builder: (context, candidateData, rejectedData) {
                            final isHovered = candidateData.isNotEmpty;
                            return Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: isHovered
                                    ? accent.withValues(alpha: isDark ? 0.14 : 0.08)
                                    : null,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isHovered ? accent : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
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
                                          color: isHovered
                                              ? accent
                                              : (isNow
                                                  ? accent.withValues(alpha: 0.6)
                                                  : accent.withValues(alpha: 0.22)),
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
                                                        part == DayPart.anytime
                                                            ? 'Anytime / Flexible'
                                                            : '${part.displayName} Block',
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
                                                  isHovered
                                                      ? 'Release to move ticket into ${part.displayName}'
                                                      : (blockTasks.isEmpty
                                                          ? '${part.timeRangeLabel} • Drop task here'
                                                          : '${part.timeRangeLabel} • $doneCount/${blockTasks.length} done • ${plannedMins}m'),
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: isHovered ? FontWeight.w700 : FontWeight.normal,
                                                    color: isHovered ? accent : Colors.grey,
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
                                    ...blockTasks.map((task) => StackReorderSlot<TaskItem>(
                                          item: task,
                                          accent: accent,
                                          isSameItem: (dragged) => dragged.id == task.id,
                                          onReorderBefore: (dragged) =>
                                              context.read<PlannerCubit>().reorderTaskInLane(
                                                    dragged,
                                                    task,
                                                  ),
                                          child: TaskTile(
                                            task: task,
                                            enableDayPartDrag: true,
                                            isSelected: _selectedTaskId == task.id,
                                            onSelect: () => setState(() => _selectedTaskId = task.id),
                                            onToggle: () => context.read<PlannerCubit>().toggleTaskStatus(task),
                                            onToggleSubtask: (subId) => context.read<PlannerCubit>().toggleSubtask(task, subId),
                                            onMoveToTomorrow: () => context.read<PlannerCubit>().rescheduleToTomorrow(task.id),
                                            onDelete: () => context.read<PlannerCubit>().deleteTask(task.id),
                                            onOpenDossier: () => _openDossierSheet(task),
                                            onFocusTask: () => _focusTask(task),
                                            onScheduleTime: () => _pickTaskTimeBlock(task),
                                            onAssignDayPart: (newPart) => _assignTaskDayPart(context, task, newPart),
                                            onParkSomeday: () => _parkTaskInSomeday(context, task),
                                            onCycleStatus: () => context.read<PlannerCubit>().cycleTaskWorkflowStatus(task),
                                            onEditDetails: () => _openTaskEditSheet(context, task),
                                            onMoveUpStack: () => context.read<PlannerCubit>().moveTaskToTopOfStack(task),
                                            onScheduleReminder: () => AndroidItemReminderSection.pickAndSchedule(
                                              context,
                                              itemId: task.id,
                                              itemKind: 'task',
                                              title: task.title,
                                              category: task.category,
                                              focusMinutes: task.effectivePomodoroMinutes,
                                            ),
                                          ),
                                        )),
                                    Builder(
                                      builder: (_) {
                                        final bottomTarget = blockTasks.lastWhere(
                                          (t) => !t.isCompleted,
                                          orElse: () => blockTasks.last,
                                        );
                                        return TrailingLaneDropZone<TaskItem>(
                                          accent: accent,
                                          isSameItem: (dragged) => dragged.id == bottomTarget.id,
                                          onDrop: (dragged) =>
                                              context.read<PlannerCubit>().reorderTaskInLane(
                                                    dragged,
                                                    bottomTarget,
                                                    insertAfter: true,
                                                  ),
                                        );
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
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

  Widget _modeSwitchButton(
    String mode,
    String label,
    IconData icon,
    Color primaryColor,
  ) {
    final selected = _dailyViewMode == mode;
    return InkWell(
      onTap: () => setState(() => _dailyViewMode = mode),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 11),
        decoration: BoxDecoration(
          color: selected ? primaryColor.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? primaryColor : Colors.grey.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: selected ? primaryColor : Colors.grey),
            const SizedBox(width: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: selected ? primaryColor : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _moveTaskAcrossWeek(BuildContext context, TaskItem task, String targetDateStr) async {
    final cubit = context.read<PlannerCubit>();
    await sl<PlannerRepository>().saveTask(task.copyWith(plannedDate: targetDateStr));
    if (mounted) cubit.loadDate(_currentDate);
  }

  Future<void> _parkTaskInSomeday(BuildContext context, TaskItem task) async {
    final cubit = context.read<PlannerCubit>();
    await sl<PlannerRepository>().moveTaskToSomeday(task);
    if (mounted) cubit.loadDate(_currentDate);
  }

  Future<void> _addSomedayTask(BuildContext context, String title) async {
    final cubit = context.read<PlannerCubit>();
    final t = TaskItem(
      id: const Uuid().v4(),
      title: title,
      plannedDate: PlannerRepository.somedaySentinelDate,
      createdAt: DateTime.now(),
    );
    await sl<PlannerRepository>().saveTask(t);
    if (mounted) cubit.loadDate(_currentDate);
  }

  Future<void> _pullSomedayToToday(BuildContext context, TaskItem task) async {
    final cubit = context.read<PlannerCubit>();
    final targetDateStr = DateFormat('yyyy-MM-dd').format(_currentDate);
    await sl<PlannerRepository>().pullTaskFromSomeday(task, targetDateStr);
    if (mounted) cubit.loadDate(_currentDate);
  }

  void _openBlueprintsSheet(BuildContext context) {
    final cubit = context.read<PlannerCubit>();
    final repo = sl<PlannerRepository>();
    final state = cubit.state;
    final dayTasks = state is PlannerLoaded ? state.tasksForDate : const <TaskItem>[];
    final dateStr = DateFormat('yyyy-MM-dd').format(_currentDate);
    final nameCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
          final blueprints = repo.getDayBlueprints();

          return Container(
            margin: const EdgeInsets.only(top: 64),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            decoration: BoxDecoration(
              color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.collections_bookmark_outlined, size: 19, color: primaryColor),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Day & Week Blueprints',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (dayTasks.isNotEmpty) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: nameCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Save current day as blueprint...',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () async {
                              if (nameCtrl.text.trim().isEmpty) return;
                              await repo.saveBlueprintFromTasks(nameCtrl.text.trim(), dayTasks);
                              nameCtrl.clear();
                              setSheetState(() {});
                            },
                            child: const Text('Save'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                    const Text(
                      'STAMP A BLUEPRINT ONTO SELECTED DAY',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    ...blueprints.map((bp) {
                      final items = (bp['items'] as List?) ?? const [];
                      final isBuiltin = bp['is_builtin'] == true;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(bp['name']?.toString() ?? 'Blueprint',
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                          subtitle: Text('${items.length} tasks', style: const TextStyle(fontSize: 11)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                  minimumSize: Size.zero,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                ),
                                onPressed: () async {
                                  await repo.applyBlueprintToDate(bp['id'].toString(), dateStr);
                                  if (mounted) cubit.loadDate(_currentDate);
                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                },
                                child: const Text('Stamp', style: TextStyle(fontSize: 11)),
                              ),
                              if (!isBuiltin)
                                IconButton(
                                  icon: const Icon(Icons.close, size: 15),
                                  onPressed: () async {
                                    await repo.deleteBlueprint(bp['id'].toString());
                                    setSheetState(() {});
                                  },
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
        },
      ),
    ).whenComplete(nameCtrl.dispose);
  }

  void _focusTask(TaskItem task) {
    final encodedTitle = Uri.encodeComponent(task.title);
    context.go(
      '/focus?mode=pomodoro&taskId=${task.id}&title=$encodedTitle&minutes=${task.effectivePomodoroMinutes}',
    );
  }

  void _focusHabitQuick(String title, int minutes) {
    final encodedTitle = Uri.encodeComponent(title);
    context.go('/focus?mode=pomodoro&title=$encodedTitle&minutes=${minutes.clamp(5, 180)}');
  }

  void _openTaskEditSheet(BuildContext context, TaskItem task) {
    final cubit = context.read<PlannerCubit>();
    TaskEditSheet.show(
      context,
      task: task,
      onSave: (updated) => cubit.saveTask(updated),
      onLaunchPomodoro: () => _focusTask(task),
    );
  }

  Future<void> _scheduleTaskDateAndHour(
    BuildContext context,
    TaskItem task,
    String targetDateStr,
    int hour,
  ) async {
    final cubit = context.read<PlannerCubit>();
    final hhmm = '${hour.toString().padLeft(2, '0')}:00';
    await sl<PlannerRepository>().saveTask(
      task.copyWith(plannedDate: targetDateStr, dueTime: hhmm),
    );
    if (mounted) cubit.loadDate(_currentDate);
  }

  List<HabitWithStats> _loadTodayHabitsWithStats() {
    if (!sl.isRegistered<HabitRepository>()) return const [];
    final habitRepo = sl<HabitRepository>();
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final rawHabits = habitRepo.getHabits().where((h) => h.isActive).toList();
    return rawHabits.map((h) {
      final comps = habitRepo.getCompletionsForHabit(h.id);
      final todayComp = comps.where((c) => c.completionDate == todayStr).firstOrNull;
      return HabitWithStats(
        habit: h,
        isCompletedToday: todayComp?.isCompleted ?? false,
        isFrozenToday: todayComp?.isFrozen ?? false,
        todayJournalNote: todayComp?.notes,
        currentStreak: 0,
        longestStreak: 0,
        completionRate: 0,
        completions: comps,
      );
    }).toList();
  }

  Future<void> _toggleHabitQuick(BuildContext context, String habitId) async {
    if (!sl.isRegistered<HabitRepository>()) return;
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await sl<HabitRepository>().toggleCompletion(habitId: habitId, dateStr: todayStr);
    if (mounted) setState(() {});
  }

  Widget _buildUnifiedPriorityStack(
    BuildContext context,
    List<TaskItem> dayTasks,
    Color primaryColor,
    bool isDark,
  ) {
    final habits = _loadTodayHabitsWithStats();
    final entries = <({
      bool isTask,
      bool isDone,
      bool isTop,
      Priority priority,
      TaskStatus status,
      int stackOrder,
      String title,
      int pomodoroMins,
      TaskItem? task,
      HabitWithStats? habit,
    })>[
      for (final t in dayTasks)
        (
          isTask: true,
          isDone: t.isCompleted,
          isTop: t.isTopPriority,
          priority: t.priority,
          status: t.status,
          stackOrder: t.stackOrder,
          title: t.title,
          pomodoroMins: t.effectivePomodoroMinutes,
          task: t,
          habit: null,
        ),
      for (final h in habits)
        (
          isTask: false,
          isDone: h.isCompletedToday,
          isTop: h.habit.priority == Priority.urgent || h.habit.priority == Priority.high,
          priority: h.habit.priority,
          status: h.habit.status,
          stackOrder: h.habit.stackOrder,
          title: h.habit.title,
          pomodoroMins: h.habit.pomodoroMinutes,
          task: null,
          habit: h,
        ),
    ];

    entries.sort(
      (a, b) => ItemStackSorter.compare(
        aDone: a.isDone,
        bDone: b.isDone,
        aTop: a.isTop,
        bTop: b.isTop,
        aStatus: a.status,
        bStatus: b.status,
        aPriority: a.priority,
        bPriority: b.priority,
        aStackOrder: a.stackOrder,
        bStackOrder: b.stackOrder,
      ),
    );

    if (entries.isEmpty) {
      return const CalmCard(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text(
            'Your priority stack is clear — add a Task or Habit to stack up.',
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ),
      );
    }

    final remainingCount = entries.where((e) => !e.isDone).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'UNIFIED PRIORITY STACK • $remainingCount REMAINING FIRST',
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Colors.grey),
          ),
        ),
        ...entries.map((e) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CalmCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              onTap: e.task != null ? () => _openTaskEditSheet(context, e.task!) : null,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (e.task != null) {
                        context.read<PlannerCubit>().toggleTaskStatus(e.task!);
                      } else if (e.habit != null) {
                        _toggleHabitQuick(context, e.habit!.habit.id);
                      }
                    },
                    child: Icon(
                      e.isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      size: 21,
                      color: e.isDone ? primaryColor : Colors.grey,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: (e.isTask ? const Color(0xFF4C759A) : primaryColor).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                e.isTask ? 'TASK' : 'HABIT',
                                style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  color: e.isTask ? const Color(0xFF4C759A) : primaryColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                e.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  decoration: e.isDone ? TextDecoration.lineThrough : null,
                                  color: e.isDone ? Colors.grey : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            PriorityChip(priority: e.priority),
                            ItemStatusChip(
                              status: e.isDone ? TaskStatus.completed : e.status,
                              compact: true,
                              onTap: !e.isDone
                                  ? () async {
                                      if (e.task != null) {
                                        await context.read<PlannerCubit>().cycleTaskWorkflowStatus(e.task!);
                                      } else if (e.habit != null && sl.isRegistered<HabitRepository>()) {
                                        final h = e.habit!.habit;
                                        await sl<HabitRepository>().saveHabit(
                                          h.copyWith(status: h.status.nextWorkflowState),
                                        );
                                        if (mounted) setState(() {});
                                      }
                                    }
                                  : null,
                            ),
                            if (e.task != null)
                              EmbeddedAttachmentsStrip(
                                attachments: e.task!.attachments,
                                connectedNoteIds: e.task!.connectedNoteIds,
                                urlLink: e.task!.urlLink,
                                compact: true,
                              )
                            else if (e.habit != null)
                              EmbeddedAttachmentsStrip(
                                attachments: e.habit!.habit.attachments,
                                connectedNoteIds: e.habit!.habit.connectedNoteIds,
                                compact: true,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (!e.isDone) ...[
                    IconButton(
                      tooltip: 'Move to top of stack',
                      icon: const Icon(Icons.vertical_align_top_rounded, size: 17),
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        if (e.task != null) {
                          await context.read<PlannerCubit>().moveTaskToTopOfStack(e.task!);
                        } else if (e.habit != null && sl.isRegistered<HabitRepository>()) {
                          final h = e.habit!.habit;
                          await sl<HabitRepository>().saveHabit(h.copyWith(stackOrder: -999));
                          if (mounted) setState(() {});
                        }
                      },
                    ),
                    IconButton(
                      tooltip: 'Start ${e.pomodoroMins}m Pomodoro',
                      icon: Icon(Icons.timer_outlined, size: 19, color: primaryColor),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        if (e.task != null) {
                          _focusTask(e.task!);
                        } else {
                          _focusHabitQuick(e.title, e.pomodoroMins);
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _scheduleTaskToHour(BuildContext context, TaskItem task, int hour) async {
    final cubit = context.read<PlannerCubit>();
    final hhmm = '${hour.toString().padLeft(2, '0')}:00';
    await sl<PlannerRepository>().saveTask(task.copyWith(dueTime: hhmm));
    if (mounted) cubit.loadDate(_currentDate);
  }

  Future<void> _autoScheduleDay(BuildContext context, List<TaskItem> tasks) async {
    final cubit = context.read<PlannerCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final updates = PlannerScheduleHelper.autoScheduleTasksIntoFreeHours(tasks);
    if (updates.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No unscheduled tasks or free slots left to auto-plan.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final repo = sl<PlannerRepository>();
    await repo.saveTasksBatch(updates);
    if (!mounted) return;
    cubit.loadDate(_currentDate);
    messenger.showSnackBar(
      SnackBar(
        content: Text('Auto-scheduled ${updates.length} tasks across open hours!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pickTaskTimeBlock(TaskItem task) async {
    final initial = PlannerScheduleHelper.parseDueHourMinute(task.dueTime) ??
        const TimeOfDay(hour: 9, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    final hhmm = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    await sl<PlannerRepository>().saveTask(task.copyWith(dueTime: hhmm));
    if (mounted) {
      context.read<PlannerCubit>().loadDate(_currentDate);
    }
  }

  Future<void> _quickAddMilestone(Goal goal) async {
    final ctrl = TextEditingController();
    final stepTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Milestone Step', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Next step for "${goal.title}"...',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Add Step'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (stepTitle == null || stepTitle.trim().isEmpty) return;
    final next = GoalMilestone(
      id: const Uuid().v4(),
      goalId: goal.id,
      title: stepTitle.trim(),
      sortOrder: goal.milestones.length,
    );
    final updated = goal.copyWith(
      milestones: [...goal.milestones, next],
      updatedAt: DateTime.now(),
    );
    await _goalRepo.saveGoal(updated);
    _loadGoals();
  }

  List<Widget> _renderGoalCards(List<Goal> items) {
    return items
        .map(
          (g) => GoalCard(
            goal: g,
            onToggleMilestone: (mId) async {
              await _goalRepo.toggleMilestone(g.id, mId);
              _loadGoals();
            },
            onAddMilestone: () => _quickAddMilestone(g),
            onToggleLinkedHabit: (habitId) async {
              await _toggleHabitQuick(context, habitId);
              _loadGoals();
            },
            onIncrementNumeric: (delta) async {
              await _goalRepo.incrementNumericTarget(g.id, delta);
              _loadGoals();
            },
            onSetManualProgress: (pct) async {
              await _goalRepo.setManualProgress(g.id, pct);
              _loadGoals();
            },
            onToggleCheckInToday: () async {
              await _goalRepo.toggleCheckInDate(g.id);
              _loadGoals();
            },
            onAddLinkedTask: () {
              _viewTabController.animateTo(0);
              _openAddTask(context);
            },
            onEdit: () async {
              final updated = await showDialog<Goal>(
                context: context,
                builder: (ctx) => GoalFormDialog(goal: g),
              );
              if (updated != null) {
                await _goalRepo.saveGoal(updated);
                _loadGoals();
              }
            },
            onDelete: () async {
              await _goalRepo.deleteGoal(g.id);
              GlobalUndoService().record(
                label: 'Deleted goal "${g.title}"',
                undoAction: () async {
                  await _goalRepo.saveGoal(g);
                  _loadGoals();
                },
              );
              _loadGoals();
            },
          ),
        )
        .toList();
  }

  Widget _buildWeeklyGoalsView(Color primaryColor) {
    final weekly = _goals.where((g) => g.timeframe == GoalTimeframe.weekly).toList();
    final custom = _goals.where((g) => g.timeframe == GoalTimeframe.custom).toList();
    final isMobile = MediaQuery.sizeOf(context).width < 800;
    final now = DateTime.now();
    final daysLeftInWeek = 7 - now.weekday;

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, isMobile ? 96 : 32),
      children: [
        GoalsMomentumBanner(
          title: 'WEEKLY TRAJECTORY',
          subtitle: 'Pace forecast & milestone progress across active sprints',
          goals: [...weekly, ...custom],
          daysRemainingInPeriod: daysLeftInWeek,
          periodUnitLabel: 'week',
        ),
        const SizedBox(height: 14),

        // Smart Assistant Sunday Focus Contract Card
        CalmCard(
          padding: const EdgeInsets.all(14),
          backgroundColor: CalmColors.lightLavender.withValues(alpha: 0.1),
          borderColor: CalmColors.lightLavender.withValues(alpha: 0.4),
          child: Row(
            children: [
              Icon(Icons.workspace_premium_outlined, color: CalmColors.lightLavender, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SUNDAY FOCUS CONTRACT',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8, color: CalmColors.lightLavender),
                    ),
                    const Text(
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
          ..._renderGoalCards(custom),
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
          ..._renderGoalCards(weekly),
      ],
    );
  }

  Widget _buildMonthlyCalendarView(Color primaryColor, bool isDark) {
    final monthly = _goals.where((g) => g.timeframe == GoalTimeframe.monthly).toList();
    final isMobile = MediaQuery.sizeOf(context).width < 800;
    final now = DateTime.now();
    final monthEnd = DateTime(now.year, now.month + 1, 0);
    final daysLeftInMonth = monthEnd.day - now.day;

    final allCompletions = sl<LocalStorageService>()
        .getAllCompletions()
        .map((m) => HabitCompletion.fromMap(m))
        .toList();
    final allTasks = sl<PlannerRepository>().getAllTasks();
    final calendarMarkers = GoalProgressLinker.buildCalendarGoalMarkers(
      goals: _goals,
      completions: allCompletions,
      tasks: allTasks,
    );
    final selectedDayStr = DateFormat('yyyy-MM-dd').format(_selectedCalendarDay);
    final selectedDayInfo = calendarMarkers[selectedDayStr];

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, isMobile ? 96 : 32),
      children: [
        GoalsMomentumBanner(
          title: 'MONTHLY HORIZON',
          subtitle: 'Macro outcomes & multi-week milestone execution',
          goals: monthly,
          daysRemainingInPeriod: daysLeftInMonth,
          periodUnitLabel: 'month',
        ),
        const SizedBox(height: 14),

        // Monthly Calendar with Goal Execution Dots & Deadlines
        CalmCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              TableCalendar<String>(
                firstDay: DateTime.now().subtract(const Duration(days: 365)),
                lastDay: DateTime.now().add(const Duration(days: 365)),
                focusedDay: _selectedCalendarDay,
                currentDay: DateTime.now(),
                selectedDayPredicate: (day) => isSameDay(_selectedCalendarDay, day),
                eventLoader: (day) {
                  final key = DateFormat('yyyy-MM-dd').format(day);
                  return calendarMarkers[key]?.goalTitles ?? const [];
                },
                onDaySelected: (selectedDay, _) {
                  setState(() => _selectedCalendarDay = selectedDay);
                },
                calendarBuilders: CalendarBuilders<String>(
                  markerBuilder: (ctx, day, events) {
                    if (events.isEmpty) return null;
                    final key = DateFormat('yyyy-MM-dd').format(day);
                    final info = calendarMarkers[key];
                    final hasDeadline = (info?.deadlines ?? 0) > 0;
                    final hasActivity = (info?.activityHits ?? 0) > 0;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (hasActivity)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: const BoxDecoration(
                              color: Color(0xFF34D399),
                              shape: BoxShape.circle,
                            ),
                          ),
                        if (hasDeadline)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: const BoxDecoration(
                              color: Color(0xFFFBBF24),
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    );
                  },
                ),
                calendarStyle: CalendarStyle(
                  todayDecoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.3),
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
              const SizedBox(height: 8),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFF34D399),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        'Goal habit/task completed',
                        style: TextStyle(fontSize: 10.5, color: Colors.grey),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFBBF24),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        'Goal target deadline',
                        style: TextStyle(fontSize: 10.5, color: Colors.grey),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CalmCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Goal Proof on ${DateFormat('MMM d, yyyy').format(_selectedCalendarDay)}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      selectedDayInfo == null || selectedDayInfo.goalTitles.isEmpty
                          ? 'No goal habits, tasks, or deadlines logged on this date.'
                          : selectedDayInfo.goalTitles.join(' • '),
                      style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () {
                  _setDate(_selectedCalendarDay);
                  _viewTabController.animateTo(0);
                },
                child: const Text('Open Day'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'MONTHLY OBJECTIVES',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1),
              ),
            ),
            const SizedBox(width: 8),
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
          ..._renderGoalCards(monthly),
      ],
    );
  }
}
