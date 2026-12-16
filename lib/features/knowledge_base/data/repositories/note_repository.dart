import '../../../../core/di/service_locator.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../domain/models/folder.dart';
import '../../domain/models/note.dart';

class NoteRepository {
  final LocalStorageService _storage;
  final SupabaseService _supabase;

  NoteRepository({
    required LocalStorageService storage,
    required SupabaseService supabase,
  })  : _storage = storage,
        _supabase = supabase;

  String get _ownerKey => _supabase.currentUser?.id ?? 'guest';

  void _notifyChanged() {
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().notifyDataChanged();
    }
  }

  List<Note> getAllNotes() {
    return _storage.getAllNotes().map((m) => Note.fromMap(m)).toList();
  }

  List<NoteFolder> getAllFolders() {
    final folders = _storage.getAllFolders().map((m) => NoteFolder.fromMap(m)).toList();
    folders.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return folders;
  }

  Future<void> saveFolder(NoteFolder folder) async {
    final map = Map<String, dynamic>.from(folder.toMap());
    await _storage.saveFolder(folder.id, map);

    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
      try {
        map['user_id'] = _supabase.currentUser!.id;
        await _supabase.client!.from('folders').upsert(map);
      } catch (_) {
        await _storage.addToSyncQueue('folder_${folder.id}', {
          'table': 'folders',
          'action': 'upsert',
          'owner_id': _ownerKey,
          'data': folder.toMap(),
        });
      }
    } else {
      await _storage.addToSyncQueue('folder_${folder.id}', {
        'table': 'folders',
        'action': 'upsert',
        'owner_id': _ownerKey,
        'data': folder.toMap(),
      });
    }
    _notifyChanged();
  }

  Future<void> deleteFolder(String folderId) async {
    await _storage.deleteFolder(folderId);
    for (final n in getAllNotes().where((note) => note.folderId == folderId)) {
      await saveNote(n.copyWith(clearFolderId: true, updatedAt: DateTime.now()));
    }

    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client!.from('folders').delete().eq('id', folderId);
      } catch (_) {
        await _storage.addToSyncQueue('folder_del_$folderId', {
          'table': 'folders',
          'action': 'delete',
          'owner_id': _ownerKey,
          'id': folderId,
        });
      }
    } else {
      await _storage.addToSyncQueue('folder_del_$folderId', {
        'table': 'folders',
        'action': 'delete',
        'owner_id': _ownerKey,
        'id': folderId,
      });
    }
    _notifyChanged();
  }

  Note? getNoteById(String id) {
    final all = getAllNotes();
    try {
      return all.firstWhere((n) => n.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveNote(Note note) async {
    final map = Map<String, dynamic>.from(note.toMap());
    await _storage.saveNote(note.id, map);

    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
      try {
        map['user_id'] = _supabase.currentUser!.id;
        await _supabase.client!.from('notes').upsert(map);
      } catch (_) {
        await _storage.addToSyncQueue('note_${note.id}', {
          'table': 'notes',
          'action': 'upsert',
          'owner_id': _ownerKey,
          'data': note.toMap(),
        });
      }
    } else {
      await _storage.addToSyncQueue('note_${note.id}', {
        'table': 'notes',
        'action': 'upsert',
        'owner_id': _ownerKey,
        'data': note.toMap(),
      });
    }
    _notifyChanged();
  }

  Future<void> deleteNote(String noteId) async {
    await _storage.purgeNote(noteId);

    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client!.from('notes').delete().eq('id', noteId);
      } catch (_) {
        await _storage.addToSyncQueue('note_del_$noteId', {
          'table': 'notes',
          'action': 'delete',
          'owner_id': _ownerKey,
          'id': noteId,
        });
      }
    } else {
      await _storage.addToSyncQueue('note_del_$noteId', {
        'table': 'notes',
        'action': 'delete',
        'owner_id': _ownerKey,
        'id': noteId,
      });
    }
    _notifyChanged();
  }

  Future<void> linkNoteToTask(String noteId, String taskId) async {
    final note = getNoteById(noteId);
    if (note == null) return;
    if (!note.connectedTaskIds.contains(taskId)) {
      final updated = note.copyWith(
        connectedTaskIds: [...note.connectedTaskIds, taskId],
        updatedAt: DateTime.now(),
      );
      await saveNote(updated);
    }
  }

  Future<void> linkNoteToGoal(String noteId, String goalId) async {
    final note = getNoteById(noteId);
    if (note == null) return;
    if (!note.connectedGoalIds.contains(goalId)) {
      final updated = note.copyWith(
        connectedGoalIds: [...note.connectedGoalIds, goalId],
        updatedAt: DateTime.now(),
      );
      await saveNote(updated);
    }
  }

  Future<void> linkNoteToHabit(String noteId, String habitId) async {
    final note = getNoteById(noteId);
    if (note == null) return;
    if (!note.connectedHabitIds.contains(habitId)) {
      final updated = note.copyWith(
        connectedHabitIds: [...note.connectedHabitIds, habitId],
        updatedAt: DateTime.now(),
      );
      await saveNote(updated);
    }
  }

  List<Note> searchNotes(String query) {
    final q = query.toLowerCase();
    return getAllNotes().where((n) {
      return n.title.toLowerCase().contains(q) ||
          n.content.toLowerCase().contains(q) ||
          n.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();
  }
}
