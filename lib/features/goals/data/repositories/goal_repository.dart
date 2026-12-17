import 'package:intl/intl.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../shared/models/common_enums.dart';
import '../../domain/models/goal.dart';

class GoalRepository {
  final LocalStorageService _storage;
  final SupabaseService _supabase;

  GoalRepository({
    required LocalStorageService storage,
    required SupabaseService supabase,
  })  : _storage = storage,
        _supabase = supabase;

  String get _ownerKey => _supabase.currentUser?.id ?? 'guest';

  void _notifyChanged() {
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().notifyDataChanged();
    }
  }

  List<Goal> getAllGoals() {
    return _storage.getAllGoals().map((m) => Goal.fromMap(m)).toList();
  }

  List<Goal> getGoalsByTimeframe(GoalTimeframe timeframe) {
    return getAllGoals().where((g) => g.timeframe == timeframe).toList();
  }

  Future<void> saveGoal(Goal goal) async {
    final map = Map<String, dynamic>.from(goal.toMap());
    await _storage.saveGoal(goal.id, map);

    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
      try {
        map['user_id'] = _supabase.currentUser!.id;
        await SupabaseService.upsertWithOptionalColumnFallback(
          _supabase.client!,
          'goals',
          map,
        );
      } catch (_) {
        await _storage.addToSyncQueue('goal_${goal.id}', {
          'table': 'goals',
          'action': 'upsert',
          'owner_id': _ownerKey,
          'data': goal.toMap(),
        });
      }
    } else {
      await _storage.addToSyncQueue('goal_${goal.id}', {
        'table': 'goals',
        'action': 'upsert',
        'owner_id': _ownerKey,
        'data': goal.toMap(),
      });
    }
    _notifyChanged();
  }

  Future<void> deleteGoal(String goalId) async {
    await _storage.deleteGoal(goalId);

    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client!.from('goals').delete().eq('id', goalId);
      } catch (_) {
        await _storage.addToSyncQueue('goal_del_$goalId', {
          'table': 'goals',
          'action': 'delete',
          'owner_id': _ownerKey,
          'id': goalId,
        });
      }
    } else {
      await _storage.addToSyncQueue('goal_del_$goalId', {
        'table': 'goals',
        'action': 'delete',
        'owner_id': _ownerKey,
        'id': goalId,
      });
    }
    _notifyChanged();
  }

  Future<void> toggleMilestone(String goalId, String milestoneId) async {
    final all = getAllGoals();
    final matches = all.where((g) => g.id == goalId).toList();
    if (matches.isEmpty) return;
    final goal = matches.first;

    final updatedMilestones = goal.milestones.map((m) {
      if (m.id == milestoneId) {
        return m.copyWith(isCompleted: !m.isCompleted);
      }
      return m;
    }).toList();

    final tempGoal = goal.copyWith(milestones: updatedMilestones);
    final updated = tempGoal.copyWith(
      progressPercentage: tempGoal.calculateEffectiveProgress(),
      updatedAt: DateTime.now(),
    );

    await saveGoal(updated);
  }

  Future<void> incrementNumericTarget(String goalId, double delta) async {
    final goal = getAllGoals().where((g) => g.id == goalId).firstOrNull;
    if (goal == null || !goal.hasNumericTarget) return;
    final maxVal = goal.targetValue!;
    final nextVal = (goal.currentValue + delta).clamp(0.0, maxVal * 2);
    final pct = ((nextVal / maxVal) * 100).round().clamp(0, 100);
    await saveGoal(
      goal.copyWith(
        currentValue: nextVal,
        progressPercentage: pct,
        status: nextVal >= maxVal ? GoalStatus.completed : GoalStatus.active,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> setManualProgress(
    String goalId,
    int percent, {
    bool? markCompleted,
  }) async {
    final goal = getAllGoals().where((g) => g.id == goalId).firstOrNull;
    if (goal == null) return;
    final clamped = percent.clamp(0, 100);
    final isComplete = markCompleted ?? (clamped >= 100);
    await saveGoal(
      goal.copyWith(
        progressPercentage: isComplete ? 100 : clamped,
        status: isComplete ? GoalStatus.completed : GoalStatus.active,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> toggleCheckInDate(String goalId, {DateTime? date}) async {
    final goal = getAllGoals().where((g) => g.id == goalId).firstOrNull;
    if (goal == null) return;
    final dayStr = DateFormat('yyyy-MM-dd').format(date ?? DateTime.now());
    final dates = List<String>.from(goal.checkInDates);
    int nextPct = goal.progressPercentage;
    if (dates.contains(dayStr)) {
      dates.remove(dayStr);
      if (goal.milestones.isEmpty && !goal.hasNumericTarget && nextPct >= 10) {
        nextPct = (nextPct - 10).clamp(0, 100);
      }
    } else {
      dates.add(dayStr);
      dates.sort();
      if (goal.milestones.isEmpty && !goal.hasNumericTarget) {
        nextPct = (nextPct + 10).clamp(0, 100);
      }
    }
    await saveGoal(
      goal.copyWith(
        checkInDates: dates,
        progressPercentage: nextPct,
        status: nextPct >= 100 ? GoalStatus.completed : goal.status,
        updatedAt: DateTime.now(),
      ),
    );
  }
}
