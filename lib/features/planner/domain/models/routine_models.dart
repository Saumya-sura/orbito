import 'package:equatable/equatable.dart';

class MorningStartup extends Equatable {
  final String id;
  final String routineDate; // 'yyyy-MM-dd'
  final String? intention;
  final List<String> topPriorityTaskIds;
  final bool isCompleted;
  final DateTime? completedAt;

  const MorningStartup({
    required this.id,
    required this.routineDate,
    this.intention,
    this.topPriorityTaskIds = const [],
    this.isCompleted = false,
    this.completedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'routine_date': routineDate,
      'intention': intention,
      'top_priority_task_ids': topPriorityTaskIds,
      'is_completed': isCompleted,
      'completed_at': completedAt?.toIso8601String(),
    };
  }

  factory MorningStartup.fromMap(Map<String, dynamic> map) {
    return MorningStartup(
      id: map['id']?.toString() ?? '',
      routineDate: map['routine_date']?.toString() ?? '',
      intention: map['intention']?.toString(),
      topPriorityTaskIds: (map['top_priority_task_ids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isCompleted: map['is_completed'] == true,
      completedAt: map['completed_at'] != null
          ? DateTime.tryParse(map['completed_at'].toString())
          : null,
    );
  }

  @override
  List<Object?> get props => [id, routineDate, intention, topPriorityTaskIds, isCompleted, completedAt];
}

class EveningShutdown extends Equatable {
  final String id;
  final String routineDate; // 'yyyy-MM-dd'
  final String? biggestAchievement;
  final String? challengesFaced;
  final String? lessonsLearned;
  final String? gratitude;
  final String? tomorrowIntention;
  final List<String> tomorrowPriorityTaskIds;
  final bool isCompleted;
  final DateTime? completedAt;

  const EveningShutdown({
    required this.id,
    required this.routineDate,
    this.biggestAchievement,
    this.challengesFaced,
    this.lessonsLearned,
    this.gratitude,
    this.tomorrowIntention,
    this.tomorrowPriorityTaskIds = const [],
    this.isCompleted = false,
    this.completedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'routine_date': routineDate,
      'biggest_achievement': biggestAchievement,
      'challenges_faced': challengesFaced,
      'lessons_learned': lessonsLearned,
      'gratitude': gratitude,
      'tomorrow_intention': tomorrowIntention,
      'tomorrow_priority_task_ids': tomorrowPriorityTaskIds,
      'is_completed': isCompleted,
      'completed_at': completedAt?.toIso8601String(),
    };
  }

  factory EveningShutdown.fromMap(Map<String, dynamic> map) {
    return EveningShutdown(
      id: map['id']?.toString() ?? '',
      routineDate: map['routine_date']?.toString() ?? '',
      biggestAchievement: map['biggest_achievement']?.toString(),
      challengesFaced: map['challenges_faced']?.toString(),
      lessonsLearned: map['lessons_learned']?.toString(),
      gratitude: map['gratitude']?.toString(),
      tomorrowIntention: map['tomorrow_intention']?.toString(),
      tomorrowPriorityTaskIds: (map['tomorrow_priority_task_ids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isCompleted: map['is_completed'] == true,
      completedAt: map['completed_at'] != null
          ? DateTime.tryParse(map['completed_at'].toString())
          : null,
    );
  }

  @override
  List<Object?> get props => [
        id,
        routineDate,
        biggestAchievement,
        challengesFaced,
        lessonsLearned,
        gratitude,
        tomorrowIntention,
        tomorrowPriorityTaskIds,
        isCompleted,
        completedAt,
      ];
}
