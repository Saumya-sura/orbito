import 'package:equatable/equatable.dart';
import '../../../../shared/models/common_enums.dart';

class TaskSubtask extends Equatable {
  final String id;
  final String title;
  final bool isCompleted;

  const TaskSubtask({
    required this.id,
    required this.title,
    this.isCompleted = false,
  });

  TaskSubtask copyWith({String? title, bool? isCompleted}) {
    return TaskSubtask(
      id: id,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {'id': id, 'title': title, 'is_completed': isCompleted};
  }

  factory TaskSubtask.fromMap(Map<String, dynamic> map) {
    return TaskSubtask(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Subtask',
      isCompleted: map['is_completed'] == true,
    );
  }

  @override
  List<Object?> get props => [id, title, isCompleted];
}

class TaskItem extends Equatable {
  final String id;
  final String title;
  final String? description;
  final Priority priority;
  final TaskStatus status;
  final String plannedDate; // 'yyyy-MM-dd'
  final String? dueTime; // 'HH:mm'
  final int estimatedDurationMinutes;
  final int? actualDurationMinutes;
  final int postponedCount;
  final String category;
  final bool isTopPriority;
  final String? urlLink;
  final List<TaskSubtask> subtasks;
  final String? connectedGoalId;
  final List<String> connectedNoteIds;
  final List<EmbeddedAttachment> attachments;
  final int? pomodoroMinutes;
  final int stackOrder;
  final DateTime? completedAt;
  final DateTime createdAt;

  const TaskItem({
    required this.id,
    required this.title,
    this.description,
    this.priority = Priority.medium,
    this.status = TaskStatus.notStarted,
    required this.plannedDate,
    this.dueTime,
    this.estimatedDurationMinutes = 30,
    this.actualDurationMinutes,
    this.postponedCount = 0,
    this.category = 'Personal',
    this.isTopPriority = false,
    this.urlLink,
    this.subtasks = const [],
    this.connectedGoalId,
    this.connectedNoteIds = const [],
    this.attachments = const [],
    this.pomodoroMinutes,
    this.stackOrder = 0,
    this.completedAt,
    required this.createdAt,
  });

  bool get isCompleted => status == TaskStatus.completed;
  DayPart get dayPart => DayPart.fromTaskDueTime(dueTime);
  int get effectivePomodoroMinutes => (pomodoroMinutes ?? estimatedDurationMinutes).clamp(5, 180);
  bool get hasClockTime =>
      dueTime != null && dueTime!.trim().isNotEmpty && !DayPart.isNamedSlot(dueTime);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'priority': priority.name,
      'status': status.name,
      'planned_date': plannedDate,
      'due_time': dueTime,
      'estimated_duration_minutes': estimatedDurationMinutes,
      'actual_duration_minutes': actualDurationMinutes,
      'postponed_count': postponedCount,
      'category': category,
      'is_top_priority': isTopPriority,
      'url_link': urlLink,
      'subtasks': subtasks.map((s) => s.toMap()).toList(),
      'connected_goal_id': connectedGoalId,
      'connected_note_ids': connectedNoteIds,
      'attachments': attachments.map((a) => a.toMap()).toList(),
      'pomodoro_minutes': pomodoroMinutes,
      'stack_order': stackOrder,
      'completed_at': completedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory TaskItem.fromMap(Map<String, dynamic> map) {
    final created =
        DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now();
    final rawPlanned = map['planned_date']?.toString();
    final safePlanned = (rawPlanned != null && rawPlanned.isNotEmpty)
        ? rawPlanned
        : '${created.year.toString().padLeft(4, '0')}-${created.month.toString().padLeft(2, '0')}-${created.day.toString().padLeft(2, '0')}';

    return TaskItem(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Untitled Task',
      description: map['description']?.toString(),
      priority: Priority.fromString(map['priority']?.toString()),
      status: TaskStatus.fromString(map['status']?.toString()),
      plannedDate: safePlanned,
      dueTime: map['due_time']?.toString(),
      estimatedDurationMinutes: (map['estimated_duration_minutes'] as num?)?.toInt() ?? 30,
      actualDurationMinutes: (map['actual_duration_minutes'] as num?)?.toInt(),
      postponedCount: (map['postponed_count'] as num?)?.toInt() ?? 0,
      category: map['category']?.toString() ?? 'Personal',
      isTopPriority: map['is_top_priority'] == true,
      urlLink: map['url_link']?.toString(),
      subtasks: (map['subtasks'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((s) => TaskSubtask.fromMap(Map<String, dynamic>.from(s)))
              .toList() ??
          [],
      connectedGoalId: map['connected_goal_id']?.toString(),
      connectedNoteIds: (map['connected_note_ids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      attachments: EmbeddedAttachment.parseList(map['attachments']),
      pomodoroMinutes: (map['pomodoro_minutes'] as num?)?.toInt(),
      stackOrder: (map['stack_order'] as num?)?.toInt() ?? 0,
      completedAt: map['completed_at'] != null
          ? DateTime.tryParse(map['completed_at'].toString())
          : null,
      createdAt: created,
    );
  }

  TaskItem copyWith({
    String? title,
    String? description,
    Priority? priority,
    TaskStatus? status,
    String? plannedDate,
    String? dueTime,
    bool clearDueTime = false,
    DayPart? dayPart,
    int? estimatedDurationMinutes,
    int? actualDurationMinutes,
    int? postponedCount,
    String? category,
    bool? isTopPriority,
    String? urlLink,
    List<TaskSubtask>? subtasks,
    String? connectedGoalId,
    List<String>? connectedNoteIds,
    List<EmbeddedAttachment>? attachments,
    int? pomodoroMinutes,
    bool clearPomodoroMinutes = false,
    int? stackOrder,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    final resolvedDueTime = clearDueTime
        ? null
        : (dayPart != null ? dayPart.taskDueTimeValue : (dueTime ?? this.dueTime));
    return TaskItem(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      plannedDate: plannedDate ?? this.plannedDate,
      dueTime: resolvedDueTime,
      estimatedDurationMinutes: estimatedDurationMinutes ?? this.estimatedDurationMinutes,
      actualDurationMinutes: actualDurationMinutes ?? this.actualDurationMinutes,
      postponedCount: postponedCount ?? this.postponedCount,
      category: category ?? this.category,
      isTopPriority: isTopPriority ?? this.isTopPriority,
      urlLink: urlLink ?? this.urlLink,
      subtasks: subtasks ?? this.subtasks,
      connectedGoalId: connectedGoalId ?? this.connectedGoalId,
      connectedNoteIds: connectedNoteIds ?? this.connectedNoteIds,
      attachments: attachments ?? this.attachments,
      pomodoroMinutes: clearPomodoroMinutes ? null : (pomodoroMinutes ?? this.pomodoroMinutes),
      stackOrder: stackOrder ?? this.stackOrder,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        priority,
        status,
        plannedDate,
        dueTime,
        estimatedDurationMinutes,
        actualDurationMinutes,
        postponedCount,
        category,
        isTopPriority,
        urlLink,
        subtasks,
        connectedGoalId,
        connectedNoteIds,
        attachments,
        pomodoroMinutes,
        stackOrder,
        completedAt,
      ];
}
