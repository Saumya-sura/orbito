import 'package:equatable/equatable.dart';

class WeeklyFocusContract extends Equatable {
  final String id;
  final String weekStartDate; // 'yyyy-MM-dd'
  final String weekEndDate; // 'yyyy-MM-dd'
  final List<String> strategicOutcomes; // 3 major outcomes
  final String strategicRationale;
  final bool isApproved;
  final DateTime createdAt;

  const WeeklyFocusContract({
    required this.id,
    required this.weekStartDate,
    required this.weekEndDate,
    required this.strategicOutcomes,
    required this.strategicRationale,
    this.isApproved = false,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'week_start_date': weekStartDate,
      'week_end_date': weekEndDate,
      'strategic_outcomes': strategicOutcomes,
      'strategic_rationale': strategicRationale,
      'is_approved': isApproved,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory WeeklyFocusContract.fromMap(Map<String, dynamic> map) {
    return WeeklyFocusContract(
      id: map['id']?.toString() ?? '',
      weekStartDate: map['week_start_date']?.toString() ?? '',
      weekEndDate: map['week_end_date']?.toString() ?? '',
      strategicOutcomes: (map['strategic_outcomes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      strategicRationale: map['strategic_rationale']?.toString() ?? '',
      isApproved: map['is_approved'] == true,
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, weekStartDate, weekEndDate, strategicOutcomes, strategicRationale, isApproved];
}
