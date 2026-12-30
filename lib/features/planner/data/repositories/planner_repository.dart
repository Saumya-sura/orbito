import 'dart:async';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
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

  Future<void> _pushTaskToCloudOrQueue(
    TaskItem task,
    Map<String, dynamic> map,
  ) async {
    if (_supabase.isInitialized &&
        _supabase.isAuthenticated &&
        _supabase.currentUser != null) {
      try {
        final payload = Map<String, dynamic>.from(map);
        payload['user_id'] = _supabase.currentUser!.id;
        await SupabaseService.upsertWithOptionalColumnFallback(
          _supabase.client!,
          'tasks',
          payload,
        );
        return;
      } catch (_) {}
    }
    await _storage.addToSyncQueue('task_${task.id}', {
      'table': 'tasks',
      'action': 'upsert',
      'owner_id': _ownerKey,
      'data': map,
    });
  }

  Future<void> saveTask(TaskItem task, {bool waitForCloud = false}) async {
    final map = Map<String, dynamic>.from(task.toMap());
    map['updated_at'] = DateTime.now().toIso8601String();
    await _storage.saveTask(task.id, map);

    if (waitForCloud ||
        !_supabase.isInitialized ||
        !_supabase.isAuthenticated ||
        _supabase.currentUser == null) {
      await _pushTaskToCloudOrQueue(task, map);
    } else {
      unawaited(_pushTaskToCloudOrQueue(task, map));
    }
    _notifyChanged();
  }

  /// Persists multiple reordered/updated tasks locally first and notifies once so
  /// drag-and-drop & auto-schedule remain zero-jank even on slow networks.
  Future<void> saveTasksBatch(List<TaskItem> tasks) async {
    if (tasks.isEmpty) return;
    final nowIso = DateTime.now().toIso8601String();
    final cloudWrites = <Future<void>>[];

    for (final task in tasks) {
      final map = Map<String, dynamic>.from(task.toMap());
      map['updated_at'] = nowIso;
      await _storage.saveTask(task.id, map);

      if (!_supabase.isInitialized ||
          !_supabase.isAuthenticated ||
          _supabase.currentUser == null) {
        await _pushTaskToCloudOrQueue(task, map);
      } else {
        cloudWrites.add(_pushTaskToCloudOrQueue(task, map));
      }
    }

    if (cloudWrites.isNotEmpty) {
      unawaited(Future.wait(cloudWrites));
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

  // --- Recurring Tasks & Rollover ---
  String? getTaskRecurrence(String taskId) => _storage.getTaskRecurrence(taskId);

  Future<void> setTaskRecurrence(String taskId, String? rule) =>
      _storage.setTaskRecurrence(taskId, rule);

  /// Computes next scheduled date string (`yyyy-MM-dd`) for `'daily'`, `'weekdays'`, `'weekly'`, or `'monthly'`.
  static String computeNextRecurrenceDate(String currentDateStr, String rule) {
    final base = DateTime.tryParse(currentDateStr) ?? DateTime.now();
    DateTime next;
    switch (rule.toLowerCase()) {
      case 'weekdays':
        next = base.add(const Duration(days: 1));
        while (next.weekday == DateTime.saturday || next.weekday == DateTime.sunday) {
          next = next.add(const Duration(days: 1));
        }
        break;
      case 'weekly':
        next = base.add(const Duration(days: 7));
        break;
      case 'monthly':
        final nextMonth = base.month == 12 ? 1 : base.month + 1;
        final nextYear = base.month == 12 ? base.year + 1 : base.year;
        final maxDay = DateTime(nextYear, nextMonth + 1, 0).day;
        next = DateTime(nextYear, nextMonth, base.day.clamp(1, maxDay));
        break;
      case 'daily':
      default:
        next = base.add(const Duration(days: 1));
        break;
    }
    return DateFormat('yyyy-MM-dd').format(next);
  }

  /// Spawns the next recurring occurrence when a recurring task is completed.
  Future<TaskItem?> scheduleNextRecurrenceIfNeeded(TaskItem completedTask) async {
    final rule = getTaskRecurrence(completedTask.id);
    if (rule == null || rule.isEmpty) return null;

    final nextDate = computeNextRecurrenceDate(completedTask.plannedDate, rule);
    final existingOnNext = getTasksForDate(nextDate);
    final duplicate = existingOnNext.any(
      (t) => t.title.trim().toLowerCase() == completedTask.title.trim().toLowerCase(),
    );
    if (duplicate) return null;

    final nextTask = TaskItem(
      id: const Uuid().v4(),
      title: completedTask.title,
      description: completedTask.description,
      priority: completedTask.priority,
      status: TaskStatus.notStarted,
      plannedDate: nextDate,
      dueTime: completedTask.dueTime,
      estimatedDurationMinutes: completedTask.estimatedDurationMinutes,
      category: completedTask.category,
      isTopPriority: false,
      urlLink: completedTask.urlLink,
      subtasks: completedTask.subtasks
          .map((s) => s.copyWith(isCompleted: false))
          .toList(),
      connectedGoalId: completedTask.connectedGoalId,
      connectedNoteIds: completedTask.connectedNoteIds,
      createdAt: DateTime.now(),
    );
    await saveTask(nextTask);
    await setTaskRecurrence(nextTask.id, rule);
    return nextTask;
  }

  // --- Someday / Waiting For Parking Lot ---
  static const String somedaySentinelDate = '2099-12-31';

  List<TaskItem> getSomedayTasks() {
    return _storage
        .getTasksForDate(somedaySentinelDate)
        .map((m) => TaskItem.fromMap(m))
        .toList();
  }

  Future<void> moveTaskToSomeday(TaskItem task) async {
    await saveTask(
      task.copyWith(
        plannedDate: somedaySentinelDate,
        isTopPriority: false,
      ),
    );
  }

  Future<void> pullTaskFromSomeday(TaskItem task, String targetDateStr) async {
    await saveTask(
      task.copyWith(
        plannedDate: targetDateStr,
      ),
    );
  }

  // --- Day & Week Blueprints ---
  static const List<Map<String, dynamic>> _builtInBlueprints = [
    {
      'id': 'builtin_deep_craft',
      'name': 'Deep Craft Focus Day',
      'is_builtin': true,
      'items': [
        {'title': '2h Uninterrupted Deep Build', 'priority': 'high', 'due_time': 'morning', 'duration': 90, 'category': 'Career'},
        {'title': 'Code / Spec Review & PRs', 'priority': 'medium', 'due_time': 'afternoon', 'duration': 45, 'category': 'Career'},
        {'title': 'Async Inbox & Team Sync', 'priority': 'low', 'due_time': 'evening', 'duration': 30, 'category': 'Personal'},
      ],
    },
    {
      'id': 'builtin_weekly_reset',
      'name': 'Sunday Weekly Reset',
      'is_builtin': true,
      'items': [
        {'title': 'Clear Inbox & Review Yesterday', 'priority': 'medium', 'due_time': 'morning', 'duration': 30, 'category': 'Personal'},
        {'title': 'Update Weekly Goals & Milestones', 'priority': 'high', 'due_time': 'afternoon', 'duration': 45, 'category': 'Personal Growth'},
        {'title': 'Prep Monday Top 3 Priorities', 'priority': 'high', 'due_time': 'evening', 'duration': 20, 'category': 'Personal'},
      ],
    },
  ];

  List<Map<String, dynamic>> getDayBlueprints() {
    final custom = _storage.getDayBlueprints();
    return [..._builtInBlueprints, ...custom];
  }

  Future<void> saveBlueprintFromTasks(String name, List<TaskItem> tasks) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty || tasks.isEmpty) return;
    final bp = {
      'id': const Uuid().v4(),
      'name': cleanName,
      'is_builtin': false,
      'items': tasks
          .map((t) => {
                'title': t.title,
                'priority': t.priority.name,
                'due_time': t.dueTime,
                'duration': t.estimatedDurationMinutes,
                'category': t.category,
              })
          .toList(),
    };
    await _storage.saveDayBlueprint(bp);
  }

  Future<void> deleteBlueprint(String id) => _storage.deleteDayBlueprint(id);

  Future<List<TaskItem>> applyBlueprintToDate(String blueprintId, String targetDateStr) async {
    final bp = getDayBlueprints().where((b) => b['id']?.toString() == blueprintId).firstOrNull;
    if (bp == null) return const [];
    final rawItems = bp['items'];
    if (rawItems is! List) return const [];
    final created = <TaskItem>[];
    for (final raw in rawItems) {
      if (raw is! Map) continue;
      final t = TaskItem(
        id: const Uuid().v4(),
        title: raw['title']?.toString() ?? 'Blueprint Task',
        priority: Priority.fromString(raw['priority']?.toString()),
        status: TaskStatus.notStarted,
        plannedDate: targetDateStr,
        dueTime: raw['due_time']?.toString(),
        estimatedDurationMinutes: (raw['duration'] as num?)?.toInt() ?? 30,
        category: raw['category']?.toString() ?? 'Personal',
        createdAt: DateTime.now(),
      );
      await saveTask(t);
      created.add(t);
    }
    return created;
  }
}
