import 'dart:typed_data';

class PickedVaultFile {
  final String fileName;
  final String mimeType;
  final Uint8List bytes;

  const PickedVaultFile({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
  });
}

Future<PickedVaultFile?> pickPlatformDocument() async => null;

Future<bool> openOrDownloadPlatformDocument({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
  bool forceDownload = false,
}) async =>
    false;

Future<PickedVaultFile?> consumeSharedPlatformFile({
  required String path,
  required String fileName,
  required String mimeType,
}) async =>
    null;
