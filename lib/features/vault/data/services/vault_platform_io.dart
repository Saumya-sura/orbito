import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'vault_platform_stub.dart' show PickedVaultFile;

export 'vault_platform_stub.dart' show PickedVaultFile;

const MethodChannel _vaultChannel = MethodChannel('com.example.orbito/file_vault');

Future<PickedVaultFile?> pickPlatformDocument() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final res = await _vaultChannel.invokeMapMethod<String, dynamic>('pickDocument');
    if (res == null) return null;
    final rawBytes = res['bytes'];
    if (rawBytes is! Uint8List) return null;
    return PickedVaultFile(
      fileName: res['fileName']?.toString() ?? 'document',
      mimeType: res['mimeType']?.toString() ?? 'application/octet-stream',
      bytes: rawBytes,
    );
  } catch (_) {
    return null;
  }
}

Future<bool> openOrDownloadPlatformDocument({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
  bool forceDownload = false,
}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    final ok = await _vaultChannel.invokeMethod<bool>('openOrSaveDocument', {
      'fileName': fileName,
      'mimeType': mimeType,
      'bytes': bytes,
      'forceDownload': forceDownload,
    });
    return ok == true;
  } catch (_) {
    return false;
  }
}

Future<PickedVaultFile?> consumeSharedPlatformFile({
  required String path,
  required String fileName,
  required String mimeType,
}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || path.isEmpty) {
    return null;
  }
  try {
    final raw = await _vaultChannel.invokeMethod<dynamic>('consumeSharedCacheFile', {
      'path': path,
    });
    if (raw is! Uint8List || raw.isEmpty) return null;
    return PickedVaultFile(
      fileName: fileName.isNotEmpty ? fileName : 'shared_document',
      mimeType: mimeType.isNotEmpty ? mimeType : 'application/octet-stream',
      bytes: raw,
    );
  } catch (_) {
    return null;
  }
}
