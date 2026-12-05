import 'package:equatable/equatable.dart';
import 'package:orbito/features/assistant/domain/models/weekly_focus_contract.dart';
import 'package:orbito/features/assistant/domain/services/assistant_intelligence_engine.dart';

abstract class AssistantState extends Equatable {
  const AssistantState();

  @override
  List<Object?> get props => [];
}

class AssistantInitial extends AssistantState {}

class AssistantLoading extends AssistantState {}

class AssistantLoaded extends AssistantState {
  final WorkloadRealityEvaluation workloadEvaluation;
  final List<StaleReadLaterItem> staleReadLaterItems;
  final List<HabitFrictionDiagnostic> habitFrictionDiagnostics;
  final WeeklyFocusContract weeklyContract;

  const AssistantLoaded({
    required this.workloadEvaluation,
    required this.staleReadLaterItems,
    required this.habitFrictionDiagnostics,
    required this.weeklyContract,
  });

  @override
  List<Object?> get props => [
        workloadEvaluation,
        staleReadLaterItems,
        habitFrictionDiagnostics,
        weeklyContract,
      ];
}

class AssistantError extends AssistantState {
  final String message;

  const AssistantError(this.message);

  @override
  List<Object?> get props => [message];
}
