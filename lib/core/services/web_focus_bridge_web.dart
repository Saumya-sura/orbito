import 'dart:js_interop';
import 'dart:js_interop_unsafe';

class WebFocusBridge {
  static void setTabTitle(String title) {
    try {
      final doc = globalContext.getProperty<JSObject?>('document'.toJS);
      doc?.setProperty('title'.toJS, title.toJS);
    } catch (_) {}
  }

  static Future<void> requestNotificationPermission() async {
    try {
      final notifCtor = globalContext.getProperty<JSFunction?>('Notification'.toJS);
      if (notifCtor == null) return;
      final perm = notifCtor.getProperty<JSString?>('permission'.toJS)?.toDart;
      if (perm == 'default') {
        await notifCtor.callMethod<JSPromise<JSString>>('requestPermission'.toJS).toDart;
      }
    } catch (_) {}
  }

  static void showNotification({required String title, required String body}) {
    try {
      final notifCtor = globalContext.getProperty<JSFunction?>('Notification'.toJS);
      if (notifCtor == null) return;
      final perm = notifCtor.getProperty<JSString?>('permission'.toJS)?.toDart;
      if (perm == 'granted') {
        notifCtor.callAsConstructor<JSObject>(
          title.toJS,
          {'body': body}.jsify(),
        );
      }
    } catch (_) {}
  }
}
