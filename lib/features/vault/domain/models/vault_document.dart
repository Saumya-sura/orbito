import 'package:equatable/equatable.dart';

/// Represents a cross-device document (PDF, DOCX, Resume, Certificate, Image)
/// stored locally in Hive and synced via private Supabase Storage (`orbito-vault`).
class VaultDocument extends Equatable {
  final String id;
  final String title;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String category; // 'Resume / CV', 'ID & Docs', 'Work', 'Study', 'General'
  final String storagePath;
  final String? inlineB64;
  final bool isPinned;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  static const List<String> categories = [
    'Resume / CV',
    'ID & Docs',
    'Work',
    'Study',
    'General',
  ];

  const VaultDocument({
    required this.id,
    required this.title,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    this.category = 'General',
    required this.storagePath,
    this.inlineB64,
    this.isPinned = false,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  String get extensionLabel {
    final idx = fileName.lastIndexOf('.');
    if (idx < 0 || idx >= fileName.length - 1) return 'FILE';
    return fileName.substring(idx + 1).toUpperCase();
  }

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  bool get isPdf =>
      mimeType.toLowerCase().contains('pdf') ||
      fileName.toLowerCase().endsWith('.pdf');

  bool get isImage => mimeType.toLowerCase().startsWith('image/');

  VaultDocument copyWith({
    String? title,
    String? fileName,
    String? mimeType,
    int? sizeBytes,
    String? category,
    String? storagePath,
    String? inlineB64,
    bool clearInlineB64 = false,
    bool? isPinned,
    String? notes,
    DateTime? updatedAt,
  }) {
    return VaultDocument(
      id: id,
      title: title ?? this.title,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      category: category ?? this.category,
      storagePath: storagePath ?? this.storagePath,
      inlineB64: clearInlineB64 ? null : (inlineB64 ?? this.inlineB64),
      isPinned: isPinned ?? this.isPinned,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'file_name': fileName,
      'mime_type': mimeType,
      'size_bytes': sizeBytes,
      'category': category,
      'storage_path': storagePath,
      if (inlineB64 != null) 'inline_b64': inlineB64,
      'is_pinned': isPinned,
      if (notes != null) 'notes': notes,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory VaultDocument.fromMap(Map<String, dynamic> map) {
    return VaultDocument(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? map['file_name']?.toString() ?? 'Document',
      fileName: map['file_name']?.toString() ?? 'document.bin',
      mimeType: map['mime_type']?.toString() ?? 'application/octet-stream',
      sizeBytes: (map['size_bytes'] as num?)?.toInt() ?? 0,
      category: map['category']?.toString() ?? 'General',
      storagePath: map['storage_path']?.toString() ?? '',
      inlineB64: map['inline_b64']?.toString(),
      isPinned: map['is_pinned'] == true,
      notes: map['notes']?.toString(),
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(map['updated_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        fileName,
        mimeType,
        sizeBytes,
        category,
        storagePath,
        inlineB64,
        isPinned,
        notes,
        createdAt,
        updatedAt,
      ];
}
