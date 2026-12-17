import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../domain/models/vault_document.dart';

/// Offline-first, cross-device repository for Docs, PDFs, Resumes & Attachments.
/// Binaries sync cleanly via private per-user Supabase Storage bucket (`orbito-vault`),
/// with automatic inline fallback for small docs (`<= 750 KB`) if storage policies lag.
class VaultRepository {
  static const String bucketName = 'orbito-vault';
  static const int _inlineFallbackMaxBytes = 750 * 1024;

  final LocalStorageService _storage;
  final SupabaseService _supabase;

  VaultRepository(this._storage, this._supabase);

  List<VaultDocument> getDocuments() {
    final docs = _storage
        .getAllVaultFiles()
        .map((m) => VaultDocument.fromMap(m))
        .where((d) => d.id.isNotEmpty)
        .toList();
    docs.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return docs;
  }

  Future<({VaultDocument doc, String? cloudStatusNote})> saveNewDocument({
    required String title,
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
    String category = 'Resume / CV',
    bool isPinned = false,
    String? notes,
  }) async {
    final now = DateTime.now();
    final id = const Uuid().v4();
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final userId = _supabase.currentUser?.id;
    final ownerKey = (userId == null || userId.isEmpty) ? 'guest' : userId;
    final storagePath = '${userId ?? 'local'}/$id/$safeName';

    await _storage.saveVaultBlobBase64(id, base64Encode(bytes));

    String? inlineB64;
    String? cloudStatusNote;
    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.client != null) {
      try {
        await _supabase.client!.storage.from(bucketName).uploadBinary(
              storagePath,
              bytes,
              fileOptions: FileOptions(
                contentType: mimeType,
                upsert: true,
              ),
            );
        cloudStatusNote = 'Uploaded securely to your private Orbito Cloud Vault.';
      } catch (e) {
        if (bytes.length <= _inlineFallbackMaxBytes) {
          inlineB64 = base64Encode(bytes);
          cloudStatusNote =
              'Saved via synced fallback payload (run Supabase vault migration for multi-MB Storage).';
        } else {
          cloudStatusNote =
              'Saved locally on this device. Cloud bucket upload needs Supabase vault SQL migration ($e).';
        }
      }
    } else {
      cloudStatusNote = 'Saved locally. Sign in to sync across Laptop & Phone.';
    }

    final doc = VaultDocument(
      id: id,
      title: title.trim().isNotEmpty ? title.trim() : fileName,
      fileName: fileName,
      mimeType: mimeType,
      sizeBytes: bytes.length,
      category: category,
      storagePath: storagePath,
      inlineB64: inlineB64,
      isPinned: isPinned,
      notes: notes?.trim().isNotEmpty == true ? notes!.trim() : null,
      createdAt: now,
      updatedAt: now,
    );

    final map = doc.toMap();
    await _storage.saveVaultFile(doc.id, map);
    await _storage.addToSyncQueue('vault_${doc.id}', {
      'table': 'vault_files',
      'action': 'upsert',
      'owner_id': ownerKey,
      'data': map,
    });

    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().notifyDataChanged();
      sl<SyncManager>().synchronize();
    }

    return (doc: doc, cloudStatusNote: cloudStatusNote);
  }

  /// Fetches raw binary bytes — instant from local Hive cache, or seamlessly
  /// pulled from private Supabase Storage when accessed on a second device.
  Future<Uint8List?> fetchDocumentBytes(VaultDocument doc) async {
    final localB64 = _storage.getVaultBlobBase64(doc.id);
    if (localB64 != null && localB64.isNotEmpty) {
      try {
        return base64Decode(localB64);
      } catch (_) {}
    }

    if (_supabase.isInitialized &&
        _supabase.isAuthenticated &&
        _supabase.client != null &&
        doc.storagePath.isNotEmpty) {
      try {
        final downloaded =
            await _supabase.client!.storage.from(bucketName).download(doc.storagePath);
        if (downloaded.isNotEmpty) {
          await _storage.saveVaultBlobBase64(doc.id, base64Encode(downloaded));
          return downloaded;
        }
      } catch (e) {
        debugPrint('VaultRepository storage download notice: $e');
      }
    }

    if (doc.inlineB64 != null && doc.inlineB64!.isNotEmpty) {
      try {
        final decoded = base64Decode(doc.inlineB64!);
        await _storage.saveVaultBlobBase64(doc.id, doc.inlineB64!);
        return decoded;
      } catch (_) {}
    }
    return null;
  }

  Future<void> updateDocument(VaultDocument doc) async {
    final updated = doc.copyWith(updatedAt: DateTime.now());
    final map = updated.toMap();
    final userId = _supabase.currentUser?.id;
    final ownerKey = (userId == null || userId.isEmpty) ? 'guest' : userId;

    await _storage.saveVaultFile(updated.id, map);
    await _storage.addToSyncQueue('vault_${updated.id}', {
      'table': 'vault_files',
      'action': 'upsert',
      'owner_id': ownerKey,
      'data': map,
    });

    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().notifyDataChanged();
      sl<SyncManager>().synchronize();
    }
  }

  Future<void> deleteDocument(VaultDocument doc) async {
    final userId = _supabase.currentUser?.id;
    final ownerKey = (userId == null || userId.isEmpty) ? 'guest' : userId;

    if (_supabase.isInitialized &&
        _supabase.isAuthenticated &&
        _supabase.client != null &&
        doc.storagePath.isNotEmpty) {
      try {
        await _supabase.client!.storage.from(bucketName).remove([doc.storagePath]);
      } catch (_) {}
    }

    await _storage.deleteVaultFile(doc.id);
    await _storage.addToSyncQueue('del_vault_${doc.id}', {
      'table': 'vault_files',
      'action': 'delete',
      'owner_id': ownerKey,
      'id': doc.id,
    });

    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().notifyDataChanged();
      sl<SyncManager>().synchronize();
    }
  }
}
