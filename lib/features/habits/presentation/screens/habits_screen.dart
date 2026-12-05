import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/day_part_badge.dart';
import '../../data/repositories/habit_repository.dart';
import '../../domain/models/habit_completion.dart';
import '../cubit/habits_cubit.dart';
import '../cubit/habits_state.dart';
import '../widgets/calendar_habit_heatmap.dart';
import '../widgets/habit_card.dart';
import '../widgets/habit_form_dialog.dart';
import '../widgets/habit_period_summary_card.dart';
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
  DayPart? _selectedDayPartFilter;
  final Set<DayPart> _collapsedStacks = {};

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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final isMobile = MediaQuery.sizeOf(context).width < 800;

    return Scaffold(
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
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'TODAY\'S HABIT COMPLETION',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${state.totalCompletedToday} of ${state.totalScheduledToday} done',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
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
                    const SizedBox(height: 16),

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

                    // Time of Day Filter Chips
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
                              child: ChoiceChip(
                                avatar: Icon(
                                  part.icon,
                                  size: 14,
                                  color: isSelected ? Colors.white : accent,
                                ),
                                label: Text(
                                  '${part.shortLabel} ($count)',
                                  style: TextStyle(
                                    color: isSelected ? Colors.white : null,
                                  ),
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
                            : DayPart.ordered.where(
                                (p) => habits.any((h) => h.habit.dayPart == p),
                              ).toList();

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
                            padding: const EdgeInsets.only(bottom: 14),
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
                                        color: isNow
                                            ? accent.withValues(alpha: 0.6)
                                            : accent.withValues(alpha: 0.22),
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
                                                    '${part.timeRangeLabel} • $doneCount/${stackItems.length} done',
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      color: Colors.grey,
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
                                            Icon(
                                              isCollapsed
                                                  ? Icons.expand_more_rounded
                                                  : Icons.expand_less_rounded,
                                              size: 18,
                                              color: Colors.grey,
                                            ),
                                          ],
                                        ),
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
                                    ),
                                  ),
                                ),
                                if (!isCollapsed) ...[
                                  const SizedBox(height: 8),
                                  ...stackItems.map((hws) {
                                    return HabitCard(
                                      item: hws,
                                      onToggle: () {
                                        context.read<HabitsCubit>().toggleHabitForDate(hws.habit.id, todayStr);
                                      },
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (ctx) => HabitDetailScreen(
                                              item: hws,
                                              onToggleDate: (dStr) {
                                                context.read<HabitsCubit>().toggleHabitForDate(hws.habit.id, dStr);
                                              },
                                              onUpdate: (updated) {
                                                context.read<HabitsCubit>().saveHabit(updated);
                                              },
                                              onDelete: () {
                                                context.read<HabitsCubit>().deleteHabit(hws.habit.id);
                                              },
                                            ),
                                          ),
                                        );
                                      },
                                    );
                                  }),
                                ],
                              ],
                            ),
                          );
                        }).toList();
                      }(),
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
    );
  }
}
