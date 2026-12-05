import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/repositories/note_repository.dart';
import '../../domain/models/note.dart';
import 'notes_state.dart';

class NotesCubit extends Cubit<NotesState> {
  final NoteRepository _repository;

  NotesCubit(this._repository) : super(NotesInitial());

  void loadNotes() {
    emit(NotesLoading());
    try {
      final notes = _repository.getAllNotes();
      final currentQuery = state is NotesLoaded ? (state as NotesLoaded).searchQuery : '';
      final currentTag = state is NotesLoaded ? (state as NotesLoaded).selectedTag : null;
      final currentFolder = state is NotesLoaded ? (state as NotesLoaded).selectedFolderId : null;

      emit(NotesLoaded(
        notes: notes,
        searchQuery: currentQuery,
        selectedTag: currentTag,
        selectedFolderId: currentFolder,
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
        searchQuery: query,
        selectedTag: cur.selectedTag,
        selectedFolderId: cur.selectedFolderId,
      ));
    }
  }

  void filterByTag(String? tag) {
    if (state is NotesLoaded) {
      final cur = state as NotesLoaded;
      emit(NotesLoaded(
        notes: cur.notes,
        searchQuery: cur.searchQuery,
        selectedTag: tag == cur.selectedTag ? null : tag,
        selectedFolderId: cur.selectedFolderId,
      ));
    }
  }

  Future<void> saveNote(Note note) async {
    await _repository.saveNote(note);
    loadNotes();
  }

  Future<void> deleteNote(String noteId) async {
    await _repository.deleteNote(noteId);
    loadNotes();
  }

  Future<void> togglePin(Note note) async {
    final updated = note.copyWith(isPinned: !note.isPinned, updatedAt: DateTime.now());
    await _repository.saveNote(updated);
    loadNotes();
  }
}
