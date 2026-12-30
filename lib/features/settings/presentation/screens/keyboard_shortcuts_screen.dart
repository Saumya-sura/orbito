import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/orbito_ambient_canvas.dart';
import '../../../../shared/widgets/orbito_command_palette.dart';

class _ShortcutItem {
  final List<String> keys;
  final String title;
  final String description;
  final VoidCallback? onTry;

  const _ShortcutItem({
    required this.keys,
    required this.title,
    required this.description,
    this.onTry,
  });
}

/// Dedicated Web & Desktop Keyboard Shortcuts Directory + Power Controls guide.
class KeyboardShortcutsScreen extends StatelessWidget {
  const KeyboardShortcutsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final isMobile = MediaQuery.sizeOf(context).width < 800;

    final sections = <({String title, IconData icon, Color accent, List<_ShortcutItem> items})>[
      (
        title: 'COMMAND PALETTE & GLOBAL',
        icon: Icons.terminal_rounded,
        accent: primaryColor,
        items: [
          _ShortcutItem(
            keys: const ['Ctrl / Cmd', 'K'],
            title: 'Universal Command Palette',
            description: 'Jump to any Note, Task, Goal, Habit, Folder, or quick action.',
            onTry: () => OrbitoCommandPalette.show(context),
          ),
          _ShortcutItem(
            keys: const ['Ctrl / Cmd', '/'],
            title: 'Open Keyboard Shortcuts Guide',
            description: 'Jump directly to this shortcuts reference from anywhere.',
          ),
          _ShortcutItem(
            keys: const ['Ctrl / Cmd', 'Z'],
            title: 'Global Undo Last Action',
            description: 'Restore deleted Tasks, Habits, Notes, or Goals within 6 seconds from anywhere.',
          ),
        ],
      ),
      (
        title: 'GLOBAL VIEW NAVIGATION',
        icon: Icons.explore_outlined,
        accent: const Color(0xFF4C9A9A),
        items: [
          _ShortcutItem(
            keys: const ['Alt', '1'],
            title: 'Home Dashboard',
            description: 'Morning brief, today telemetry & quick widgets.',
            onTry: () => context.go('/'),
          ),
          _ShortcutItem(
            keys: const ['Alt', '2'],
            title: 'Daily Planner, Board & Goals',
            description: 'Checklist, Jira DayPart Board, Hourly Timeline, Weekly & Monthly Goals.',
            onTry: () => context.go('/planner'),
          ),
          _ShortcutItem(
            keys: const ['Alt', '3'],
            title: 'Focus Centre',
            description: 'Pomodoro, Custom Timer, Zen Mode, Soundscapes & Flow Analytics.',
            onTry: () => context.go('/focus'),
          ),
          _ShortcutItem(
            keys: const ['Alt', '4'],
            title: 'Habits & Consistency',
            description: 'Daily check-ins, Streak Shields, Micro-Journals & Heatmaps.',
            onTry: () => context.go('/habits'),
          ),
          _ShortcutItem(
            keys: const ['Alt', '5'],
            title: 'Knowledge Base & Constellation',
            description: 'Vault folders, Markdown notes, Callouts & Second-Brain map.',
            onTry: () => context.go('/notes'),
          ),
          _ShortcutItem(
            keys: const ['Alt', '6'],
            title: 'Personal Insights & Orbital Review',
            description: 'AI Coach reports, weekly Orbital Review story & consistency trends.',
            onTry: () => context.go('/insights'),
          ),
          _ShortcutItem(
            keys: const ['Alt', '7'],
            title: 'Settings & Sync',
            description: 'Cloud backup, Android widgets preview & app preferences.',
            onTry: () => context.go('/settings'),
          ),
        ],
      ),
      (
        title: 'KNOWLEDGE BASE EDITOR',
        icon: Icons.auto_stories_outlined,
        accent: const Color(0xFF9C8CE0),
        items: const [
          _ShortcutItem(
            keys: ['[['],
            title: 'Insert [[Wiki-Link]]',
            description: 'Pop up live note search & build two-way backlinks automatically.',
          ),
          _ShortcutItem(
            keys: ['/'],
            title: 'Slash Commands Menu',
            description: 'Insert /tip, /important, /warning, /idea, /toggle, /meeting, /book, /sprint.',
          ),
          _ShortcutItem(
            keys: ['>', '[!TIP]'],
            title: 'Obsidian Callout Card',
            description: 'Render color-coded TIP, IMPORTANT, WARNING, IDEA, CAUTION & NOTE cards.',
          ),
          _ShortcutItem(
            keys: ['>>>', 'Title'],
            title: 'Collapsible Toggle Section',
            description: 'Wrap long notes between >>> Header and <<< to expand/collapse in preview.',
          ),
          _ShortcutItem(
            keys: ['850px+', 'Reference'],
            title: 'Dual-Note Side-by-Side Reference',
            description: 'Open any second note in a docked read-only pane on wide screens and cite it with [[Link]].',
          ),
        ],
      ),
      (
        title: 'PLANNER & HABITS TICKET HOTKEYS',
        icon: Icons.keyboard_alt_outlined,
        accent: const Color(0xFF4FB291),
        items: [
          _ShortcutItem(
            keys: const ['J', 'K'],
            title: 'Select Next / Previous Ticket',
            description: 'Move highlight down (J) or up (K) and auto-scroll across Planner tasks and Habit stacks.',
            onTry: () => context.go('/planner'),
          ),
          _ShortcutItem(
            keys: const ['Shift', 'J / K'],
            title: 'Reorder Ticket 1-2-3 Within Current Lane',
            description: 'Shift the selected task or habit down (Shift+J) or up (Shift+K) in stack_order without dragging.',
            onTry: () => context.go('/planner'),
          ),
          _ShortcutItem(
            keys: const ['Space'],
            title: 'Toggle Selected Ticket Done',
            description: 'Complete or reopen the highlighted task or habit without reaching for the mouse.',
            onTry: () => context.go('/planner'),
          ),
          _ShortcutItem(
            keys: const ['M', '1-5'],
            title: 'Move Ticket Between DayPart Buckets',
            description: 'Open quick DayPart picker and press 1-5 to move into Morning, Afternoon, Evening, Night, or Anytime.',
            onTry: () => context.go('/habits'),
          ),
          _ShortcutItem(
            keys: const ['F'],
            title: 'Launch Focus Timer for Selected Ticket',
            description: 'Start a Pomodoro/Focus session directly for the active task or habit.',
            onTry: () => context.go('/planner'),
          ),
        ],
      ),
      (
        title: 'PLANNER DRAG & DROP',
        icon: Icons.view_kanban_outlined,
        accent: const Color(0xFFD4A253),
        items: [
          _ShortcutItem(
            keys: const ['Drag', 'Up / Down'],
            title: 'Reorder 1-2-3 Within the Same Lane or Stack',
            description: 'Drag onto any ticket insertion line (or trailing Move to bottom slot) to lock exact stack_order.',
            onTry: () => context.go('/planner'),
          ),
          _ShortcutItem(
            keys: const ['Drag', 'DayPart Lane'],
            title: 'Move Tasks & Habits Across DayPart Buckets',
            description: 'Switch Planner or Habits to Day Board (or Stack chips) for Jira-style cross-lane dragging.',
            onTry: () => context.go('/planner'),
          ),
          _ShortcutItem(
            keys: const ['Drag', 'Hour Slot'],
            title: 'Block Time on Hourly Timeline (06:00 - 22:00)',
            description: 'Drop backlog tasks onto hours or tap Auto-Plan Day to pack free hours.',
            onTry: () => context.go('/planner'),
          ),
        ],
      ),
    ];

