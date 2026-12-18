import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/home_widget_service.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/planner/presentation/screens/planner_screen.dart';
import '../../features/habits/presentation/screens/habits_screen.dart';
import '../../features/focus/presentation/screens/focus_centre_screen.dart';
import '../../features/knowledge_base/presentation/screens/knowledge_base_screen.dart';
import '../../features/insights/presentation/screens/insights_screen.dart';
import '../../features/settings/presentation/screens/keyboard_shortcuts_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../shared/widgets/responsive_scaffold.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/',
  routes: [
    ShellRoute(
      navigatorKey: _shellNavigatorKey,
      builder: (context, state, child) {
        int index = 0;
        final loc = state.matchedLocation;
        if (loc == '/') {
          index = 0;
        } else if (loc.startsWith('/planner')) {
          index = 1;
        } else if (loc.startsWith('/focus')) {
          index = 2;
        } else if (loc.startsWith('/habits')) {
          index = 3;
        } else if (loc.startsWith('/notes')) {
          index = 4;
        } else if (loc.startsWith('/insights')) {
          index = 5;
        } else if (loc.startsWith('/settings')) {
          index = 6;
        }

        return ResponsiveScaffold(
          currentIndex: index,
          currentLocation: loc,
          child: child,
        );
      },
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) {
            final action = state.uri.queryParameters['action'];
            final clipUrl = state.uri.queryParameters['url'];
            final clipTitle = state.uri.queryParameters['title'];
            return DashboardScreen(
              initialAction: action,
              initialUrl: clipUrl,
              initialTitle: clipTitle,
            );
          },
        ),
        GoRoute(
          path: '/share',
          builder: (context, state) {
            final normalized = HomeWidgetService.normalizeSharedCaptureParams(
              url: state.uri.queryParameters['url'],
              text: state.uri.queryParameters['text'],
              title: state.uri.queryParameters['title'],
            );
            return DashboardScreen(
              initialAction: 'capture',
              initialUrl: normalized.url,
              initialTitle: normalized.title,
            );
          },
        ),
        GoRoute(
          path: '/planner',
          builder: (context, state) {
            final routine = state.uri.queryParameters['routine'];
            final tab = state.uri.queryParameters['tab'];
            return PlannerScreen(routine: routine, initialTab: tab);
          },
        ),
        GoRoute(
          path: '/focus',
          builder: (context, state) {
            final mode = state.uri.queryParameters['mode'];
            final taskId = state.uri.queryParameters['taskId'];
            final title = state.uri.queryParameters['title'];
            final minsRaw = state.uri.queryParameters['minutes'];
            return FocusCentreScreen(
              initialMode: mode,
              initialTaskId: taskId,
              initialTitle: title,
              initialMinutes: int.tryParse(minsRaw ?? ''),
            );
          },
        ),
        GoRoute(
          path: '/habits',
          builder: (context, state) => const HabitsScreen(),
        ),
        GoRoute(
          path: '/notes',
          builder: (context, state) {
            final tab = state.uri.queryParameters['tab'];
            return KnowledgeBaseScreen(initialTab: tab);
          },
        ),
        GoRoute(
          path: '/insights',
          builder: (context, state) {
            final action = state.uri.queryParameters['action'];
            final tab = state.uri.queryParameters['tab'];
            return InsightsScreen(initialAction: action, initialTab: tab);
          },
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
        GoRoute(
          path: '/shortcuts',
          builder: (context, state) => const KeyboardShortcutsScreen(),
        ),
      ],
    ),
  ],
);
