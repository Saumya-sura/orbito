import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/day_part_kanban_board.dart';
import '../../../../shared/widgets/orbito_ambient_canvas.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../../../shared/widgets/priority_chip.dart';
import '../../../../shared/widgets/ticket_keyboard_navigator.dart';
import '../../data/repositories/habit_repository.dart';
import '../../domain/models/habit.dart';
import '../../domain/models/habit_completion.dart';
import '../cubit/habits_cubit.dart';
import '../cubit/habits_state.dart';
import '../widgets/calendar_habit_heatmap.dart';
import '../widgets/habit_card.dart';
import '../widgets/habit_form_dialog.dart';
import '../widgets/habit_period_summary_card.dart';
import '../widgets/habits_day_board_view.dart';
import 'habit_detail_screen.dart';

class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => HabitsCubit(sl<HabitRepository>())..loadHabits(),
      child: const _HabitsView(),
    );
  }
}

class _HabitsView extends StatefulWidget {
  const _HabitsView();

  @override
  State<_HabitsView> createState() => _HabitsViewState();
}

class _HabitsViewState extends State<_HabitsView> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _dailyViewMode = 'stacks'; // 'stacks' | 'board'
  DayPart? _selectedDayPartFilter;
  final Set<DayPart> _collapsedStacks = {};
  String? _selectedHabitId;

  List<HabitWithStats> _keyboardVisibleHabits(HabitsLoaded state) {
    final parts = (_dailyViewMode != 'board' && _selectedDayPartFilter != null)
        ? [_selectedDayPartFilter!]
        : DayPart.ordered;
    return [
      for (final part in parts)
        ...state.filteredHabits.where((h) => h.habit.dayPart == part),
    ];
  }

  HabitWithStats? _resolveSelectedHabit() {
    final cubitState = context.read<HabitsCubit>().state;
    if (cubitState is! HabitsLoaded) return null;
    return TicketKeyboardShortcutsScope.findSelectedItem<HabitWithStats>(
      items: _keyboardVisibleHabits(cubitState),
      idOf: (h) => h.habit.id,
      currentId: _selectedHabitId,
    );
  }

  void _stepHabitSelection(int delta) {
    final cubitState = context.read<HabitsCubit>().state;
    if (cubitState is! HabitsLoaded) return;
    final nextId = TicketKeyboardShortcutsScope.stepSelectionId<HabitWithStats>(
      items: _keyboardVisibleHabits(cubitState),
      idOf: (h) => h.habit.id,
      currentId: _selectedHabitId,
      delta: delta,
    );
    if (nextId != null && nextId != _selectedHabitId) {
      setState(() => _selectedHabitId = nextId);
    }
  }

  void _toggleSelectedHabit() {
    final selected = _resolveSelectedHabit();
    if (selected != null) {
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      context.read<HabitsCubit>().toggleHabitForDate(selected.habit.id, todayStr);
    }
  }

  Future<void> _moveSelectedHabit() async {
    final selected = _resolveSelectedHabit();
    if (selected == null) return;
    final picked = await showDayPartQuickMoveDialog(
      context,
      itemTitle: selected.habit.title,
      currentPart: selected.habit.dayPart,
    );
    if (picked != null && mounted) {
      context.read<HabitsCubit>().moveHabitToDayPart(selected.habit, picked);
    }
  }

  void _focusSelectedHabit() {
    final selected = _resolveSelectedHabit();
    if (selected != null) {
      _focusHabit(selected.habit);
    }
  }

  void _reorderSelectedHabit(int delta) {
    final selected = _resolveSelectedHabit();
    if (selected != null) {
      context.read<HabitsCubit>().stepHabitOrderInLane(selected.habit, delta);
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.addListener(_onRemoteSync);
    }
  }

  void _onRemoteSync() {
    if (mounted) {
      context.read<HabitsCubit>().loadHabits();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.removeListener(_onRemoteSync);
    }
    super.dispose();
  }

  void _openCreateDialog(BuildContext context, {DayPart? initialDayPart}) async {
    final cubit = context.read<HabitsCubit>();
    final newHabit = await showDialog(
      context: context,
      builder: (ctx) => HabitFormDialog(initialDayPart: initialDayPart),
    );
    if (newHabit != null) {
      await cubit.saveHabit(newHabit);
    }
  }

  void _focusHabit(Habit habit) {
    final encodedTitle = Uri.encodeComponent(habit.title);
    context.go('/focus?mode=pomodoro&title=$encodedTitle&minutes=${habit.pomodoroMinutes}');
  }

  void _openHabitDetail(BuildContext context, HabitWithStats hws) {
    final cubit = context.read<HabitsCubit>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => HabitDetailScreen(
          item: hws,
          onToggleDate: (dStr) => cubit.toggleHabitForDate(hws.habit.id, dStr),
          onUpdate: (updated) => cubit.saveHabit(updated),
          onDelete: () => cubit.deleteHabit(hws.habit.id),
        ),
      ),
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

  Future<void> _completeStack(
    BuildContext context,
    List<HabitWithStats> items,
    String todayStr,
  ) async {
    final cubit = context.read<HabitsCubit>();
    final pending = items.where((h) => !h.isCompletedToday).toList();
    for (final h in pending) {
      await cubit.toggleHabitForDate(h.habit.id, todayStr);
    }
  }

  Future<void> _showMicroJournalDialog(
    BuildContext context,
    HabitWithStats hws,
    String dateStr,
  ) async {
    final ctrl = TextEditingController(text: hws.todayJournalNote ?? '');
    final cubit = context.read<HabitsCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Log "${hws.habit.title}"', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          minLines: 2,
          decoration: const InputDecoration(
            hintText: '1-line reflection (saved to your Knowledge Base Habit Log)...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Complete & Save Note')),
        ],
      ),
    );
    final entry = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true) {
      await cubit.logMicroJournal(hws.habit, dateStr, entry);
    }
  }

  Future<void> _showFreezeReasonDialog(
    BuildContext context,
    HabitWithStats hws,
    String dateStr,
  ) async {
    final cubit = context.read<HabitsCubit>();
    const reasons = ['Travel', 'Low Energy', 'Overbooked', 'Recovery', 'Health'];
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apply Streak Shield', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Protect "${hws.habit.title}" streak (${hws.shieldsRemaining} shields left this month). Pick why:',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: reasons
                  .map(
                    (r) => ActionChip(
                      avatar: const Icon(Icons.shield_outlined, size: 14, color: Color(0xFFD4A253)),
                      label: Text(r, style: const TextStyle(fontSize: 12)),
                      onPressed: () => Navigator.of(ctx).pop(r),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
        ],
      ),
    );
    if (chosen != null) {
      await cubit.freezeHabitForDate(hws.habit.id, dateStr, reason: chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final isMobile = MediaQuery.sizeOf(context).width < 800;

    return TicketKeyboardShortcutsScope(
      isEnabled: () => _tabController.index == 0,
      onStepSelection: _stepHabitSelection,
      onReorderSelected: _reorderSelectedHabit,
      onToggleSelected: _toggleSelectedHabit,
      onMoveSelected: _moveSelectedHabit,
      onFocusSelected: _focusSelectedHabit,
      child: Scaffold(
      backgroundColor: context.orbitoScaffoldBg,
      appBar: AppBar(
        title: const Text('Habits & Consistency'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: primaryColor,
          indicatorColor: primaryColor,
          tabs: const [
            Tab(text: 'Daily Habits'),
            Tab(text: 'Week & Month'),
            Tab(text: 'Calendar Heatmap'),
          ],
        ),
        actions: [
          if (isMobile) ...[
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
            icon: const Icon(Icons.add),
            tooltip: 'Add Habit',
            onPressed: () => _openCreateDialog(context),
          ),
        ],
      ),
      body: BlocBuilder<HabitsCubit, HabitsState>(
        builder: (context, state) {
          if (state is HabitsLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is HabitsError) {
            return Center(child: Text('Error: ${state.message}'));
          }

          if (state is HabitsLoaded) {
            final habits = state.filteredHabits;
            final categories = state.categories;
            final allHabits = state.habitsWithStats.map((e) => e.habit).toList();
            final allCompletions = <HabitCompletion>[
              for (final item in state.habitsWithStats) ...item.completions,
            ];
            final listBottomPad = isMobile ? 96.0 : 32.0;

            return TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: Daily Habits with visible Streak Pill on every row
                ListView(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, listBottomPad),
                  children: [
                    CalmCard(
                      padding: const EdgeInsets.all(18),
                      elevatedGlow: true,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'TODAY\'S HABIT COMPLETION',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${state.totalCompletedToday} of ${state.totalScheduledToday} done',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: isDark ? CalmColors.darkPrimaryTint : CalmColors.lightPrimaryTint,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              state.totalScheduledToday > 0
                                  ? '${((state.totalCompletedToday / state.totalScheduledToday) * 100).toInt()}%'
                                  : '0%',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: primaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // #21 Planned Pause / Vacation Mode Streak Shield
                    AnimatedBuilder(
                      animation: AppPreferencesController(),
                      builder: (_, _) {
                        final prefs = AppPreferencesController();
                        final activeToday = prefs.isDateInVacation(DateTime.now());
                        return CalmCard(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          borderColor: prefs.vacationModeEnabled
                              ? const Color(0xFF38BDF8).withValues(alpha: 0.45)
                              : null,
                          child: Row(
                            children: [
                              Icon(
                                Icons.beach_access_rounded,
                                size: 19,
                                color: prefs.vacationModeEnabled
                                    ? const Color(0xFF38BDF8)
                                    : Colors.grey,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      activeToday
                                          ? 'Vacation / Pause Shield Active'
                                          : 'Pause / Vacation Streak Shield',
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      prefs.vacationModeEnabled &&
                                              prefs.vacationStartDate != null &&
                                              prefs.vacationEndDate != null
                                          ? '${prefs.vacationStartDate} → ${prefs.vacationEndDate} • Streaks safe'
                                          : 'Schedule sick days, exams, or travel without breaking streaks',
                                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: prefs.vacationModeEnabled,
                                activeThumbColor: const Color(0xFF38BDF8),
                                onChanged: (enabled) async {
                                  if (!enabled) {
                                    await prefs.setVacationMode(enabled: false);
                                    return;
                                  }
                                  final range = await showDateRangePicker(
                                    context: context,
                                    firstDate: DateTime.now().subtract(const Duration(days: 7)),
                                    lastDate: DateTime.now().add(const Duration(days: 365)),
                                    initialDateRange: DateTimeRange(
                                      start: DateTime.now(),
                                      end: DateTime.now().add(const Duration(days: 3)),
                                    ),
                                  );
                                  if (range != null) {
                                    final fmt = DateFormat('yyyy-MM-dd');
                                    await prefs.setVacationMode(
                                      enabled: true,
                                      startDate: fmt.format(range.start),
                                      endDate: fmt.format(range.end),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),

                    // Priority Habit Stack (High / Urgent remaining habits stacked first)
                    ...() {
                      final priorityPending = habits
                          .where((h) =>
                              !h.isCompletedToday &&
                              (h.habit.priority == Priority.urgent ||
                                  h.habit.priority == Priority.high))
                          .take(5)
                          .toList();
                      if (priorityPending.isEmpty) return <Widget>[];
                      return <Widget>[
                        CalmCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.layers_rounded, size: 15, color: primaryColor),
                                  const SizedBox(width: 6),
                                  const Expanded(
                                    child: Text(
                                      'PRIORITY HABITS STACK (REMAINING FIRST)',
                                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.9),
                                    ),
                                  ),
                                  Text(
                                    '${priorityPending.length} queued',
                                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: primaryColor),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ...priorityPending.map(
                                (hws) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      InkWell(
                                        onTap: () => context.read<HabitsCubit>().toggleHabitForDate(hws.habit.id, todayStr),
                                        child: Icon(Icons.radio_button_unchecked, size: 18, color: primaryColor),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          hws.habit.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                      PriorityChip(priority: hws.habit.priority),
                                      const SizedBox(width: 6),
                                      InkWell(
                                        onTap: () => _focusHabit(hws.habit),
                                        child: Icon(Icons.timer_outlined, size: 17, color: primaryColor),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ];
                    }(),

                    // Stack vs Jira Day Board Switcher
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _modeSwitchButton('stacks', 'Stack List', Icons.layers_rounded, primaryColor),
                        _modeSwitchButton('board', 'Day Board', Icons.view_kanban_outlined, primaryColor),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Category Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: categories.map((cat) {
                          final isSelected = state.selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(cat),
                              selected: isSelected,
                              onSelected: (_) {
                                context.read<HabitsCubit>().selectCategory(cat);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (!isMobile) ...[
                      TicketKeyboardHintBar(
                        selectedTitle: TicketKeyboardShortcutsScope.findSelectedItem<HabitWithStats>(
                          items: _keyboardVisibleHabits(state),
                          idOf: (h) => h.habit.id,
                          currentId: _selectedHabitId,
                        )?.habit.title,
                        primaryColor: primaryColor,
                      ),
                      const SizedBox(height: 10),
                    ],

                    if (_dailyViewMode == 'board')
                      HabitsDayBoardView(
                        habits: habits,
                        onMoveHabitToDayPart: (item, part) =>
                            context.read<HabitsCubit>().moveHabitToDayPart(item.habit, part),
                        onReorderHabitInLane: (dragged, target, {bool insertAfter = false}) =>
                            context.read<HabitsCubit>().reorderHabitInLane(
                                  dragged.habit,
                                  target.habit,
                                  insertAfter: insertAfter,
                                ),
                        selectedHabitId: _selectedHabitId,
                        onSelectHabit: (item) =>
                            setState(() => _selectedHabitId = item.habit.id),
                        onToggleHabit: (item) =>
                            context.read<HabitsCubit>().toggleHabitForDate(item.habit.id, todayStr),
                        onFocusHabit: (item) => _focusHabit(item.habit),
                        onTapHabit: (item) {
                          setState(() => _selectedHabitId = item.habit.id);
                          _openHabitDetail(context, item);
                        },
                        onAddHabitInDayPart: (part) =>
                            _openCreateDialog(context, initialDayPart: part),
                      )
                    else ...[
                    // Time of Day Filter Chips (also act as quick drop targets when dragging)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text('All Day (${habits.length})'),
                              selected: _selectedDayPartFilter == null,
                              onSelected: (_) => setState(() => _selectedDayPartFilter = null),
                            ),
                          ),
                          ...DayPart.ordered.map((part) {
                            final count = habits.where((h) => h.habit.dayPart == part).length;
                            final isSelected = _selectedDayPartFilter == part;
                            final accent = part.accentColor(isDark);
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: DragTarget<HabitWithStats>(
                                onWillAcceptWithDetails: (details) =>
                                    details.data.habit.dayPart != part,
                                onAcceptWithDetails: (details) =>
                                    context.read<HabitsCubit>().moveHabitToDayPart(
                                          details.data.habit,
                                          part,
                                        ),
                                builder: (context, candidateData, _) {
                                  final hovering = candidateData.isNotEmpty;
                                  return ChoiceChip(
                                    avatar: Icon(
                                      part.icon,
                                      size: 14,
                                      color: (isSelected || hovering) ? Colors.white : accent,
                                    ),
                                    label: Text(
                                      '${part.shortLabel} ($count)',
                                      style: TextStyle(
                                        color: (isSelected || hovering) ? Colors.white : null,
                                      ),
                                    ),
                                    selected: isSelected || hovering,
                                    selectedColor: accent,
                                    onSelected: (_) => setState(() {
                                      _selectedDayPartFilter = isSelected ? null : part;
                                    }),
                                  );
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (habits.isEmpty ||
                        (_selectedDayPartFilter != null &&
                            habits.every((h) => h.habit.dayPart != _selectedDayPartFilter)))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.spa_outlined, size: 40, color: Colors.grey.withValues(alpha: 0.5)),
                              const SizedBox(height: 12),
                              Text(
                                _selectedDayPartFilter != null
                                    ? 'No habits in ${_selectedDayPartFilter!.displayName} stack yet'
                                    : 'No habits found in this category',
                                style: const TextStyle(color: Colors.grey),
                              ),
                              const SizedBox(height: 10),
                              ElevatedButton.icon(
                                onPressed: () => _openCreateDialog(
                                  context,
                                  initialDayPart: _selectedDayPartFilter,
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.add, size: 16),
                                label: Text(
                                  _selectedDayPartFilter != null
                                      ? 'Add ${_selectedDayPartFilter!.displayName} Habit'
                                      : 'Add Habit',
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...() {
                        final currentPart = DayPart.current();
                        final partsToShow = _selectedDayPartFilter != null
                            ? [_selectedDayPartFilter!]
                            : DayPart.ordered;

                        return partsToShow.map((part) {
                          final stackItems = habits
                              .where((h) => h.habit.dayPart == part)
                              .toList();
                          final doneCount =
                              stackItems.where((h) => h.isCompletedToday).length;
                          final pendingCount = stackItems.length - doneCount;
                          final isCollapsed = _collapsedStacks.contains(part);
                          final isNow = part == currentPart;
                          final accent = part.accentColor(isDark);
                          final stackProgress = stackItems.isEmpty
                              ? 0.0
                              : doneCount / stackItems.length;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: DragTarget<HabitWithStats>(
                              onWillAcceptWithDetails: (details) =>
                                  details.data.habit.dayPart != part,
                              onAcceptWithDetails: (details) {
                                context.read<HabitsCubit>().moveHabitToDayPart(
                                      details.data.habit,
                                      part,
                                    );
                                if (isCollapsed) {
                                  setState(() => _collapsedStacks.remove(part));
                                }
                              },
                              builder: (context, candidateData, _) {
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
                                      // Stack Header Card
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
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: accent.withValues(alpha: isDark ? 0.14 : 0.09),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(
                                              color: isHovered
                                                  ? accent
                                                  : (isNow
                                                      ? accent.withValues(alpha: 0.6)
                                                      : accent.withValues(alpha: 0.22)),
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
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
                                                                '${part.displayName} Stack',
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
                                                              ? 'Release to move habit into ${part.displayName}'
                                                              : (stackItems.isEmpty
                                                                  ? '${part.timeRangeLabel} • Drop habit here'
                                                                  : '${part.timeRangeLabel} • $doneCount/${stackItems.length} done'),
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight: isHovered
                                                                ? FontWeight.w700
                                                                : FontWeight.normal,
                                                            color: isHovered ? accent : Colors.grey,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  if (pendingCount > 0)
                                                    TextButton.icon(
                                                      onPressed: () => _completeStack(
                                                        context,
                                                        stackItems,
                                                        todayStr,
                                                      ),
                                                      icon: Icon(Icons.done_all_rounded, size: 14, color: accent),
                                                      label: Text(
                                                        'Complete',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w700,
                                                          color: accent,
                                                        ),
                                                      ),
                                                      style: TextButton.styleFrom(
                                                        visualDensity: VisualDensity.compact,
                                                        padding: const EdgeInsets.symmetric(horizontal: 6),
                                                      ),
                                                    ),
                                                  IconButton(
                                                    tooltip: 'Add habit to ${part.displayName}',
                                                    visualDensity: VisualDensity.compact,
                                                    icon: Icon(Icons.add_circle_outline_rounded, size: 18, color: accent),
                                                    onPressed: () => _openCreateDialog(
                                                      context,
                                                      initialDayPart: part,
                                                    ),
                                                  ),
                                                  if (stackItems.isNotEmpty)
                                                    Icon(
                                                      isCollapsed
                                                          ? Icons.expand_more_rounded
                                                          : Icons.expand_less_rounded,
                                                      size: 18,
                                                      color: Colors.grey,
                                                    ),
                                                ],
                                              ),
                                              if (stackItems.isNotEmpty) ...[
                                                const SizedBox(height: 6),
                                                ClipRRect(
                                                  borderRadius: BorderRadius.circular(3),
                                                  child: LinearProgressIndicator(
                                                    value: stackProgress,
                                                    minHeight: 4,
                                                    backgroundColor: accent.withValues(alpha: 0.15),
                                                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (!isCollapsed && stackItems.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        ...stackItems.map((hws) {
                                          return StackReorderSlot<HabitWithStats>(
                                            item: hws,
                                            accent: accent,
                                            isSameItem: (dragged) => dragged.habit.id == hws.habit.id,
                                            onReorderBefore: (dragged) =>
                                                context.read<HabitsCubit>().reorderHabitInLane(
                                                      dragged.habit,
                                                      hws.habit,
                                                    ),
                                            child: HabitCard(
                                              item: hws,
                                              enableDayPartDrag: true,
                                              isSelected: _selectedHabitId == hws.habit.id,
                                              onToggle: () {
                                                context.read<HabitsCubit>().toggleHabitForDate(hws.habit.id, todayStr);
                                              },
                                              onUseShield: () => _showFreezeReasonDialog(context, hws, todayStr),
                                              onLogJournal: () => _showMicroJournalDialog(context, hws, todayStr),
                                              onFocusHabit: () => _focusHabit(hws.habit),
                                              onCycleStatus: () => context.read<HabitsCubit>().cycleHabitWorkflowStatus(hws.habit),
                                              onMoveUpStack: () => context.read<HabitsCubit>().moveHabitToTopOfStack(hws.habit),
                                              onAssignDayPart: (targetPart) =>
                                                  context.read<HabitsCubit>().moveHabitToDayPart(hws.habit, targetPart),
                                              onTap: () {
                                                setState(() => _selectedHabitId = hws.habit.id);
                                                _openHabitDetail(context, hws);
                                              },
                                            ),
                                          );
                                        }),
                                        Builder(
                                          builder: (_) {
                                            final bottomTarget = stackItems.lastWhere(
                                              (h) => !h.isCompletedToday,
                                              orElse: () => stackItems.last,
                                            );
                                            return TrailingLaneDropZone<HabitWithStats>(
                                              accent: accent,
                                              isSameItem: (dragged) =>
                                                  dragged.habit.id == bottomTarget.habit.id,
                                              onDrop: (dragged) =>
                                                  context.read<HabitsCubit>().reorderHabitInLane(
                                                        dragged.habit,
                                                        bottomTarget.habit,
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
                ),

                // Tab 2: Weekly & Monthly Habit Summary + Top Streak Leaderboard
                ListView(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, listBottomPad),
                  children: [
                    HabitPeriodSummaryCard(
                      habits: allHabits,
                      allCompletions: allCompletions,
                    ),
                  ],
                ),

                // Tab 3: Calendar Heatmap across all habits or per-habit
                ListView(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, listBottomPad),
                  children: [
                    CalendarHabitHeatmap(
                      habits: allHabits,
                      allCompletions: allCompletions,
                    ),
                  ],
                ),
              ],
            );
          }

          return const SizedBox();
        },
      ),
      ),
    );
  }
}
