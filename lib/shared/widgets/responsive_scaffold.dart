import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/focus_session_controller.dart';
import '../../core/services/global_undo_service.dart';
import '../../core/theme/color_palette.dart';
import '../../features/focus/presentation/widgets/focus_completion_alarm_dialog.dart';
import 'orbito_ambient_canvas.dart';
import 'orbito_command_palette.dart';
import 'orbito_logo_mark.dart';
import 'quick_capture_dialog.dart';

class _NavDestinationSpec {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const _NavDestinationSpec({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });
}

class ResponsiveScaffold extends StatelessWidget {
  final Widget child;
  final int currentIndex;
  final String currentLocation;

  const ResponsiveScaffold({
    super.key,
    required this.child,
    required this.currentIndex,
    this.currentLocation = '/',
  });

  static const List<_NavDestinationSpec> _desktopDestinations = [
    _NavDestinationSpec(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavDestinationSpec(
      label: 'Planner',
      icon: Icons.calendar_today_outlined,
      selectedIcon: Icons.calendar_today_rounded,
    ),
    _NavDestinationSpec(
      label: 'Focus',
      icon: Icons.center_focus_strong_outlined,
      selectedIcon: Icons.center_focus_strong_rounded,
    ),
    _NavDestinationSpec(
      label: 'Habits',
      icon: Icons.spa_outlined,
      selectedIcon: Icons.spa_rounded,
    ),
    _NavDestinationSpec(
      label: 'Notes',
      icon: Icons.auto_stories_outlined,
      selectedIcon: Icons.auto_stories_rounded,
    ),
    _NavDestinationSpec(
      label: 'Insights',
      icon: Icons.auto_awesome_outlined,
      selectedIcon: Icons.auto_awesome_rounded,
    ),
    _NavDestinationSpec(
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
  ];

  static const List<_NavDestinationSpec> _mobileDestinations = [
    _NavDestinationSpec(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavDestinationSpec(
      label: 'Planner',
      icon: Icons.calendar_today_outlined,
      selectedIcon: Icons.calendar_today_rounded,
    ),
    _NavDestinationSpec(
      label: 'Habits',
      icon: Icons.spa_outlined,
      selectedIcon: Icons.spa_rounded,
    ),
    _NavDestinationSpec(
      label: 'Notes',
      icon: Icons.auto_stories_outlined,
      selectedIcon: Icons.auto_stories_rounded,
    ),
    _NavDestinationSpec(
      label: 'Insights',
      icon: Icons.auto_awesome_outlined,
      selectedIcon: Icons.auto_awesome_rounded,
    ),
  ];

  void _onNavigationItemTapped(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go('/');
        break;
      case 1:
        context.go('/planner');
        break;
      case 2:
        context.go('/focus');
        break;
      case 3:
        context.go('/habits');
        break;
      case 4:
        context.go('/notes');
        break;
      case 5:
        context.go('/insights');
        break;
      case 6:
        context.go('/settings');
        break;
    }
  }

  void _onMobileNavigationItemTapped(BuildContext context, int mobileIdx) {
    switch (mobileIdx) {
      case 0:
        context.go('/');
        break;
      case 1:
        context.go('/planner');
        break;
      case 2:
        context.go('/habits');
        break;
      case 3:
        context.go('/notes');
        break;
      case 4:
        context.go('/insights');
        break;
    }
  }

  int _mobileSelectedIndex(int idx) {
    switch (idx) {
      case 0:
        return 0;
      case 1:
        return 1;
      case 3:
        return 2;
      case 4:
        return 3;
      case 5:
        return 4;
      default:
        return 0;
    }
  }

  void _openQuickCapture(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const QuickCaptureDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 800;
    final isWideDesktop = screenWidth >= 1080;
    final spec = context.orbitoTheme;
    final p = spec.palette;

    final Widget scaffoldContent;
    if (isDesktop) {
      scaffoldContent = OrbitoAmbientCanvas(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Row(
            children: [
              _ModernSidebarDock(
                isWide: isWideDesktop,
                selectedIndex: currentIndex,
                onSelect: (idx) => _onNavigationItemTapped(context, idx),
                onQuickCapture: () => _openQuickCapture(context),
                onOpenPalette: () => OrbitoCommandPalette.show(context),
                onOpenShortcuts: () => context.go('/shortcuts'),
              ),
              Expanded(
                child: FocusAlarmHostOverlay(
                  currentLocation: currentLocation,
                  child: Column(
                    children: [
                      _LiveFocusMiniBar(currentLocation: currentLocation),
                      Expanded(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1220),
                            child: child,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      final showMobileQuickFab =
          currentLocation == '/' || currentLocation.startsWith('/habits');

      scaffoldContent = OrbitoAmbientCanvas(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: FocusAlarmHostOverlay(
            currentLocation: currentLocation,
            child: Column(
              children: [
                _LiveFocusMiniBar(
                  currentLocation: currentLocation,
                  isMobile: true,
                ),
                Expanded(child: child),
              ],
            ),
          ),
          floatingActionButton: showMobileQuickFab
              ? Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: p.primary.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: FloatingActionButton(
                    onPressed: () => _openQuickCapture(context),
                    backgroundColor: p.primary,
                    foregroundColor: p.onPrimary,
                    elevation: 0,
                    shape: const CircleBorder(),
                    child: const Icon(Icons.add_rounded, size: 26),
                  ),
                )
              : null,
          bottomNavigationBar: _FloatingCapsuleNavBar(
            selectedIndex: _mobileSelectedIndex(currentIndex),
            onSelect: (idx) => _onMobileNavigationItemTapped(context, idx),
          ),
        ),
      );
    }

    // Power-user Web & Desktop keyboard shortcuts (Ctrl/Cmd+K for Palette, Ctrl/Cmd+/ for Shortcuts, Alt+1..7 for views)
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            OrbitoCommandPalette.show(context),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            OrbitoCommandPalette.show(context),
        const SingleActivator(LogicalKeyboardKey.slash, control: true): () =>
            context.go('/shortcuts'),
        const SingleActivator(LogicalKeyboardKey.slash, meta: true): () =>
            context.go('/shortcuts'),
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () {
          if (FocusManager.instance.primaryFocus?.context?.widget
              is! EditableText) {
            GlobalUndoService().undoLatest();
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () {
          if (FocusManager.instance.primaryFocus?.context?.widget
              is! EditableText) {
            GlobalUndoService().undoLatest();
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyQ, control: true): () =>
            _openQuickCapture(context),
        const SingleActivator(LogicalKeyboardKey.keyQ, meta: true): () =>
            _openQuickCapture(context),
        const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () =>
            context.go('/'),
        const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
            context.go('/planner'),
        const SingleActivator(LogicalKeyboardKey.digit3, alt: true): () =>
            context.go('/focus'),
        const SingleActivator(LogicalKeyboardKey.digit4, alt: true): () =>
            context.go('/habits'),
        const SingleActivator(LogicalKeyboardKey.digit5, alt: true): () =>
            context.go('/notes'),
        const SingleActivator(LogicalKeyboardKey.digit6, alt: true): () =>
            context.go('/insights'),
        const SingleActivator(LogicalKeyboardKey.digit7, alt: true): () =>
            context.go('/settings'),
      },
      child: scaffoldContent,
    );
  }
}

class _ModernSidebarDock extends StatelessWidget {
  final bool isWide;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onQuickCapture;
  final VoidCallback onOpenPalette;
  final VoidCallback onOpenShortcuts;

  const _ModernSidebarDock({
    required this.isWide,
    required this.selectedIndex,
    required this.onSelect,
    required this.onQuickCapture,
    required this.onOpenPalette,
    required this.onOpenShortcuts,
  });

  @override
  Widget build(BuildContext context) {
    final spec = context.orbitoTheme;
    final p = spec.palette;
    final width = isWide ? 220.0 : 84.0;

    return Container(
      width: width,
      decoration: BoxDecoration(
        color: p.usesGlass ? p.sidebar.withValues(alpha: 0.86) : p.sidebar,
        border: Border(right: BorderSide(color: p.border, width: 1)),
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 14 : 10,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment:
                isWide ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
            children: [
              // Brand Crest (Logo B — Spatial Glass Portal Dark App Icon)
              Row(
                mainAxisAlignment: isWide
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  const OrbitoLogoMark(size: 36),
                  if (isWide) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Orbito',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: p.textMain,
                            ),
                          ),
                          Text(
                            'OPT ${spec.visualTheme.optionNumber}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: p.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),

              // Quick Capture Pill Button
              if (isWide)
                ElevatedButton.icon(
                  onPressed: onQuickCapture,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.primary,
                    foregroundColor: p.onPrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(
                    'Quick Capture',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                )
              else
                IconButton.filled(
                  onPressed: onQuickCapture,
                  style: IconButton.styleFrom(
                    backgroundColor: p.primary,
                    foregroundColor: p.onPrimary,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  tooltip: 'Quick Capture',
                ),
              const SizedBox(height: 8),

              // Search / Command Palette Trigger
              if (isWide)
                InkWell(
                  onTap: onOpenPalette,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceInset,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, size: 16, color: p.textMuted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Jump to...',
                            style: TextStyle(fontSize: 12, color: p.textMuted),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: p.border),
                          ),
                          child: Text(
                            '⌘K',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: p.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                IconButton(
                  onPressed: onOpenPalette,
                  icon: const Icon(Icons.search_rounded, size: 20),
                  tooltip: 'Command Palette (Ctrl+K)',
                ),
              const SizedBox(height: 14),

              // Nav Destinations
              Expanded(
                child: ListView.separated(
                  itemCount: ResponsiveScaffold._desktopDestinations.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, idx) {
                    final dest = ResponsiveScaffold._desktopDestinations[idx];
                    final selected = idx == selectedIndex;
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => onSelect(idx),
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: EdgeInsets.symmetric(
                            horizontal: isWide ? 12 : 8,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: selected ? p.primaryTint : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? p.primary.withValues(alpha: 0.35)
                                  : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: isWide
                                ? MainAxisAlignment.start
                                : MainAxisAlignment.center,
                            children: [
                              Icon(
                                selected ? dest.selectedIcon : dest.icon,
                                size: 20,
                                color: selected ? p.primary : p.textMuted,
                              ),
                              if (isWide) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    dest.label,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: selected ? p.textMain : p.textMuted,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: p.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Shortcuts Footer
              if (isWide)
                InkWell(
                  onTap: onOpenShortcuts,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceInset.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.keyboard_alt_outlined,
                          size: 16,
                          color: p.textMuted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Shortcuts',
                            style: TextStyle(fontSize: 12, color: p.textMuted),
                          ),
                        ),
                        Text(
                          'Ctrl+/',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: p.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                IconButton(
                  onPressed: onOpenShortcuts,
                  icon: const Icon(Icons.keyboard_alt_outlined, size: 19),
                  tooltip: 'Web Keyboard Shortcuts (Ctrl+/)',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingCapsuleNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _FloatingCapsuleNavBar({
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final spec = context.orbitoTheme;
    final p = spec.palette;
    final barBg = p.usesGlass ? p.glassSurface : p.surface;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: RepaintBoundary(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Container(
              height: 62,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(
                color: barBg.withValues(alpha: spec.isDark ? 0.94 : 0.96),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.alphaBlend(
                      p.specularRim.withValues(alpha: spec.isDark ? 0.10 : 0.35),
                      p.surface.withValues(alpha: spec.isDark ? 0.94 : 0.96),
                    ),
                    p.surface.withValues(alpha: spec.isDark ? 0.96 : 0.98),
                  ],
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: spec.isDark ? p.specularRim : p.border,
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: spec.isDark
                        ? Colors.black.withValues(alpha: 0.42)
                        : p.primary.withValues(alpha: 0.10),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: List.generate(
                  ResponsiveScaffold._mobileDestinations.length,
                  (idx) {
                    final dest = ResponsiveScaffold._mobileDestinations[idx];
                    final selected = idx == selectedIndex;
                    return Expanded(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => onSelect(idx),
                          borderRadius: BorderRadius.circular(22),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              color: selected
                                  ? p.primaryTint
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  selected ? dest.selectedIcon : dest.icon,
                                  size: 20,
                                  color: selected ? p.primary : p.textMuted,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  dest.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: selected ? p.primary : p.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveFocusMiniBar extends StatelessWidget {
  final String currentLocation;
  final bool isMobile;

  const _LiveFocusMiniBar({
    required this.currentLocation,
    this.isMobile = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: FocusSessionController(),
      builder: (context, _) {
        final ctrl = FocusSessionController();
        final snap = ctrl.snapshot;
        if (!snap.hasActiveSession || currentLocation.startsWith('/focus')) {
          return const SizedBox.shrink();
        }

        final spec = context.orbitoTheme;
        final p = spec.palette;
        final accent = snap.isBreakPhase ? p.secondary : p.primary;
        final mins = (snap.displaySeconds ~/ 60).toString().padLeft(2, '0');
        final secs = (snap.displaySeconds % 60).toString().padLeft(2, '0');
        final phaseLabel = snap.isBreakPhase
            ? 'BREAK'
            : (snap.isRunning ? 'FOCUSING' : 'PAUSED');

        return Material(
          color: p.usesGlass ? p.glassSurface : p.surfaceInset,
          child: SafeArea(
            top: isMobile,
            bottom: false,
            child: InkWell(
              onTap: () => context.go('/focus'),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: accent.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: snap.isRunning ? accent : CalmColors.warning,
                        shape: BoxShape.circle,
                        boxShadow: [
                          if (snap.isRunning)
                            BoxShadow(
                              color: accent.withValues(alpha: 0.6),
                              blurRadius: 6,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$mins:$secs',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        phaseLabel,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        snap.taskTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints(minWidth: 30, minHeight: 30),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        snap.isRunning
                            ? Icons.pause_circle_outline
                            : Icons.play_circle_outline,
                        size: 20,
                        color: accent,
                      ),
                      tooltip: snap.isRunning ? 'Pause Focus' : 'Resume Focus',
                      onPressed: snap.isRunning ? ctrl.pause : ctrl.resume,
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.open_in_new, size: 14, color: accent),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
