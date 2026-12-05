import 'package:equatable/equatable.dart';
import '../../domain/models/note.dart';

abstract class NotesState extends Equatable {
  const NotesState();

  @override
  List<Object?> get props => [];
}

class NotesInitial extends NotesState {}

class NotesLoading extends NotesState {}

class NotesLoaded extends NotesState {
  final List<Note> notes;
  final String searchQuery;
  final String? selectedTag;
  final String? selectedFolderId;

  const NotesLoaded({
    required this.notes,
    this.searchQuery = '',
    this.selectedTag,
    this.selectedFolderId,
  });

  List<Note> get pinnedNotes => notes.where((n) => n.isPinned).toList();

  List<Note> get filteredNotes {
    var list = notes;
    if (searchQuery.isNotEmpty) {
      final q = searchQuery.toLowerCase();
      list = list.where((n) => n.title.toLowerCase().contains(q) || n.content.toLowerCase().contains(q)).toList();
    }
    if (selectedTag != null && selectedTag!.isNotEmpty) {
      list = list.where((n) => n.tags.contains(selectedTag)).toList();
    }
    if (selectedFolderId != null) {
      list = list.where((n) => n.folderId == selectedFolderId).toList();
    }
    return list;
  }

  Set<String> get allTags {
    final set = <String>{};
    for (final n in notes) {
      set.addAll(n.tags);
    }
    return set;
  }

  @override
  List<Object?> get props => [notes, searchQuery, selectedTag, selectedFolderId];
}

class NotesError extends NotesState {
  final String message;

  const NotesError(this.message);

  @override
  List<Object?> get props => [message];
}
