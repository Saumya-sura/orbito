import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'core/di/service_locator.dart';
import 'core/router/app_router.dart';
import 'core/services/app_preferences_controller.dart';
import 'core/services/focus_alarm_service.dart';
import 'core/services/focus_session_controller.dart';
import 'core/services/home_widget_service.dart';
import 'core/services/os_reminder_service.dart';
import 'core/storage/local_storage_service.dart';
import 'core/sync/sync_manager.dart';
import 'core/theme/calm_theme.dart';

class OrbitoApp extends StatefulWidget {
  const OrbitoApp({super.key});

  @override
  State<OrbitoApp> createState() => _OrbitoAppState();
}

class _OrbitoAppState extends State<OrbitoApp> with WidgetsBindingObserver {
  static const MethodChannel _widgetLinksChannel = MethodChannel('com.example.orbito/widget_links');
  StreamSubscription<Uri?>? _widgetClickSub;
  String? _lastHandledUri;
  DateTime? _lastHandledAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      _widgetLinksChannel.setMethodCallHandler((call) async {
        if (call.method == 'onWidgetUri' && call.arguments is String) {
          final parsed = Uri.tryParse(call.arguments as String);
          _handleWidgetUri(parsed);
        }
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _initWidgetDeepLinks();
        OsReminderService.scheduleMidnightWidgetReset();
        FocusAlarmService().ensureChannelListener();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncAfterBackgroundWidgetResume();
    }
  }

  Future<void> _syncAfterBackgroundWidgetResume() async {
    if (!kIsWeb && sl.isRegistered<LocalStorageService>()) {
      try {
        final dirty =
            await HomeWidget.getWidgetData<bool>('bg_sync_dirty', defaultValue: false) ?? false;
        if (dirty) {
          await HomeWidget.saveWidgetData<bool>('bg_sync_dirty', false);
          await sl<LocalStorageService>().reloadFromDisk();
          await FocusSessionController().restoreFromStorage();
          if (sl.isRegistered<SyncManager>()) {
            sl<SyncManager>().dataRevision.value++;
          }
        }
      } catch (_) {}
    }
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().synchronize();
    }
    if (!kIsWeb) {
      HomeWidgetService.syncAllWidgets();
    }
  }

  Future<void> _initWidgetDeepLinks() async {
    try {
      final rawInitial = await _widgetLinksChannel.invokeMethod<String>('consumeInitialWidgetUri');
      if (rawInitial != null && rawInitial.isNotEmpty && mounted) {
        _handleWidgetUri(Uri.tryParse(rawInitial));
      }
    } catch (_) {}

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
    final raw = uri.toString();
    final now = DateTime.now();
    // Deduplicate dual-channel (MethodChannel + HomeWidget) delivery for the same click
    if (_lastHandledUri == raw &&
        _lastHandledAt != null &&
        now.difference(_lastHandledAt!).inMilliseconds < 500) {
      return;
    }
    _lastHandledUri = raw;
    _lastHandledAt = now;

    final route = HomeWidgetService.resolveWidgetRoute(uri);
    final resolved = Uri.tryParse(route);
    final action = resolved?.queryParameters['action'];
    if (resolved?.path == '/notes' &&
        resolved?.queryParameters['tab'] == 'vault' &&
        ((resolved?.queryParameters['sharedPath']?.isNotEmpty ?? false) ||
            resolved?.queryParameters['tooLarge'] == 'true')) {
      HomeWidgetService.triggerSharedVaultFile(
        path: resolved!.queryParameters['sharedPath'] ?? '',
        fileName: resolved.queryParameters['sharedName'] ?? 'shared_document',
        mimeType:
            resolved.queryParameters['sharedMime'] ?? 'application/octet-stream',
        title: resolved.queryParameters['title'],
        tooLarge: resolved.queryParameters['tooLarge'] == 'true',
      );
    }
    appRouter.go(route);
    if (action != null && action.isNotEmpty) {
      HomeWidgetService.triggerLaunchAction(action);
    }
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
          theme: CalmTheme.lightThemeFor(prefs.visualTheme),
          darkTheme: CalmTheme.darkThemeFor(prefs.visualTheme),
          themeMode: prefs.themeMode,
          routerConfig: appRouter,
        );
      },
    );
  }
}
