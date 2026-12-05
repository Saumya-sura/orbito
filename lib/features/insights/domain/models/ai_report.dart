import 'package:equatable/equatable.dart';

class AiReport extends Equatable {
  final String id;
  final String periodStart;
  final String periodEnd;
  final List<String> keyObservations;
  final List<String> whatIsWorking;
  final List<String> frictionPoints;
  final List<String> recommendedAdjustments;
  final String rawSummary;
  final DateTime createdAt;

  const AiReport({
    required this.id,
    required this.periodStart,
    required this.periodEnd,
    required this.keyObservations,
    required this.whatIsWorking,
    required this.frictionPoints,
    required this.recommendedAdjustments,
    required this.rawSummary,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'period_start': periodStart,
      'period_end': periodEnd,
      'key_observations': keyObservations,
      'what_is_working': whatIsWorking,
      'friction_points': frictionPoints,
      'recommended_adjustments': recommendedAdjustments,
      'raw_summary': rawSummary,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory AiReport.fromMap(Map<String, dynamic> map) {
    return AiReport(
      id: map['id']?.toString() ?? '',
      periodStart: map['period_start']?.toString() ?? '',
      periodEnd: map['period_end']?.toString() ?? '',
      keyObservations:
          (map['key_observations'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      whatIsWorking:
          (map['what_is_working'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      frictionPoints:
          (map['friction_points'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      recommendedAdjustments:
          (map['recommended_adjustments'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      rawSummary: map['raw_summary']?.toString() ?? '',
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [
        id,
        periodStart,
        periodEnd,
        keyObservations,
        whatIsWorking,
        frictionPoints,
        recommendedAdjustments,
        rawSummary,
        createdAt,
      ];
}
