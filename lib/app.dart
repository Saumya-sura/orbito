import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'core/di/service_locator.dart';
import 'core/router/app_router.dart';
import 'core/services/app_preferences_controller.dart';
import 'core/services/home_widget_service.dart';
import 'core/sync/sync_manager.dart';
import 'core/theme/calm_theme.dart';

class OrbitoApp extends StatefulWidget {
  const OrbitoApp({super.key});

  @override
  State<OrbitoApp> createState() => _OrbitoAppState();
}

class _OrbitoAppState extends State<OrbitoApp> with WidgetsBindingObserver {
  StreamSubscription<Uri?>? _widgetClickSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _initWidgetDeepLinks());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (sl.isRegistered<SyncManager>()) {
        sl<SyncManager>().synchronize();
      }
      if (!kIsWeb) {
        HomeWidgetService.syncAllWidgets();
      }
    }
  }

  Future<void> _initWidgetDeepLinks() async {
    try {
      final initialUri = await HomeWidget.initiallyLaunchedFromHomeWidget();
      if (initialUri != null && mounted) {
        _handleWidgetUri(initialUri);
      }
    } catch (_) {}

    try {
      _widgetClickSub = HomeWidget.widgetClicked.listen(
        _handleWidgetUri,
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _handleWidgetUri(Uri? uri) {
    if (uri == null || !mounted) return;
    final route = HomeWidgetService.resolveWidgetRoute(uri);
    appRouter.go(route);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _widgetClickSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = AppPreferencesController();
    return AnimatedBuilder(
      animation: prefs,
      builder: (context, _) {
        return MaterialApp.router(
          title: 'Orbito',
          debugShowCheckedModeBanner: false,
          theme: CalmTheme.lightTheme,
          darkTheme: CalmTheme.darkTheme,
          themeMode: prefs.themeMode,
          routerConfig: appRouter,
        );
      },
    );
  }
}
