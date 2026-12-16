import 'package:equatable/equatable.dart';

class HabitCompletion extends Equatable {
  final String id;
  final String habitId;
  final String completionDate; // 'yyyy-MM-dd'
  final String status; // 'completed', 'skipped'
  final int completedValue;
  final String? notes;
  final DateTime completedAt;

  const HabitCompletion({
    required this.id,
    required this.habitId,
    required this.completionDate,
    this.status = 'completed',
    this.completedValue = 1,
    this.notes,
    required this.completedAt,
  });

  bool get isCompleted => status == 'completed';
  bool get isFrozen => status == 'frozen';
  bool get countsTowardStreak => isCompleted || isFrozen;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'habit_id': habitId,
      'completion_date': completionDate,
      'status': status,
      'completed_value': completedValue,
      'notes': notes,
      'completed_at': completedAt.toIso8601String(),
    };
  }

  factory HabitCompletion.fromMap(Map<String, dynamic> map) {
    final habitId = map['habit_id']?.toString() ?? '';
    final completionDate = map['completion_date']?.toString() ?? '';
    final rawId = map['id']?.toString();
    final safeId = (rawId != null && rawId.isNotEmpty)
        ? rawId
        : (habitId.isNotEmpty && completionDate.isNotEmpty
            ? '${habitId}_$completionDate'
            : '');
    return HabitCompletion(
      id: safeId,
      habitId: habitId,
      completionDate: completionDate,
      status: map['status']?.toString() ?? 'completed',
      completedValue: (map['completed_value'] as num?)?.toInt() ?? 1,
      notes: map['notes']?.toString(),
      completedAt:
          DateTime.tryParse(map['completed_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, habitId, completionDate, status, completedValue, notes, completedAt];
}
