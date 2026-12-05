import 'package:equatable/equatable.dart';

class NoteFolder extends Equatable {
  final String id;
  final String name;
  final String? parentId;
  final String colorHex;
  final DateTime createdAt;

  const NoteFolder({
    required this.id,
    required this.name,
    this.parentId,
    this.colorHex = '#3D5A45',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'parent_id': parentId,
      'color_hex': colorHex,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory NoteFolder.fromMap(Map<String, dynamic> map) {
    return NoteFolder(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? 'Folder',
      parentId: map['parent_id']?.toString(),
      colorHex: map['color_hex']?.toString() ?? '#3D5A45',
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, name, parentId, colorHex];
}
