import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/di/service_locator.dart';
import '../../core/services/focus_session_controller.dart';
import '../../core/sync/sync_manager.dart';
import '../../core/theme/color_palette.dart';
import '../../features/assistant/presentation/widgets/jarvis_console_dialog.dart';
import '../../features/focus/presentation/widgets/focus_completion_alarm_dialog.dart';
import 'quick_capture_dialog.dart';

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

  void _openJarvisConsole(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => JarvisConsoleDialog(
        onStateModified: () {
          if (sl.isRegistered<SyncManager>()) {
            sl<SyncManager>().notifyDataChanged(refreshWidgets: true);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 800;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    final Widget scaffoldContent;
    if (isDesktop) {
      // Desktop / Tablet layout with side Navigation Rail
      scaffoldContent = Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: currentIndex,
              onDestinationSelected: (idx) => _onNavigationItemTapped(context, idx),
              labelType: NavigationRailLabelType.all,
              backgroundColor: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isDark ? CalmColors.darkPrimaryTint : CalmColors.lightPrimaryTint,
                        shape: BoxShape.circle,
                        border: Border.all(color: primaryColor.withOpacity(0.3)),
                      ),
                      child: Icon(Icons.circle_outlined, color: primaryColor, size: 22),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'ORBITO',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    IconButton.filled(
                      onPressed: () => _openQuickCapture(context),
                      style: IconButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                      ),
                      icon: const Icon(Icons.add, size: 20),
                      tooltip: 'Quick Capture (+)',
                    ),
                  ],
                ),
              ),
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: Text('Home'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.calendar_today_outlined),
                  selectedIcon: Icon(Icons.calendar_today),
                  label: Text('Planner'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.center_focus_strong_outlined),
                  selectedIcon: Icon(Icons.center_focus_strong),
                  label: Text('Focus'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.spa_outlined),
                  selectedIcon: Icon(Icons.spa),
                  label: Text('Habits'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.auto_stories_outlined),
                  selectedIcon: Icon(Icons.auto_stories),
                  label: Text('Notes'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.auto_awesome_outlined),
                  selectedIcon: Icon(Icons.auto_awesome),
                  label: Text('Insights'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: Text('Settings'),
                ),
              ],
            ),
            const VerticalDivider(width: 1, thickness: 1),
            Expanded(
              child: FocusAlarmHostOverlay(
                currentLocation: currentLocation,
                child: Column(
                  children: [
                    _LiveFocusMiniBar(currentLocation: currentLocation),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1200),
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
      );
    } else {
      // Mobile layout with Bottom Navigation Bar
      // Avoid double/overlapping FABs on screens with their own FAB or dense controls.
      final showMobileQuickFab =
          currentLocation == '/' || currentLocation.startsWith('/habits');

      scaffoldContent = Scaffold(
      body: FocusAlarmHostOverlay(
        currentLocation: currentLocation,
        child: Column(
          children: [
            _LiveFocusMiniBar(currentLocation: currentLocation, isMobile: true),
            Expanded(child: child),
          ],
        ),
      ),
      floatingActionButton: showMobileQuickFab
          ? FloatingActionButton(
              onPressed: () => _openQuickCapture(context),
              backgroundColor: primaryColor,
              foregroundColor: isDark ? Colors.black : Colors.white,
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _mobileSelectedIndex(currentIndex),
        onDestinationSelected: (idx) => _onMobileNavigationItemTapped(context, idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'Planner',
          ),
          NavigationDestination(
            icon: Icon(Icons.spa_outlined),
            selectedIcon: Icon(Icons.spa),
            label: 'Habits',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_stories_outlined),
            selectedIcon: Icon(Icons.auto_stories),
            label: 'Notes',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Insights',
          ),
        ],
      ),
    );
    }

    // Power-user Web & Desktop keyboard shortcuts (Ctrl/Cmd+K for J.A.R.V.I.S., Alt+1..6 for views)
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            _openJarvisConsole(context),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            _openJarvisConsole(context),
        const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () => context.go('/'),
        const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () => context.go('/planner'),
        const SingleActivator(LogicalKeyboardKey.digit3, alt: true): () => context.go('/focus'),
        const SingleActivator(LogicalKeyboardKey.digit4, alt: true): () => context.go('/habits'),
        const SingleActivator(LogicalKeyboardKey.digit5, alt: true): () => context.go('/notes'),
        const SingleActivator(LogicalKeyboardKey.digit6, alt: true): () => context.go('/insights'),
      },
      child: scaffoldContent,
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

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final accent = snap.isBreakPhase
            ? const Color(0xFF7CA5B8)
            : (isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary);
        final mins = (snap.displaySeconds ~/ 60).toString().padLeft(2, '0');
        final secs = (snap.displaySeconds % 60).toString().padLeft(2, '0');
        final phaseLabel = snap.isBreakPhase
            ? 'BREAK'
            : (snap.isRunning ? 'FOCUSING' : 'PAUSED');

        return Material(
          color: isDark ? const Color(0xFF151B18) : const Color(0xFFEEF3EE),
          child: SafeArea(
            top: isMobile,
            bottom: false,
            child: InkWell(
              onTap: () => context.go('/focus'),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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
                        color: snap.isRunning ? accent : Colors.amber,
                        shape: BoxShape.circle,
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
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        snap.isRunning ? Icons.pause_circle_outline : Icons.play_circle_outline,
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
