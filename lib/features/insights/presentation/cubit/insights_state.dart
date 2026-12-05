import 'package:equatable/equatable.dart';
import '../../domain/models/ai_report.dart';
import '../../domain/models/deterministic_metrics.dart';

abstract class InsightsState extends Equatable {
  const InsightsState();

  @override
  List<Object?> get props => [];
}

class InsightsInitial extends InsightsState {}

class InsightsLoading extends InsightsState {}

class InsightsLoaded extends InsightsState {
  final DeterministicMetrics metrics;
  final AiReport? latestReport;
  final List<AiReport> historicalReports;

  const InsightsLoaded({
    required this.metrics,
    this.latestReport,
    required this.historicalReports,
  });

  @override
  List<Object?> get props => [metrics, latestReport, historicalReports];
}

class InsightsError extends InsightsState {
  final String message;

  const InsightsError(this.message);

  @override
  List<Object?> get props => [message];
}
