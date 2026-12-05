import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/repositories/insights_repository.dart';
import 'insights_state.dart';

class InsightsCubit extends Cubit<InsightsState> {
  final InsightsRepository _repository;

  InsightsCubit(this._repository) : super(InsightsInitial());

  void loadInsights() {
    emit(InsightsLoading());
    try {
      final metrics = _repository.computeCurrentMetrics(lookbackDays: 14);
      final savedReports = _repository.getSavedReports();
      final latest = savedReports.isNotEmpty ? savedReports.first : null;

      emit(InsightsLoaded(
        metrics: metrics,
        latestReport: latest,
        historicalReports: savedReports,
      ));
    } catch (e) {
      emit(InsightsError(e.toString()));
    }
  }

  Future<void> generateNewReport() async {
    emit(InsightsLoading());
    try {
      final newReport = await _repository.generateWeeklyReport();
      final metrics = _repository.computeCurrentMetrics(lookbackDays: 14);
      final savedReports = _repository.getSavedReports();

      emit(InsightsLoaded(
        metrics: metrics,
        latestReport: newReport,
        historicalReports: savedReports,
      ));
    } catch (e) {
      emit(InsightsError(e.toString()));
    }
  }
}
