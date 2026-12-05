import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:orbito/features/assistant/data/repositories/assistant_repository.dart';
import 'package:orbito/features/assistant/domain/models/smart_reminder.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'assistant_state.dart';

class AssistantCubit extends Cubit<AssistantState> {
  final AssistantRepository _repository;

  AssistantCubit(this._repository) : super(AssistantInitial());

  void loadAssistantOverview() {
    emit(AssistantLoading());
    try {
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final workload = _repository.evaluateTodayWorkload(todayStr);
      final staleItems = _repository.getStaleReadLaterItems();
      final habitDiagnostics = _repository.getHabitFrictionDiagnostics();
      final contract = _repository.getWeeklyFocusContract();

      emit(AssistantLoaded(
        workloadEvaluation: workload,
        staleReadLaterItems: staleItems,
        habitFrictionDiagnostics: habitDiagnostics,
        weeklyContract: contract,
      ));
    } catch (e) {
      emit(AssistantError(e.toString()));
    }
  }

  Future<TaskItem> parseAndCreateTask(String naturalInput) async {
    final task = await _repository.createFromNaturalLanguage(naturalInput);
    loadAssistantOverview();
    return task;
  }

  Future<SmartReminder> createMultiStageReminder({
    required String title,
    String? urlLink,
    required String targetDate,
    String targetTime = '09:00',
    List<int> leadDaysIntervals = const [5, 1, 0],
  }) async {
    final reminder = await _repository.createSmartLinkReminder(
      title: title,
      urlLink: urlLink,
      targetDate: targetDate,
      targetTime: targetTime,
      leadDaysIntervals: leadDaysIntervals,
    );
    loadAssistantOverview();
    return reminder;
  }
}
