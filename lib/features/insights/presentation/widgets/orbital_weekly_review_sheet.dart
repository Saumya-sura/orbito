import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../focus/data/repositories/focus_repository.dart';
import '../../../focus/domain/services/focus_gamification_engine.dart';
import '../../../goals/data/repositories/goal_repository.dart';
import '../../../goals/domain/models/goal.dart';
import '../../../habits/data/repositories/habit_repository.dart';
import '../../../habits/domain/models/habit_completion.dart';
import '../../../habits/domain/services/streak_calculator.dart';
import '../../../knowledge_base/data/repositories/note_repository.dart';
import '../../../knowledge_base/domain/models/note.dart';
import '../../../planner/data/repositories/planner_repository.dart';

/// Weekly "Orbital Review" swipeable story recap sheet summarizing Focus, Habits, Goals,
/// Tasks & Second Brain notes with 1-tap Vault Markdown archive.
class OrbitalWeeklyReviewSheet extends StatefulWidget {
  const OrbitalWeeklyReviewSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const OrbitalWeeklyReviewSheet(),
    );
  }

  @override
  State<OrbitalWeeklyReviewSheet> createState() => _OrbitalWeeklyReviewSheetState();
}

class _OrbitalWeeklyReviewSheetState extends State<OrbitalWeeklyReviewSheet> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;
  bool _savedToVault = false;

  late FocusTaskPeriodSummary _focusSummary;
  late double _habitWeeklyRate;
  late String _topHabitName;
  late int _topHabitStreak;
  late List<Goal> _activeGoals;
  late List<Note> _recentNotes;

  @override
  void initState() {
    super.initState();
    _loadMetrics();
  }

  void _loadMetrics() {
    final focusSessions = sl.isRegistered<FocusRepository>()
        ? sl<FocusRepository>().getAllSessions()
        : const [];
    final tasks = sl.isRegistered<PlannerRepository>()
        ? sl<PlannerRepository>().getAllTasks()
        : const [];
    _focusSummary = FocusAnalyticsEngine.computePeriodSummary(
      sessions: List.from(focusSessions),
      tasks: List.from(tasks),
      isWeekly: true,
    );

    if (sl.isRegistered<HabitRepository>()) {
      final hRepo = sl<HabitRepository>();
      final habits = hRepo.getHabits();
      final allComp = <HabitCompletion>[];
      int bestStreak = 0;
      String bestTitle = 'None yet';
      for (final h in habits) {
        final c = hRepo.getCompletionsForHabit(h.id);
        allComp.addAll(c);
        final st = StreakCalculator.calculateCurrentStreak(habit: h, completions: c);
        if (st >= bestStreak && st > 0) {
          bestStreak = st;
          bestTitle = h.title;
        }
      }
      final habitSummary = StreakCalculator.computePeriodSummary(
        habits: habits,
        allCompletions: allComp,
        isMonthly: false,
      );
      _habitWeeklyRate = habitSummary.overallRate;
      _topHabitName = bestTitle;
      _topHabitStreak = bestStreak;
    } else {
      _habitWeeklyRate = 0.0;
      _topHabitName = 'None yet';
      _topHabitStreak = 0;
    }

    _activeGoals = sl.isRegistered<GoalRepository>()
        ? sl<GoalRepository>().getAllGoals().where((g) => g.status == GoalStatus.active).toList()
        : [];

    final weekCutoff = DateTime.now().subtract(const Duration(days: 7));
    _recentNotes = sl.isRegistered<NoteRepository>()
        ? sl<NoteRepository>()
            .getAllNotes()
            .where((n) => n.updatedAt.isAfter(weekCutoff))
            .toList()
        : [];
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _saveReviewNote() async {
    if (!sl.isRegistered<NoteRepository>() || _savedToVault) return;
    final avgGoalPct = _activeGoals.isEmpty
        ? 0
        : (_activeGoals.fold<int>(0, (s, g) => s + g.calculateEffectiveProgress()) /
                _activeGoals.length)
            .round();
    final dateLabel = DateFormat('MMM d, yyyy').format(DateTime.now());
    final body = '''
> [!TIP] Orbital Weekly Review • ${_focusSummary.rangeLabel}
> Deep Focus: **${_focusSummary.totalFocusMinutes}m** across **${_focusSummary.sessionCount}** sessions (${_focusSummary.totalXp} XP).

## Highlights
- **Tasks Completed:** ${_focusSummary.tasksCompleted} of ${_focusSummary.tasksPlanned} (${(_focusSummary.taskCompletionRate * 100).round()}%)
- **Habit Consistency:** ${(_habitWeeklyRate * 100).round()}% • Top streak: $_topHabitName (${_topHabitStreak}d)
- **Active Goals Pace:** $avgGoalPct% average across ${_activeGoals.length} active goals
- **Knowledge Base Activity:** ${_recentNotes.length} notes touched this week

>>> Notes Touched This Week
${_recentNotes.isEmpty ? '- No notes edited this week.' : _recentNotes.take(8).map((n) => '- [[${n.title}]]').join('\n')}
<<<

## Next Week's Intention
- [ ] Lock in Monday's Top 3 Priorities
- [ ] Protect daily deep work blocks
''';

    final reviewNote = Note(
      id: const Uuid().v4(),
      title: 'Orbital Review — $dateLabel',
      content: body.trim(),
      noteType: NoteType.journal,
      tags: const ['weekly-review', 'orbital'],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await sl<NoteRepository>().saveNote(reviewNote);
    if (!mounted) return;
    setState(() => _savedToVault = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Saved Orbital Weekly Review note to Knowledge Base Vault!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final avgGoalPct = _activeGoals.isEmpty
        ? 0
        : (_activeGoals.fold<int>(0, (s, g) => s + g.calculateEffectiveProgress()) /
                _activeGoals.length)
            .round();

    final slides = <Widget>[
      _StorySlideCard(
        badge: 'SLIDE 1 / 4 • FOCUS & FLOW',
        title: '${_focusSummary.totalFocusMinutes}m Deep Focus',
        subtitle: '${_focusSummary.sessionCount} sessions completed • ${_focusSummary.totalXp} XP earned',
        accent: primaryColor,
        icon: Icons.center_focus_strong_rounded,
        bullets: [
          'Locked In sessions: ${_focusSummary.lockedInCount}',
          'Steady sessions: ${_focusSummary.steadyCount}',
          'Top category: ${_focusSummary.topCategory ?? 'Deep Work'}',
          'Period: ${_focusSummary.rangeLabel}',
        ],
      ),
      _StorySlideCard(
        badge: 'SLIDE 2 / 4 • HABITS & MOMENTUM',
        title: '${(_habitWeeklyRate * 100).round()}% Weekly Habits',
        subtitle: 'Top active streak: $_topHabitName (${_topHabitStreak}d)',
        accent: const Color(0xFF6B9E7B),
        icon: Icons.local_fire_department_rounded,
        bullets: [
          'Consistency protects long-term trajectory.',
          'Tap the Shield icon on any Habit Card to use a Streak Freeze.',
          'Attach 1-line Micro-Journals on check-in to record insights.',
        ],
      ),
      _StorySlideCard(
        badge: 'SLIDE 3 / 4 • GOALS & TASKS',
        title: '$avgGoalPct% Avg Goal Progress',
        subtitle: '${_focusSummary.tasksCompleted} tasks completed across ${_activeGoals.length} active goals',
        accent: const Color(0xFFD4A253),
        icon: Icons.flag_rounded,
        bullets: _activeGoals.isEmpty
            ? const ['No active goals yet — add a Weekly Goal inside Planner!']
            : _activeGoals
                .take(4)
                .map((g) => '${g.title} — ${g.calculateEffectiveProgress()}%')
                .toList(),
      ),
      _StorySlideCard(
        badge: 'SLIDE 4 / 4 • SECOND BRAIN ARCHIVE',
        title: '${_recentNotes.length} Notes Updated',
        subtitle: 'Your Knowledge Base & Focus learnings from this week',
        accent: const Color(0xFF9C8CE0),
        icon: Icons.auto_stories_rounded,
        bullets: _recentNotes.isEmpty
            ? const ['Start capturing meeting specs, book notes & [[wiki-links]].']
            : _recentNotes.take(4).map((n) => n.title).toList(),
        actionButton: ElevatedButton.icon(
          onPressed: _savedToVault ? null : _saveReviewNote,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF9C8CE0),
            foregroundColor: Colors.white,
          ),
          icon: Icon(_savedToVault ? Icons.check : Icons.bookmark_add_rounded, size: 17),
          label: Text(_savedToVault ? 'Saved to Vault' : 'Save Weekly Review to Vault'),
        ),
      ),
    ];

    return Container(
      margin: const EdgeInsets.only(top: 48),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 18, color: primaryColor),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Weekly Orbital Review',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 310,
              child: PageView.builder(
                controller: _pageController,
                itemCount: slides.length,
                onPageChanged: (idx) => setState(() => _pageIndex = idx),
                itemBuilder: (_, idx) => slides[idx],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _pageIndex > 0
                      ? () => _pageController.previousPage(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          )
                      : null,
                  child: const Text('Previous'),
                ),
                Row(
                  children: List.generate(
                    slides.length,
                    (idx) => Container(
                      width: _pageIndex == idx ? 18 : 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: _pageIndex == idx
                            ? primaryColor
                            : primaryColor.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _pageIndex < slides.length - 1
                      ? () => _pageController.nextPage(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          )
                      : () => Navigator.of(context).pop(),
                  child: Text(_pageIndex < slides.length - 1 ? 'Next' : 'Done'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StorySlideCard extends StatelessWidget {
  final String badge;
  final String title;
  final String subtitle;
  final Color accent;
  final IconData icon;
  final List<String> bullets;
  final Widget? actionButton;

  const _StorySlideCard({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.icon,
    required this.bullets,
    this.actionButton,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF161F1C), accent.withValues(alpha: 0.16)]
              : [const Color(0xFFF6F7F5), accent.withValues(alpha: 0.12)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  badge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ListView(
              children: bullets
                  .map(
                    (b) => Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.circle, size: 6, color: accent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(b, style: const TextStyle(fontSize: 12.5, height: 1.35)),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          if (actionButton != null) ...[
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: actionButton!),
          ],
        ],
      ),
    );
  }
}
