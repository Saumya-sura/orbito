import 'package:equatable/equatable.dart';
import '../../../../shared/models/common_enums.dart';

class Habit extends Equatable {
  final String id;
  final String title;
  final String? description;
  final String iconName;
  final String colorHex;
  final String category;
  final FrequencyType frequencyType;
  final List<int> scheduledDays; // 1 = Mon ... 7 = Sun
  final int targetValue;
  final String targetUnit;
  final Priority priority;
  final TaskStatus status;
  final int pomodoroMinutes;
  final List<EmbeddedAttachment> attachments;
  final List<String> connectedNoteIds;
  final int stackOrder;
  final DateTime startDate;
  final DateTime? endDate;
  final bool isActive;
  final DateTime createdAt;

  const Habit({
    required this.id,
    required this.title,
    this.description,
    this.iconName = 'check_circle',
    this.colorHex = '#3D5A45',
    this.category = 'Health',
    this.frequencyType = FrequencyType.daily,
    this.scheduledDays = const [1, 2, 3, 4, 5, 6, 7],
    this.targetValue = 1,
    this.targetUnit = 'times',
    this.priority = Priority.medium,
    this.status = TaskStatus.notStarted,
    this.pomodoroMinutes = 25,
    this.attachments = const [],
    this.connectedNoteIds = const [],
    this.stackOrder = 0,
    required this.startDate,
    this.endDate,
    this.isActive = true,
    required this.createdAt,
  });

  bool isScheduledOn(DateTime date) {
    if (!isActive) return false;
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final normalizedStart = DateTime(startDate.year, startDate.month, startDate.day);
    if (normalizedDate.isBefore(normalizedStart)) return false;
    if (endDate != null) {
      final normalizedEnd = DateTime(endDate!.year, endDate!.month, endDate!.day);
      if (normalizedDate.isAfter(normalizedEnd)) return false;
    }

    switch (frequencyType) {
      case FrequencyType.daily:
        return true;
      case FrequencyType.weekdays:
        return date.weekday >= 1 && date.weekday <= 5;
      case FrequencyType.specificDays:
        return scheduledDays.contains(date.weekday);
      case FrequencyType.weeklyTarget:
        return true; // Any day contributes to the weekly target
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'icon_name': iconName,
      'color_hex': colorHex,
      'category': category,
      'frequency_type': frequencyType.name,
      'scheduled_days': scheduledDays,
      'target_value': targetValue,
      'target_unit': targetUnit,
      'priority': priority.name,
      'status': status.name,
      'pomodoro_minutes': pomodoroMinutes,
      'attachments': attachments.map((a) => a.toMap()).toList(),
      'connected_note_ids': connectedNoteIds,
      'stack_order': stackOrder,
      'start_date': startDate.toIso8601String(),
      'end_date': endDate?.toIso8601String(),
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Habit.fromMap(Map<String, dynamic> map) {
    final rawDays = map['scheduled_days'] as List<dynamic>?;
    final parsedDays = rawDays
            ?.map((e) => (e is num) ? e.toInt() : int.tryParse(e.toString()) ?? 1)
            .toList() ??
        [1, 2, 3, 4, 5, 6, 7];

    return Habit(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Habit',
      description: map['description']?.toString(),
      iconName: map['icon_name']?.toString() ?? 'check_circle',
      colorHex: map['color_hex']?.toString() ?? '#3D5A45',
      category: map['category']?.toString() ?? 'General',
      frequencyType: FrequencyType.fromString(map['frequency_type']?.toString()),
      scheduledDays: parsedDays,
      targetValue: (map['target_value'] as num?)?.toInt() ?? 1,
      targetUnit: map['target_unit']?.toString() ?? 'times',
      priority: Priority.fromString(map['priority']?.toString()),
      status: TaskStatus.fromString(map['status']?.toString()),
      pomodoroMinutes: (map['pomodoro_minutes'] as num?)?.toInt() ?? 25,
      attachments: EmbeddedAttachment.parseList(map['attachments']),
      connectedNoteIds: (map['connected_note_ids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      stackOrder: (map['stack_order'] as num?)?.toInt() ?? 0,
      startDate: DateTime.tryParse(map['start_date']?.toString() ?? '') ?? DateTime.now(),
      endDate: map['end_date'] != null
          ? DateTime.tryParse(map['end_date'].toString())
          : null,
      isActive: map['is_active'] != false,
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  DayPart get dayPart => DayPart.fromHabitIcon(iconName);

  Habit copyWith({
    String? title,
    String? description,
    String? iconName,
    DayPart? dayPart,
    String? colorHex,
    String? category,
    FrequencyType? frequencyType,
    List<int>? scheduledDays,
    int? targetValue,
    String? targetUnit,
    Priority? priority,
    TaskStatus? status,
    int? pomodoroMinutes,
    List<EmbeddedAttachment>? attachments,
    List<String>? connectedNoteIds,
    int? stackOrder,
    DateTime? startDate,
    DateTime? endDate,
    bool? isActive,
  }) {
    return Habit(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      iconName: dayPart != null ? dayPart.habitIconKey : (iconName ?? this.iconName),
      colorHex: colorHex ?? this.colorHex,
      category: category ?? this.category,
      frequencyType: frequencyType ?? this.frequencyType,
      scheduledDays: scheduledDays ?? this.scheduledDays,
      targetValue: targetValue ?? this.targetValue,
      targetUnit: targetUnit ?? this.targetUnit,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      pomodoroMinutes: pomodoroMinutes ?? this.pomodoroMinutes,
      attachments: attachments ?? this.attachments,
      connectedNoteIds: connectedNoteIds ?? this.connectedNoteIds,
      stackOrder: stackOrder ?? this.stackOrder,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        iconName,
        colorHex,
        category,
        frequencyType,
        scheduledDays,
        targetValue,
        targetUnit,
        priority,
        status,
        pomodoroMinutes,
        attachments,
        connectedNoteIds,
        stackOrder,
        startDate,
        endDate,
        isActive,
      ];
}
