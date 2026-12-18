import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'vault_platform_stub.dart' show PickedVaultFile;

export 'vault_platform_stub.dart' show PickedVaultFile;

/// Web file picker using `dart:js_interop` `<input type="file">`.
Future<PickedVaultFile?> pickPlatformDocument() async {
  final doc = globalContext.getProperty<JSObject?>('document'.toJS);
  if (doc == null) return null;

  final completer = Completer<PickedVaultFile?>();
  final input = doc.callMethod<JSObject>('createElement'.toJS, 'input'.toJS);
  input.setProperty('type'.toJS, 'file'.toJS);
  input.setProperty(
    'accept'.toJS,
    '.pdf,.doc,.docx,.txt,.md,.csv,.json,.png,.jpg,.jpeg,.webp,*/*'.toJS,
  );
  input.setProperty('style'.toJS, 'display:none'.toJS);

  final body = doc.getProperty<JSObject?>('body'.toJS);
  body?.callMethod<JSAny?>('appendChild'.toJS, input);

  void cleanup() {
    try {
      input.callMethod<JSAny?>('remove'.toJS);
    } catch (_) {}
  }

  Future<void> handlePickedFiles() async {
    try {
      final files = input.getProperty<JSObject?>('files'.toJS);
      final len = files?.getProperty<JSNumber?>('length'.toJS)?.toDartInt ?? 0;
      if (len == 0) {
        cleanup();
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files!.callMethod<JSObject>('item'.toJS, 0.toJS);
      final name = file.getProperty<JSString?>('name'.toJS)?.toDart ?? 'document';
      final rawMime = file.getProperty<JSString?>('type'.toJS)?.toDart ?? '';
      final mime = rawMime.isNotEmpty ? rawMime : _guessMimeType(name);
      final arrayBuf =
          await file.callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS).toDart;
      final bytes = arrayBuf.toDart.asUint8List();
      cleanup();
      if (!completer.isCompleted) {
        completer.complete(PickedVaultFile(fileName: name, mimeType: mime, bytes: bytes));
      }
    } catch (_) {
      cleanup();
      if (!completer.isCompleted) completer.complete(null);
    }
  }

  final onChange = ((JSObject _) {
    unawaited(handlePickedFiles());
  }).toJS;

  final onCancel = ((JSObject _) {
    cleanup();
    if (!completer.isCompleted) completer.complete(null);
  }).toJS;

  input.callMethod<JSAny?>('addEventListener'.toJS, 'change'.toJS, onChange);
  input.callMethod<JSAny?>('addEventListener'.toJS, 'cancel'.toJS, onCancel);

  // Fallback cancel check on window focus for older browsers without `cancel` event.
  late final JSFunction onWindowFocus;
  onWindowFocus = ((JSObject _) {
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (!completer.isCompleted) {
        final files = input.getProperty<JSObject?>('files'.toJS);
        final len = files?.getProperty<JSNumber?>('length'.toJS)?.toDartInt ?? 0;
        if (len == 0) {
          cleanup();
          completer.complete(null);
        }
      }
      try {
        globalContext.callMethod<JSAny?>(
          'removeEventListener'.toJS,
          'focus'.toJS,
          onWindowFocus,
        );
      } catch (_) {}
    });
  }).toJS;

  globalContext.callMethod<JSAny?>('addEventListener'.toJS, 'focus'.toJS, onWindowFocus);
  input.callMethod<JSAny?>('click'.toJS);
  return completer.future;
}

Future<bool> openOrDownloadPlatformDocument({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
  bool forceDownload = false,
}) async {
  try {
    final doc = globalContext.getProperty<JSObject?>('document'.toJS);
    final blobCtor = globalContext.getProperty<JSFunction?>('Blob'.toJS);
    final urlObj = globalContext.getProperty<JSObject?>('URL'.toJS);
    if (doc == null || blobCtor == null || urlObj == null) return false;

    final effectiveMime =
        mimeType.isNotEmpty ? mimeType : _guessMimeType(fileName);
    final jsArr = <JSAny>[bytes.toJS].toJS;
    final blob = blobCtor.callAsConstructor<JSObject>(
      jsArr,
      {'type': effectiveMime}.jsify(),
    );
    final blobUrl = urlObj
        .callMethod<JSString>('createObjectURL'.toJS, blob)
        .toDart;

    final canInlineView = !forceDownload &&
        (effectiveMime.contains('pdf') ||
            effectiveMime.startsWith('image/') ||
            effectiveMime.startsWith('text/'));

    if (canInlineView) {
      globalContext.callMethod<JSAny?>('open'.toJS, blobUrl.toJS, '_blank'.toJS);
    } else {
      final a = doc.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
      a.setProperty('href'.toJS, blobUrl.toJS);
      a.setProperty('download'.toJS, fileName.toJS);
      a.setProperty('style'.toJS, 'display:none'.toJS);
      final body = doc.getProperty<JSObject?>('body'.toJS);
      body?.callMethod<JSAny?>('appendChild'.toJS, a);
      a.callMethod<JSAny?>('click'.toJS);
      a.callMethod<JSAny?>('remove'.toJS);
    }

    Future<void>.delayed(const Duration(seconds: 60), () {
      try {
        urlObj.callMethod<JSAny?>('revokeObjectURL'.toJS, blobUrl.toJS);
      } catch (_) {}
    });
    return true;
  } catch (_) {
    return false;
  }
}

String _guessMimeType(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.docx')) {
    return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }
  if (lower.endsWith('.doc')) return 'application/msword';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.txt') || lower.endsWith('.md')) return 'text/plain';
  if (lower.endsWith('.csv')) return 'text/csv';
  if (lower.endsWith('.json')) return 'application/json';
  return 'application/octet-stream';
}

Future<PickedVaultFile?> consumeSharedPlatformFile({
  required String path,
  required String fileName,
  required String mimeType,
}) async =>
    null;
