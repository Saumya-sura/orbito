import 'dart:async';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../knowledge_base/data/repositories/note_repository.dart';
import '../../../knowledge_base/domain/models/note.dart';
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

  Future<void> _pushHabitToCloudOrQueue(
    Habit habit,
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
          'habits',
          payload,
        );
        return;
      } catch (_) {}
    }
    await _storage.addToSyncQueue('habit_${habit.id}', {
      'table': 'habits',
      'action': 'upsert',
      'owner_id': _ownerKey,
      'data': map,
    });
  }

  Future<void> saveHabit(Habit habit, {bool waitForCloud = false}) async {
    final map = Map<String, dynamic>.from(habit.toMap());
    await _storage.saveHabit(habit.id, map);

    if (waitForCloud ||
        !_supabase.isInitialized ||
        !_supabase.isAuthenticated ||
        _supabase.currentUser == null) {
      await _pushHabitToCloudOrQueue(habit, map);
    } else {
      unawaited(_pushHabitToCloudOrQueue(habit, map));
    }
    _notifyChanged();
  }

  /// Persists multiple reordered/updated habits locally first with a single UI notification
  /// and parallel background cloud sync so drag-and-drop feels instantaneous.
  Future<void> saveHabitsBatch(List<Habit> habits) async {
    if (habits.isEmpty) return;
    final cloudWrites = <Future<void>>[];

    for (final habit in habits) {
      final map = Map<String, dynamic>.from(habit.toMap());
      await _storage.saveHabit(habit.id, map);
      if (!_supabase.isInitialized ||
          !_supabase.isAuthenticated ||
          _supabase.currentUser == null) {
        await _pushHabitToCloudOrQueue(habit, map);
      } else {
        cloudWrites.add(_pushHabitToCloudOrQueue(habit, map));
      }
    }

    if (cloudWrites.isNotEmpty) {
      unawaited(Future.wait(cloudWrites));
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

  Future<bool> toggleCompletion({
    required String habitId,
    required String dateStr,
    String? notes,
  }) async {
    final existing = getCompletion(habitId, dateStr);
    bool completedNow = false;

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
      completedNow = true;
      await _upsertCompletion(
        HabitCompletion(
          id: const Uuid().v4(),
          habitId: habitId,
          completionDate: dateStr,
          status: 'completed',
          notes: notes,
          completedAt: DateTime.now(),
        ),
      );
    }
    _notifyChanged();
    return completedNow;
  }

  /// Applies a Streak Freeze Shield for [dateStr] using `status: 'frozen'`.
  Future<void> freezeDay({
    required String habitId,
    required String dateStr,
    String? reason,
  }) async {
    final completion = HabitCompletion(
      id: const Uuid().v4(),
      habitId: habitId,
      completionDate: dateStr,
      status: 'frozen',
      completedValue: 0,
      notes: reason ?? 'Streak Shield active',
      completedAt: DateTime.now(),
    );
    await _upsertCompletion(completion);
    _notifyChanged();
  }

  /// Logs a habit completion with a 1-line Micro-Journal and mirrors it into a linked KB Habit Log note.
  Future<void> logMicroJournal({
    required Habit habit,
    required String dateStr,
    required String entry,
  }) async {
    final clean = entry.trim();
    final existing = getCompletion(habit.id, dateStr);
    final completion = HabitCompletion(
      id: existing?.id ?? const Uuid().v4(),
      habitId: habit.id,
      completionDate: dateStr,
      status: 'completed',
      completedValue: 1,
      notes: clean.isEmpty ? null : clean,
      completedAt: DateTime.now(),
    );
    await _upsertCompletion(completion);

    if (clean.isNotEmpty && sl.isRegistered<NoteRepository>()) {
      final noteRepo = sl<NoteRepository>();
      final logTitle = 'Habit Log: ${habit.title}';
      final existingNote = noteRepo
          .getAllNotes()
          .where((n) => n.connectedHabitIds.contains(habit.id) || n.title == logTitle)
          .firstOrNull;
      final bullet = '- **[$dateStr]** $clean';
      if (existingNote != null) {
        final nextContent = existingNote.content.trim().isEmpty
            ? bullet
            : '${existingNote.content.trimRight()}\n$bullet';
        await noteRepo.saveNote(
          existingNote.copyWith(
            content: nextContent,
            connectedHabitIds: {...existingNote.connectedHabitIds, habit.id}.toList(),
            updatedAt: DateTime.now(),
          ),
        );
      } else {
        await noteRepo.saveNote(
          Note(
            id: const Uuid().v4(),
            title: logTitle,
            content: '> [!TIP] Habit Micro-Journal\n> Daily check-in reflections for ${habit.title}.\n\n$bullet',
            noteType: NoteType.journal,
            tags: const ['habit-log'],
            connectedHabitIds: [habit.id],
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
      }
    }
    _notifyChanged();
  }

  Future<void> _upsertCompletion(HabitCompletion completion) async {
    final map = Map<String, dynamic>.from(completion.toMap());
    await _storage.saveCompletion(completion.habitId, completion.completionDate, map);

    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
      try {
        map['user_id'] = _supabase.currentUser!.id;
        await _supabase.client!.from('habit_completions').upsert(
              map,
              onConflict: 'habit_id,completion_date,user_id',
            );
      } catch (_) {
        await _storage.addToSyncQueue('comp_ups_${completion.habitId}_${completion.completionDate}', {
          'table': 'habit_completions',
          'action': 'upsert',
          'owner_id': _ownerKey,
          'data': completion.toMap(),
        });
      }
    } else {
      await _storage.addToSyncQueue('comp_ups_${completion.habitId}_${completion.completionDate}', {
        'table': 'habit_completions',
        'action': 'upsert',
        'owner_id': _ownerKey,
        'data': completion.toMap(),
      });
    }
  }
}
