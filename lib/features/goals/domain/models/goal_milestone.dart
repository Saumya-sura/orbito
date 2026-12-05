import 'package:equatable/equatable.dart';

class GoalMilestone extends Equatable {
  final String id;
  final String goalId;
  final String title;
  final bool isCompleted;
  final int sortOrder;

  const GoalMilestone({
    required this.id,
    required this.goalId,
    required this.title,
    this.isCompleted = false,
    this.sortOrder = 0,
  });

  GoalMilestone copyWith({String? title, bool? isCompleted, int? sortOrder}) {
    return GoalMilestone(
      id: id,
      goalId: goalId,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'goal_id': goalId,
      'title': title,
      'is_completed': isCompleted,
      'sort_order': sortOrder,
    };
  }

  factory GoalMilestone.fromMap(Map<String, dynamic> map) {
    return GoalMilestone(
      id: map['id']?.toString() ?? '',
      goalId: map['goal_id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Milestone',
      isCompleted: map['is_completed'] == true,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  List<Object?> get props => [id, goalId, title, isCompleted, sortOrder];
}
