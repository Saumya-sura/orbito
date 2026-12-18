class WebFocusBridge {
  static void setTabTitle(String title) {}

  static Future<String> requestNotificationPermission() async => 'unsupported';

  static String getNotificationPermissionState() => 'unsupported';

  static void showNotification({
    required String title,
    required String body,
    String? tag,
  }) {}

  static void updateFaviconOrbit({
    required double progress,
    bool isFocusing = false,
    bool isPaused = false,
  }) {}

  static void triggerPrint() {}

  static Map<String, String> readCurrentSearchParams() => const {};

  static void clearCurrentSearchParams() {}
}
