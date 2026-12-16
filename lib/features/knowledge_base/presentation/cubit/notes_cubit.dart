import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/services/global_undo_service.dart';
import '../../../../shared/models/common_enums.dart';
import '../../data/repositories/note_repository.dart';
import '../../domain/models/folder.dart';
import '../../domain/models/note.dart';
import 'notes_state.dart';

class NotesCubit extends Cubit<NotesState> {
  final NoteRepository _repository;

  NotesCubit(this._repository) : super(NotesInitial());

  void loadNotes() {
    emit(NotesLoading());
    try {
      final notes = _repository.getAllNotes();
      final folders = _repository.getAllFolders();
      final currentQuery = state is NotesLoaded ? (state as NotesLoaded).searchQuery : '';
      final currentTag = state is NotesLoaded ? (state as NotesLoaded).selectedTag : null;
      final currentFolder = state is NotesLoaded ? (state as NotesLoaded).selectedFolderId : null;
      final currentType = state is NotesLoaded ? (state as NotesLoaded).selectedType : null;

      emit(NotesLoaded(
        notes: notes,
        folders: folders,
        searchQuery: currentQuery,
        selectedTag: currentTag,
        selectedFolderId: currentFolder,
        selectedType: currentType,
      ));
    } catch (e) {
      emit(NotesError(e.toString()));
    }
  }

  void searchNotes(String query) {
    if (state is NotesLoaded) {
      final cur = state as NotesLoaded;
      emit(NotesLoaded(
        notes: cur.notes,
        folders: cur.folders,
        searchQuery: query,
        selectedTag: cur.selectedTag,
        selectedFolderId: cur.selectedFolderId,
        selectedType: cur.selectedType,
      ));
    }
  }

  void filterByTag(String? tag) {
    if (state is NotesLoaded) {
      final cur = state as NotesLoaded;
      emit(NotesLoaded(
        notes: cur.notes,
        folders: cur.folders,
        searchQuery: cur.searchQuery,
        selectedTag: tag == cur.selectedTag ? null : tag,
        selectedFolderId: cur.selectedFolderId,
        selectedType: cur.selectedType,
      ));
    }
  }

  void filterByType(NoteType? type) {
    if (state is NotesLoaded) {
      final cur = state as NotesLoaded;
      emit(NotesLoaded(
        notes: cur.notes,
        folders: cur.folders,
        searchQuery: cur.searchQuery,
        selectedTag: cur.selectedTag,
        selectedFolderId: cur.selectedFolderId,
        selectedType: type == cur.selectedType ? null : type,
      ));
    }
  }

  void filterByFolder(String? folderId) {
    if (state is NotesLoaded) {
      final cur = state as NotesLoaded;
      emit(NotesLoaded(
        notes: cur.notes,
        folders: cur.folders,
        searchQuery: cur.searchQuery,
        selectedTag: cur.selectedTag,
        selectedFolderId: folderId == cur.selectedFolderId ? null : folderId,
        selectedType: cur.selectedType,
      ));
    }
  }

  Future<void> saveFolder(NoteFolder folder) async {
    await _repository.saveFolder(folder);
    loadNotes();
  }

  Future<void> deleteFolder(String folderId) async {
    final existing = _repository.getAllFolders().where((f) => f.id == folderId).firstOrNull;
    await _repository.deleteFolder(folderId);
    if (existing != null) {
      GlobalUndoService().record(
        label: 'Removed folder "${existing.name}"',
        undoAction: () async {
          await _repository.saveFolder(existing);
          if (!isClosed) loadNotes();
        },
      );
    }
    loadNotes();
  }

  Future<void> saveNote(Note note) async {
    await _repository.saveNote(note);
    loadNotes();
  }

  Future<void> deleteNote(String noteId) async {
    final existing = _repository.getAllNotes().where((n) => n.id == noteId).firstOrNull;
    await _repository.deleteNote(noteId);
    if (existing != null) {
      GlobalUndoService().record(
        label: 'Deleted note "${existing.title}"',
        undoAction: () async {
          await _repository.saveNote(existing);
          if (!isClosed) loadNotes();
        },
      );
    }
    loadNotes();
  }

  Future<void> togglePin(Note note) async {
    final updated = note.copyWith(isPinned: !note.isPinned, updatedAt: DateTime.now());
    await _repository.saveNote(updated);
    loadNotes();
  }
}
