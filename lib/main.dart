import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'app.dart';
import 'core/di/service_locator.dart';
import 'core/services/home_widget_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Hive local storage & Supabase
  await initServiceLocator();

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await HomeWidget.registerInteractivityCallback(orbitoHomeWidgetBackgroundCallback);
    } catch (_) {}
  }

  runApp(const OrbitoApp());
}
