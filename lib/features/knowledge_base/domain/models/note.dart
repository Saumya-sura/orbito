import 'package:equatable/equatable.dart';
import '../../../../shared/models/common_enums.dart';

class Note extends Equatable {
  final String id;
  final String title;
  final String content;
  final NoteType noteType;
  final String? folderId;
  final List<String> tags;
  final bool isPinned;
  final bool isArchived;
  final bool isDeleted;
  final List<String> connectedTaskIds;
  final List<String> connectedGoalIds;
  final List<String> connectedHabitIds;
  final List<String> backlinkNoteIds;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Note({
    required this.id,
    required this.title,
    this.content = '',
    this.noteType = NoteType.standard,
    this.folderId,
    this.tags = const [],
    this.isPinned = false,
    this.isArchived = false,
    this.isDeleted = false,
    this.connectedTaskIds = const [],
    this.connectedGoalIds = const [],
    this.connectedHabitIds = const [],
    this.backlinkNoteIds = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'note_type': noteType.name,
      'folder_id': folderId,
      'tags': tags,
      'is_pinned': isPinned,
      'is_archived': isArchived,
      'is_deleted': isDeleted,
      'connected_task_ids': connectedTaskIds,
      'connected_goal_ids': connectedGoalIds,
      'connected_habit_ids': connectedHabitIds,
      'backlink_note_ids': backlinkNoteIds,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Note.fromMap(Map<String, dynamic> map) {
    return Note(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Untitled Note',
      content: map['content']?.toString() ?? '',
      noteType: NoteType.fromString(map['note_type']?.toString()),
      folderId: map['folder_id']?.toString(),
      tags: (map['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      isPinned: map['is_pinned'] == true,
      isArchived: map['is_archived'] == true,
      isDeleted: map['is_deleted'] == true,
      connectedTaskIds:
          (map['connected_task_ids'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      connectedGoalIds:
          (map['connected_goal_ids'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      connectedHabitIds:
          (map['connected_habit_ids'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      backlinkNoteIds:
          (map['backlink_note_ids'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(map['updated_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  Note copyWith({
    String? title,
    String? content,
    NoteType? noteType,
    String? folderId,
    bool clearFolderId = false,
    List<String>? tags,
    bool? isPinned,
    bool? isArchived,
    bool? isDeleted,
    List<String>? connectedTaskIds,
    List<String>? connectedGoalIds,
    List<String>? connectedHabitIds,
    List<String>? backlinkNoteIds,
    DateTime? updatedAt,
  }) {
    return Note(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      noteType: noteType ?? this.noteType,
      folderId: clearFolderId ? null : (folderId ?? this.folderId),
      tags: tags ?? this.tags,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      isDeleted: isDeleted ?? this.isDeleted,
      connectedTaskIds: connectedTaskIds ?? this.connectedTaskIds,
      connectedGoalIds: connectedGoalIds ?? this.connectedGoalIds,
      connectedHabitIds: connectedHabitIds ?? this.connectedHabitIds,
      backlinkNoteIds: backlinkNoteIds ?? this.backlinkNoteIds,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        content,
        noteType,
        folderId,
        tags,
        isPinned,
        isArchived,
        isDeleted,
        connectedTaskIds,
        connectedGoalIds,
        connectedHabitIds,
        backlinkNoteIds,
      ];
}
