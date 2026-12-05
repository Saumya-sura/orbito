import '../../../../core/di/service_locator.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../shared/models/common_enums.dart';
import '../../domain/models/routine_models.dart';
import '../../domain/models/task_item.dart';

class PlannerRepository {
  final LocalStorageService _storage;
  final SupabaseService _supabase;

  PlannerRepository({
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

  // --- Tasks ---
  List<TaskItem> getTasksForDate(String dateStr) {
    return _storage
        .getTasksForDate(dateStr)
        .map((m) => TaskItem.fromMap(m))
        .toList();
  }

  List<TaskItem> getAllTasks() {
    return _storage
        .getAllTasks()
        .map((m) => TaskItem.fromMap(m))
        .toList();
  }

  List<TaskItem> getUnfinishedTasksPriorTo(String dateStr) {
    return _storage
        .getAllTasks()
        .where((m) {
          final planned = m['planned_date']?.toString();
          return planned != null &&
              planned.compareTo(dateStr) < 0 &&
              m['status']?.toString() != TaskStatus.completed.name &&
              m['status']?.toString() != TaskStatus.cancelled.name;
        })
        .map((m) => TaskItem.fromMap(m))
        .toList();
  }

  Future<void> saveTask(TaskItem task) async {
    final map = Map<String, dynamic>.from(task.toMap());
    map['updated_at'] = DateTime.now().toIso8601String();
    await _storage.saveTask(task.id, map);

    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
      try {
        final payload = Map<String, dynamic>.from(map);
        payload['user_id'] = _supabase.currentUser!.id;
        await _supabase.client!.from('tasks').upsert(payload);
      } catch (_) {
        await _storage.addToSyncQueue('task_${task.id}', {
          'table': 'tasks',
          'action': 'upsert',
          'owner_id': _ownerKey,
          'data': map,
        });
      }
    } else {
      await _storage.addToSyncQueue('task_${task.id}', {
        'table': 'tasks',
        'action': 'upsert',
        'owner_id': _ownerKey,
        'data': map,
      });
    }
    _notifyChanged();
  }

  Future<void> deleteTask(String taskId) async {
    await _storage.deleteTask(taskId);

    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client!.from('tasks').delete().eq('id', taskId);
      } catch (_) {
        await _storage.addToSyncQueue('task_del_$taskId', {
          'table': 'tasks',
          'action': 'delete',
          'owner_id': _ownerKey,
          'id': taskId,
        });
      }
    } else {
      await _storage.addToSyncQueue('task_del_$taskId', {
        'table': 'tasks',
        'action': 'delete',
        'owner_id': _ownerKey,
        'id': taskId,
      });
    }
    _notifyChanged();
  }

  /// Move/Reschedule task to a new target date, incrementing postponed count
  Future<void> rescheduleTask(String taskId, String newDateStr) async {
    final all = _storage.getAllTasks();
    final match = all.firstWhere((t) => t['id'] == taskId, orElse: () => {});
    if (match.isEmpty) return;

    final existing = TaskItem.fromMap(match);
    final updated = existing.copyWith(
      plannedDate: newDateStr,
      postponedCount: existing.postponedCount + 1,
      isTopPriority: false,
    );

    await saveTask(updated);
  }

  // --- Morning Startup ---
  MorningStartup? getMorningStartup(String dateStr) {
    final raw = _storage.getMorningStartup(dateStr);
    return raw != null ? MorningStartup.fromMap(raw) : null;
  }

  Future<void> saveMorningStartup(MorningStartup startup) async {
    final map = Map<String, dynamic>.from(startup.toMap());
    await _storage.saveMorningStartup(startup.routineDate, map);

    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
      try {
        map['user_id'] = _supabase.currentUser!.id;
        await _supabase.client!.from('morning_startups').upsert(
              map,
              onConflict: 'routine_date,user_id',
            );
      } catch (_) {
        await _storage.addToSyncQueue('morning_${startup.routineDate}', {
          'table': 'morning_startups',
          'action': 'upsert',
          'owner_id': _ownerKey,
          'data': startup.toMap(),
        });
      }
    } else {
      await _storage.addToSyncQueue('morning_${startup.routineDate}', {
        'table': 'morning_startups',
        'action': 'upsert',
        'owner_id': _ownerKey,
        'data': startup.toMap(),
      });
    }
    _notifyChanged();
  }

  // --- Evening Shutdown ---
  EveningShutdown? getEveningShutdown(String dateStr) {
    final raw = _storage.getEveningShutdown(dateStr);
    return raw != null ? EveningShutdown.fromMap(raw) : null;
  }

  Future<void> saveEveningShutdown(EveningShutdown shutdown) async {
    final map = Map<String, dynamic>.from(shutdown.toMap());
    await _storage.saveEveningShutdown(shutdown.routineDate, map);

    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
      try {
        map['user_id'] = _supabase.currentUser!.id;
        await _supabase.client!.from('evening_shutdowns').upsert(
              map,
              onConflict: 'routine_date,user_id',
            );
      } catch (_) {
        await _storage.addToSyncQueue('evening_${shutdown.routineDate}', {
          'table': 'evening_shutdowns',
          'action': 'upsert',
          'owner_id': _ownerKey,
          'data': shutdown.toMap(),
        });
      }
    } else {
      await _storage.addToSyncQueue('evening_${shutdown.routineDate}', {
        'table': 'evening_shutdowns',
        'action': 'upsert',
        'owner_id': _ownerKey,
        'data': shutdown.toMap(),
      });
    }
    _notifyChanged();
  }
}
