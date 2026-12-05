import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../domain/models/habit.dart';
import '../../domain/models/habit_completion.dart';

class HabitRepository {
  final LocalStorageService _storage;
  final SupabaseService _supabase;

  HabitRepository({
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

  // --- Habit CRUD ---
  List<Habit> getHabits() {
    return _storage.getAllHabits().map((m) => Habit.fromMap(m)).toList();
  }

  Future<void> saveHabit(Habit habit) async {
    final map = Map<String, dynamic>.from(habit.toMap());
    await _storage.saveHabit(habit.id, map);

    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
      try {
        map['user_id'] = _supabase.currentUser!.id;
        await _supabase.client!.from('habits').upsert(map);
      } catch (_) {
        await _storage.addToSyncQueue('habit_${habit.id}', {
          'table': 'habits',
          'action': 'upsert',
          'owner_id': _ownerKey,
          'data': habit.toMap(),
        });
      }
    } else {
      await _storage.addToSyncQueue('habit_${habit.id}', {
        'table': 'habits',
        'action': 'upsert',
        'owner_id': _ownerKey,
        'data': habit.toMap(),
      });
    }
    _notifyChanged();
  }

  Future<void> deleteHabit(String habitId) async {
    await _storage.deleteHabit(habitId);

    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client!.from('habits').delete().eq('id', habitId);
      } catch (_) {
        await _storage.addToSyncQueue('habit_del_$habitId', {
          'table': 'habits',
          'action': 'delete',
          'owner_id': _ownerKey,
          'id': habitId,
        });
      }
    } else {
      await _storage.addToSyncQueue('habit_del_$habitId', {
        'table': 'habits',
        'action': 'delete',
        'owner_id': _ownerKey,
        'id': habitId,
      });
    }
    _notifyChanged();
  }

  // --- Completions (Per-Date Isolation) ---
  List<HabitCompletion> getCompletionsForHabit(String habitId) {
    return _storage
        .getCompletionsForHabit(habitId)
        .map((m) => HabitCompletion.fromMap(m))
        .toList();
  }

  List<HabitCompletion> getCompletionsForDate(String dateStr) {
    return _storage
        .getCompletionsForDate(dateStr)
        .map((m) => HabitCompletion.fromMap(m))
        .toList();
  }

  HabitCompletion? getCompletion(String habitId, String dateStr) {
    final raw = _storage.getCompletion(habitId, dateStr);
    return raw != null ? HabitCompletion.fromMap(raw) : null;
  }

  Future<void> toggleCompletion({
    required String habitId,
    required String dateStr,
    String? notes,
  }) async {
    final existing = getCompletion(habitId, dateStr);

    if (existing != null) {
      await _storage.removeCompletion(habitId, dateStr);

      if (_supabase.isInitialized && _supabase.isAuthenticated) {
        try {
          await _supabase.client!
              .from('habit_completions')
              .delete()
              .eq('habit_id', habitId)
              .eq('completion_date', dateStr);
        } catch (_) {
          await _storage.addToSyncQueue('comp_del_${habitId}_$dateStr', {
            'table': 'habit_completions',
            'action': 'delete_composite',
            'owner_id': _ownerKey,
            'habit_id': habitId,
            'completion_date': dateStr,
          });
        }
      } else {
        await _storage.addToSyncQueue('comp_del_${habitId}_$dateStr', {
          'table': 'habit_completions',
          'action': 'delete_composite',
          'owner_id': _ownerKey,
          'habit_id': habitId,
          'completion_date': dateStr,
        });
      }
    } else {
      final completion = HabitCompletion(
        id: const Uuid().v4(),
        habitId: habitId,
        completionDate: dateStr,
        status: 'completed',
        notes: notes,
        completedAt: DateTime.now(),
      );

      final map = Map<String, dynamic>.from(completion.toMap());
      await _storage.saveCompletion(habitId, dateStr, map);

      if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
        try {
          map['user_id'] = _supabase.currentUser!.id;
          await _supabase.client!.from('habit_completions').upsert(
                map,
                onConflict: 'habit_id,completion_date,user_id',
              );
        } catch (_) {
          await _storage.addToSyncQueue('comp_ups_${habitId}_$dateStr', {
            'table': 'habit_completions',
            'action': 'upsert',
            'owner_id': _ownerKey,
            'data': completion.toMap(),
          });
        }
      } else {
        await _storage.addToSyncQueue('comp_ups_${habitId}_$dateStr', {
          'table': 'habit_completions',
          'action': 'upsert',
          'owner_id': _ownerKey,
          'data': completion.toMap(),
        });
      }
    }
    _notifyChanged();
  }
}
