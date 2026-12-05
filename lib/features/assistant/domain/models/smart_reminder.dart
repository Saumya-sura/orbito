import 'package:equatable/equatable.dart';

class SmartReminder extends Equatable {
  final String id;
  final String title;
  final String? urlLink;
  final String targetDate; // 'yyyy-MM-dd'
  final String targetTime; // 'HH:mm'
  final List<int> leadDaysIntervals; // e.g. [5, 1, 0]
  final bool isCompleted;
  final String? taskId;
  final String? noteId;
  final DateTime createdAt;

  const SmartReminder({
    required this.id,
    required this.title,
    this.urlLink,
    required this.targetDate,
    this.targetTime = '09:00',
    this.leadDaysIntervals = const [5, 1, 0],
    this.isCompleted = false,
    this.taskId,
    this.noteId,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'url_link': urlLink,
      'target_date': targetDate,
      'target_time': targetTime,
      'lead_days_intervals': leadDaysIntervals,
      'is_completed': isCompleted,
      'task_id': taskId,
      'note_id': noteId,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory SmartReminder.fromMap(Map<String, dynamic> map) {
    final rawLead = map['lead_days_intervals'] as List<dynamic>?;
    return SmartReminder(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Reminder',
      urlLink: map['url_link']?.toString(),
      targetDate: map['target_date']?.toString() ?? '',
      targetTime: map['target_time']?.toString() ?? '09:00',
      leadDaysIntervals: rawLead
              ?.map((e) => (e is num) ? e.toInt() : int.tryParse(e.toString()) ?? 0)
              .toList() ??
          [5, 1, 0],
      isCompleted: map['is_completed'] == true,
      taskId: map['task_id']?.toString(),
      noteId: map['note_id']?.toString(),
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        urlLink,
        targetDate,
        targetTime,
        leadDaysIntervals,
        isCompleted,
        taskId,
        noteId,
      ];
}
