import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/di/service_locator.dart';
import '../../core/theme/color_palette.dart';
import '../../features/goals/data/repositories/goal_repository.dart';
import '../../features/habits/data/repositories/habit_repository.dart';
import '../../features/insights/domain/services/worklog_generator_service.dart';
import '../../features/insights/presentation/widgets/orbital_weekly_review_sheet.dart';
import '../../features/insights/presentation/widgets/standup_worklog_sheet.dart';
import '../../features/knowledge_base/data/repositories/note_repository.dart';
import '../../features/knowledge_base/presentation/widgets/note_editor_view.dart';
import '../../features/planner/data/repositories/planner_repository.dart';
import 'quick_capture_dialog.dart';

class _PaletteAction {
  final String title;
  final String subtitle;
  final String category;
  final IconData icon;
  final Color accent;
  final VoidCallback onExecute;

  const _PaletteAction({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required this.accent,
    required this.onExecute,
  });
}

/// Universal Ctrl+K / Cmd+K Quick-Jump Command Palette across Notes, Tasks, Goals, Habits & Actions.
class OrbitoCommandPalette extends StatefulWidget {
  final BuildContext hostContext;

  const OrbitoCommandPalette({
    super.key,
    required this.hostContext,
  });

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => OrbitoCommandPalette(hostContext: context),
    );
  }

  @override
  State<OrbitoCommandPalette> createState() => _OrbitoCommandPaletteState();
}

