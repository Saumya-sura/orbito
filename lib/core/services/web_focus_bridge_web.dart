import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

class WebFocusBridge {
  static void setTabTitle(String title) {
    try {
      final doc = globalContext.getProperty<JSObject?>('document'.toJS);
      doc?.setProperty('title'.toJS, title.toJS);
    } catch (_) {}
  }

  static String getNotificationPermissionState() {
    try {
      final notifCtor = globalContext.getProperty<JSFunction?>('Notification'.toJS);
      if (notifCtor == null) return 'unsupported';
      return notifCtor.getProperty<JSString?>('permission'.toJS)?.toDart ?? 'default';
    } catch (_) {
      return 'unsupported';
    }
  }

  static Future<String> requestNotificationPermission() async {
    try {
      final notifCtor = globalContext.getProperty<JSFunction?>('Notification'.toJS);
      if (notifCtor == null) return 'unsupported';
      final perm = notifCtor.getProperty<JSString?>('permission'.toJS)?.toDart ?? 'default';
      if (perm == 'default') {
        final next = await notifCtor
            .callMethod<JSPromise<JSString>>('requestPermission'.toJS)
            .toDart;
        return next.toDart;
      }
      return perm;
    } catch (_) {
      return 'unsupported';
    }
  }

  static void showNotification({
    required String title,
    required String body,
    String? tag,
  }) {
    try {
      final notifCtor = globalContext.getProperty<JSFunction?>('Notification'.toJS);
      if (notifCtor == null) return;
      final perm = notifCtor.getProperty<JSString?>('permission'.toJS)?.toDart;
      if (perm == 'granted') {
        final opts = <String, dynamic>{
          'body': body,
          if (tag != null && tag.isNotEmpty) 'tag': tag,
        };
        notifCtor.callAsConstructor<JSObject>(
          title.toJS,
          opts.jsify(),
        );
      }
    } catch (_) {}
  }

  /// #34 Dynamic Browser Tab Favicon Orbit Ring driven cleanly by an inline SVG ring.
  static void updateFaviconOrbit({
    required double progress,
    bool isFocusing = false,
    bool isPaused = false,
  }) {
    try {
      final doc = globalContext.getProperty<JSObject?>('document'.toJS);
      if (doc == null) return;
      final head = doc.getProperty<JSObject?>('head'.toJS);
      if (head == null) return;

      final p = progress.clamp(0.0, 1.0);
      final strokeColor = isPaused
          ? '#FBBF24'
          : (p >= 0.99
              ? '#34D399'
              : (isFocusing ? '#38BDF8' : '#818CF8'));
      const r = 11.5;
      final circ = 2 * 3.14159265 * r;
      final dashOffset = circ * (1.0 - (p <= 0 ? 0.04 : p));

      final svg =
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">'
          '<rect width="32" height="32" rx="9" fill="#0A0E17"/>'
          '<circle cx="16" cy="16" r="11.5" fill="none" stroke="#1E293B" stroke-width="3.6"/>'
          '<circle cx="16" cy="16" r="11.5" fill="none" stroke="$strokeColor" stroke-width="3.6" '
          'stroke-linecap="round" stroke-dasharray="${circ.toStringAsFixed(2)}" '
          'stroke-dashoffset="${dashOffset.toStringAsFixed(2)}" '
          'transform="rotate(-90 16 16)"/>'
          '${isFocusing ? '<circle cx="16" cy="16" r="4.2" fill="$strokeColor"/>' : ''}'
          '</svg>';

      final dataUri = 'data:image/svg+xml;base64,${base64Encode(utf8.encode(svg))}';

      JSObject? link = doc.callMethod<JSObject?>(
        'getElementById'.toJS,
        'orbito-dynamic-favicon'.toJS,
      );
      if (link == null) {
        link = doc.callMethod<JSObject>('createElement'.toJS, 'link'.toJS);
        link.setProperty('id'.toJS, 'orbito-dynamic-favicon'.toJS);
        link.setProperty('rel'.toJS, 'icon'.toJS);
        link.setProperty('type'.toJS, 'image/svg+xml'.toJS);
        head.callMethod<JSAny?>('appendChild'.toJS, link);
      }
      link.setProperty('href'.toJS, dataUri.toJS);
    } catch (_) {}
  }

  /// #C Print-Clean Daily Agenda trigger on Web browsers.
  static void triggerPrint() {
    try {
      globalContext.callMethod<JSAny?>('print'.toJS);
    } catch (_) {}
  }

  /// #A Reads top-level window.location.search params if opened outside hash route.
  static Map<String, String> readCurrentSearchParams() {
    try {
      final loc = globalContext.getProperty<JSObject?>('location'.toJS);
      final search = loc?.getProperty<JSString?>('search'.toJS)?.toDart ?? '';
      if (search.isEmpty || search == '?') return const {};
      return Uri.splitQueryString(search.startsWith('?') ? search.substring(1) : search);
    } catch (_) {
      return const {};
    }
  }

  /// Strips consumed share-target query params so page refreshes don't re-open dialogs.
  static void clearCurrentSearchParams() {
    try {
      final history = globalContext.getProperty<JSObject?>('history'.toJS);
      final loc = globalContext.getProperty<JSObject?>('location'.toJS);
      if (history == null || loc == null) return;
      final pathname = loc.getProperty<JSString?>('pathname'.toJS)?.toDart ?? '/';
      final hash = loc.getProperty<JSString?>('hash'.toJS)?.toDart ?? '';
      history.callMethod<JSAny?>(
        'replaceState'.toJS,
        null,
        ''.toJS,
        '$pathname$hash'.toJS,
      );
    } catch (_) {}
  }
}