    return Scaffold(
      backgroundColor: context.orbitoScaffoldBg,
      appBar: AppBar(
        title: const Text('Web Keyboard Shortcuts'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go('/settings'),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => OrbitoCommandPalette.show(context),
            icon: const Icon(Icons.search_rounded, size: 17),
            label: const Text('Palette'),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 14, 20, isMobile ? 96 : 36),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: isDark ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: primaryColor.withValues(alpha: 0.28)),
            ),
            child: Row(
              children: [
                Icon(Icons.keyboard_alt_outlined, color: primaryColor, size: 28),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ORBITO WEB POWER SHORTCUTS',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Navigate views, capture thoughts fast, drag Jira-style day boards, and write Markdown without touching the mouse.',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          ...sections.map(
            (section) => Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(section.icon, size: 15, color: section.accent),
                      const SizedBox(width: 6),
                      Text(
                        section.title,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: section.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  CalmCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: Column(
                      children: [
                        for (int i = 0; i < section.items.length; i++) ...[
                          _buildShortcutRow(
                            context,
                            section.items[i],
                            section.accent,
                            isDark,
                          ),
                          if (i < section.items.length - 1) const Divider(height: 1),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShortcutRow(
    BuildContext context,
    _ShortcutItem item,
    Color accent,
    bool isDark,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  item.description,
                  style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ...item.keys.map(
                (k) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: isDark ? Colors.white24 : Colors.black12,
                    ),
                  ),
                  child: Text(
                    k,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
              ),
              if (item.onTry != null)
                IconButton(
                  icon: Icon(Icons.arrow_forward_rounded, size: 17, color: accent),
                  tooltip: 'Open',
                  visualDensity: VisualDensity.compact,
                  onPressed: item.onTry,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