class _OrbitoCommandPaletteState extends State<OrbitoCommandPalette> {
  final TextEditingController _queryCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  List<_PaletteAction> _buildEntries(BuildContext navCtx, Color primaryColor) {
    final entries = <_PaletteAction>[
      _PaletteAction(
        title: 'Brief My Day (Audio Briefing)',
        subtitle: 'Hear top priorities, goal warnings & protected streaks',
        category: 'ACTION',
        icon: Icons.record_voice_over_rounded,
        accent: const Color(0xFFD4A253),
        onExecute: () {
          navCtx.go('/?action=briefing');
        },
      ),
      _PaletteAction(
        title: 'Open Orbital Weekly Review',
        subtitle: 'Swipe through weekly Focus, Habits, Goals & Vault story',
        category: 'ACTION',
        icon: Icons.auto_awesome_rounded,
        accent: const Color(0xFF9C8CE0),
        onExecute: () => OrbitalWeeklyReviewSheet.show(navCtx),
      ),
      _PaletteAction(
        title: 'Start 25m Deep Work Focus',
        subtitle: 'Jump straight into Focus Centre Pomodoro reactor',
        category: 'ACTION',
        icon: Icons.center_focus_strong_rounded,
        accent: primaryColor,
        onExecute: () => navCtx.go('/focus?mode=pomodoro'),
      ),
      _PaletteAction(
        title: 'Quick Capture Task / Note / Link',
        subtitle: 'Add a task, note or smart URL reminder',
        category: 'ACTION',
        icon: Icons.add_circle_outline_rounded,
        accent: primaryColor,
        onExecute: () {
          showModalBottomSheet(
            context: navCtx,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => const QuickCaptureDialog(),
          );
        },
      ),
      _PaletteAction(
        title: 'View All Keyboard Shortcuts',
        subtitle: 'Complete Web & Desktop hotkeys cheat sheet (Ctrl+/)',
        category: 'HELP',
        icon: Icons.keyboard_alt_outlined,
        accent: const Color(0xFF6B9E7B),
        onExecute: () => navCtx.go('/shortcuts'),
      ),
      _PaletteAction(
        title: 'Copy Today\'s Done & Standup Worklog',
        subtitle: 'Copy completed tasks, focus minutes & standup summary',
        category: 'ACTION',
        icon: Icons.assignment_turned_in_outlined,
        accent: primaryColor,
        onExecute: () => StandupWorklogSheet.show(
          navCtx,
          initialPreset: WorklogRangePreset.today,
          initialFormat: WorklogFormat.todayDone,
        ),
      ),
      _PaletteAction(
        title: 'Open Weekly Brag Sheet Studio (.md)',
        subtitle: 'Generate & copy formatted weekly accomplishments',
        category: 'ACTION',
        icon: Icons.content_paste_go_rounded,
        accent: const Color(0xFF818CF8),
        onExecute: () => StandupWorklogSheet.show(
          navCtx,
          initialPreset: WorklogRangePreset.thisWeek,
          initialFormat: WorklogFormat.markdownBrag,
        ),
      ),
      _PaletteAction(
        title: 'Start Open-Ended Count-Up Stopwatch',
        subtitle: 'Log ad-hoc focus minutes & credit directly to Task & Worklog',
        category: 'ACTION',
        icon: Icons.timer_rounded,
        accent: const Color(0xFFD4A253),
        onExecute: () => navCtx.go('/focus?mode=stopwatch'),
      ),
      _PaletteAction(
        title: 'Go to Planner (Checklist, Day Board & Time Blocks)',
        subtitle: 'Drag & drop Morning/Afternoon/Evening/Night tasks (Alt+2)',
        category: 'VIEW',
        icon: Icons.calendar_today_outlined,
        accent: const Color(0xFF5FA8D3),
        onExecute: () => navCtx.go('/planner'),
      ),
      _PaletteAction(
        title: 'Go to Knowledge Base & Constellation',
        subtitle: 'Folders, Wiki-links & interactive Second-Brain map (Alt+5)',
        category: 'VIEW',
        icon: Icons.auto_stories_outlined,
        accent: const Color(0xFF9C8CE0),
        onExecute: () => navCtx.go('/notes'),
      ),
      _PaletteAction(
        title: 'Go to Habits & Streaks',
        subtitle: 'Check in daily habits & Streak Freeze shields (Alt+4)',
        category: 'VIEW',
        icon: Icons.spa_outlined,
        accent: const Color(0xFF6B9E7B),
        onExecute: () => navCtx.go('/habits'),
      ),
      _PaletteAction(
        title: 'Go to Personal Insights',
        subtitle: 'AI Coach reports & verified telemetry (Alt+6)',
        category: 'VIEW',
        icon: Icons.insights_outlined,
        accent: const Color(0xFF4C9A9A),
        onExecute: () => navCtx.go('/insights'),
      ),
    ];

    if (sl.isRegistered<NoteRepository>()) {
      final notesRepo = sl<NoteRepository>();
      for (final folder in notesRepo.getAllFolders()) {
        entries.add(
          _PaletteAction(
            title: folder.name,
            subtitle: 'Vault Folder',
            category: 'FOLDER',
            icon: Icons.folder_rounded,
            accent: const Color(0xFF9C8CE0),
            onExecute: () => navCtx.go('/notes'),
          ),
        );
      }
      for (final note in notesRepo.getAllNotes().take(40)) {
        entries.add(
          _PaletteAction(
            title: note.title.isEmpty ? 'Untitled Note' : note.title,
            subtitle: note.tags.isEmpty ? 'Knowledge Base Note' : note.tags.map((t) => '#$t').join(' '),
            category: 'NOTE',
            icon: Icons.description_outlined,
            accent: const Color(0xFF4C9A9A),
            onExecute: () {
              Navigator.of(navCtx).push(
                MaterialPageRoute(
                  builder: (_) => NoteEditorView(
                    note: note,
                    onSave: (updated) => notesRepo.saveNote(updated),
                  ),
                ),
              );
            },
          ),
        );
      }
    }

    if (sl.isRegistered<PlannerRepository>()) {
      for (final task in sl<PlannerRepository>().getAllTasks().take(40)) {
        entries.add(
          _PaletteAction(
            title: task.title,
            subtitle: 'Task • ${task.plannedDate} • ${task.dayPart.displayName}',
            category: 'TASK',
            icon: task.isCompleted ? Icons.check_circle : Icons.radio_button_unchecked,
            accent: const Color(0xFF5FA8D3),
            onExecute: () => navCtx.go('/planner'),
          ),
        );
      }
    }

    if (sl.isRegistered<GoalRepository>()) {
      for (final goal in sl<GoalRepository>().getAllGoals().take(25)) {
        entries.add(
          _PaletteAction(
            title: goal.title,
            subtitle: '${goal.timeframe.displayName} • ${goal.calculateEffectiveProgress()}%',
            category: 'GOAL',
            icon: Icons.flag_rounded,
            accent: const Color(0xFFD4A253),
            onExecute: () => navCtx.go('/planner?tab=goals'),
          ),
        );
      }
    }

    if (sl.isRegistered<HabitRepository>()) {
      for (final habit in sl<HabitRepository>().getHabits().take(25)) {
        entries.add(
          _PaletteAction(
            title: habit.title,
            subtitle: 'Habit • ${habit.category}',
            category: 'HABIT',
            icon: Icons.repeat_rounded,
            accent: const Color(0xFF6B9E7B),
            onExecute: () => navCtx.go('/habits'),
          ),
        );
      }
    }

    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final q = _query.trim().toLowerCase();
    final all = _buildEntries(widget.hostContext, primaryColor);
    final filtered = (q.isEmpty
            ? all
            : all.where(
                (item) =>
                    item.title.toLowerCase().contains(q) ||
                    item.subtitle.toLowerCase().contains(q) ||
                    item.category.toLowerCase().contains(q),
              ))
        .take(18)
        .toList();

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 36),
      backgroundColor: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
              child: TextField(
                controller: _queryCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Jump to Notes, Tasks, Goals, Habits or Actions...',
                  prefixIcon: Icon(Icons.search_rounded, color: primaryColor),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_query.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _queryCtrl.clear();
                            setState(() => _query = '');
                          },
                        ),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          widget.hostContext.go('/shortcuts');
                        },
                        child: const Text('Shortcuts', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                  border: InputBorder.none,
                ),
                onChanged: (val) => setState(() => _query = val),
                onSubmitted: (_) {
                  if (filtered.isNotEmpty) {
                    Navigator.of(context).pop();
                    filtered.first.onExecute();
                  }
                },
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: filtered.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(28),
                      child: Text(
                        'No matching commands or items.',
                        style: TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      itemBuilder: (ctx, i) {
                        final item = filtered[i];
                        return ListTile(
                          dense: true,
                          leading: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: item.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(item.icon, size: 17, color: item.accent),
                          ),
                          title: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: item.accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item.category,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: item.accent,
                              ),
                            ),
                          ),
                          onTap: () {
                            Navigator.of(context).pop();
                            item.onExecute();
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
