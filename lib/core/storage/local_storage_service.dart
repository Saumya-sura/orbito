import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

class LocalStorageService {
  static const String habitsBoxName = 'orbito_habits';
  static const String completionsBoxName = 'orbito_completions';
  static const String tasksBoxName = 'orbito_tasks';
  static const String goalsBoxName = 'orbito_goals';
  static const String notesBoxName = 'orbito_notes';
  static const String foldersBoxName = 'orbito_folders';
  static const String routinesBoxName = 'orbito_routines';
  static const String aiReportsBoxName = 'orbito_ai_reports';
  static const String focusSessionsBoxName = 'orbito_focus_sessions';
  static const String syncQueueBoxName = 'orbito_sync_queue';
  static const String preferencesBoxName = 'orbito_preferences';
  static const String vaultFilesBoxName = 'orbito_vault_files';
  static const String vaultBlobsBoxName = 'orbito_vault_blobs';

  late Box<Map> _habitsBox;
  late Box<Map> _completionsBox;
  late Box<Map> _tasksBox;
  late Box<Map> _goalsBox;
  late Box<Map> _notesBox;
  late Box<Map> _foldersBox;
  late Box<Map> _routinesBox;
  late Box<Map> _aiReportsBox;
  late Box<Map> _focusSessionsBox;
  late Box<Map> _syncQueueBox;
  late Box _preferencesBox;
  late Box<Map> _vaultFilesBox;
  late Box<String> _vaultBlobsBox;

  final Map<String, ({Future<void> future, Zone zone})> _writeLocks = {};

  /// Serializes write operations per Hive box so rapid/concurrent IndexedDB
  /// `readwrite` transactions on Web cannot overlap or leak unhandled errors.
  Future<void> _serializedWrite(
    String boxName,
    Future<void> Function() action,
  ) {
    final currentZone = Zone.current;
    final existing = _writeLocks[boxName];
    final prev = (existing != null && identical(existing.zone, currentZone))
        ? existing.future
        : Future<void>.value();
    final next = prev.catchError((_) {}).then((_) => action()).catchError((Object e) {
      debugPrint('LocalStorageService write warning [$boxName]: $e');
    });
    _writeLocks[boxName] = (future: next, zone: currentZone);
    return next;
  }

  /// Recursively converts Hive's `_Map<dynamic, dynamic>` and dynamic lists into
  /// clean `Map<String, dynamic>` / plain lists, returning `null` if malformed.
  static Map<String, dynamic>? _safeMap(dynamic raw) {
    if (raw is! Map) return null;
    final out = <String, dynamic>{};
    raw.forEach((key, value) {
      final k = key?.toString();
      if (k == null) return;
      if (value is Map) {
        out[k] = _safeMap(value) ?? <String, dynamic>{};
      } else if (value is List) {
        out[k] = value
            .map((item) => item is Map ? (_safeMap(item) ?? <String, dynamic>{}) : item)
            .toList();
      } else {
        out[k] = value;
      }
    });
    return out;
  }

  static List<Map<String, dynamic>> _readBoxMaps(
    Box<Map> box, {
    bool Function(Map<String, dynamic>)? where,
  }) {
    final results = <Map<String, dynamic>>[];
    for (final raw in box.values) {
      final map = _safeMap(raw);
      if (map == null || map.isEmpty) continue;
      if (where == null || where(map)) {
        results.add(map);
      }
    }
    return results;
  }

  static Map<String, dynamic>? _normalizeCompletionMap(dynamic raw) {
    final map = _safeMap(raw);
    if (map == null || map.isEmpty) return null;
    final habitId = map['habit_id']?.toString() ?? '';
    final dateStr = map['completion_date']?.toString() ?? '';
    if (habitId.isEmpty || dateStr.isEmpty) return null;
    final rawId = map['id']?.toString();
    if (rawId == null || rawId.isEmpty) {
      map['id'] = '${habitId}_$dateStr';
    }
    return map;
  }

  Future<void> init() async {
    await Hive.initFlutter();

    _habitsBox = await Hive.openBox<Map>(habitsBoxName);
    _completionsBox = await Hive.openBox<Map>(completionsBoxName);
    _tasksBox = await Hive.openBox<Map>(tasksBoxName);
    _goalsBox = await Hive.openBox<Map>(goalsBoxName);
    _notesBox = await Hive.openBox<Map>(notesBoxName);
    _foldersBox = await Hive.openBox<Map>(foldersBoxName);
    _routinesBox = await Hive.openBox<Map>(routinesBoxName);
    _aiReportsBox = await Hive.openBox<Map>(aiReportsBoxName);
    _focusSessionsBox = await Hive.openBox<Map>(focusSessionsBoxName);
    _syncQueueBox = await Hive.openBox<Map>(syncQueueBoxName);
    _preferencesBox = await Hive.openBox(preferencesBoxName);
    _vaultFilesBox = await Hive.openBox<Map>(vaultFilesBoxName);
    _vaultBlobsBox = await Hive.openBox<String>(vaultBlobsBoxName);

    // Self-heal legacy completion entries missing `id` so reload never crashes.
    final staleKeys = <dynamic, Map<String, dynamic>>{};
    for (final key in _completionsBox.keys) {
      final raw = _completionsBox.get(key);
      if (raw is Map && (raw['id'] == null || raw['id'].toString().isEmpty)) {
        final healed = _normalizeCompletionMap(raw);
        if (healed != null) {
          staleKeys[key] = healed;
        }
      }
    }
    if (staleKeys.isNotEmpty) {
      await _serializedWrite(completionsBoxName, () async {
        for (final entry in staleKeys.entries) {
          await _completionsBox.put(entry.key, entry.value);
        }
      });
    }

    debugPrint('LocalStorageService: All Hive boxes initialized successfully.');
  }

  /// Closes & re-opens Hive boxes so writes made by a background Android widget isolate appear in UI memory.
  Future<void> reloadFromDisk() async {
    try {
      await Future.wait([
        if (_habitsBox.isOpen) _habitsBox.close(),
        if (_completionsBox.isOpen) _completionsBox.close(),
        if (_tasksBox.isOpen) _tasksBox.close(),
        if (_goalsBox.isOpen) _goalsBox.close(),
        if (_notesBox.isOpen) _notesBox.close(),
        if (_foldersBox.isOpen) _foldersBox.close(),
        if (_routinesBox.isOpen) _routinesBox.close(),
        if (_aiReportsBox.isOpen) _aiReportsBox.close(),
        if (_focusSessionsBox.isOpen) _focusSessionsBox.close(),
        if (_syncQueueBox.isOpen) _syncQueueBox.close(),
        if (_preferencesBox.isOpen) _preferencesBox.close(),
        if (_vaultFilesBox.isOpen) _vaultFilesBox.close(),
        if (_vaultBlobsBox.isOpen) _vaultBlobsBox.close(),
      ]);
      _habitsBox = await Hive.openBox<Map>(habitsBoxName);
      _completionsBox = await Hive.openBox<Map>(completionsBoxName);
      _tasksBox = await Hive.openBox<Map>(tasksBoxName);
      _goalsBox = await Hive.openBox<Map>(goalsBoxName);
      _notesBox = await Hive.openBox<Map>(notesBoxName);
      _foldersBox = await Hive.openBox<Map>(foldersBoxName);
      _routinesBox = await Hive.openBox<Map>(routinesBoxName);
      _aiReportsBox = await Hive.openBox<Map>(aiReportsBoxName);
      _focusSessionsBox = await Hive.openBox<Map>(focusSessionsBoxName);
      _syncQueueBox = await Hive.openBox<Map>(syncQueueBoxName);
      _preferencesBox = await Hive.openBox(preferencesBoxName);
      _vaultFilesBox = await Hive.openBox<Map>(vaultFilesBoxName);
      _vaultBlobsBox = await Hive.openBox<String>(vaultBlobsBoxName);
    } catch (e) {
      debugPrint('LocalStorageService reloadFromDisk warning: $e');
    }
  }

  // --- Habits ---
  List<Map<String, dynamic>> getAllHabits() {
    return _readBoxMaps(_habitsBox);
  }

  Future<void> saveHabit(String id, Map<String, dynamic> data) {
    return _serializedWrite(
      habitsBoxName,
      () => _habitsBox.put(id, Map<String, dynamic>.from(data)),
    );
  }

  Future<void> deleteHabit(String id) {
    return _serializedWrite(habitsBoxName, () => _habitsBox.delete(id));
  }

  // --- Completions ---
  // Keyed by "$habitId_$dateString" e.g. "uuid_2026-11-28"
  String _completionKey(String habitId, String date) => '${habitId}_$date';

  Map<String, dynamic>? getCompletion(String habitId, String date) {
    return _normalizeCompletionMap(_completionsBox.get(_completionKey(habitId, date)));
  }

  List<Map<String, dynamic>> getAllCompletions() {
    final results = <Map<String, dynamic>>[];
    for (final raw in _completionsBox.values) {
      final normalized = _normalizeCompletionMap(raw);
      if (normalized != null) {
        results.add(normalized);
      }
    }
    return results;
  }

  List<Map<String, dynamic>> getCompletionsForHabit(String habitId) {
    return getAllCompletions()
        .where((e) => e['habit_id']?.toString() == habitId)
        .toList();
  }

  List<Map<String, dynamic>> getCompletionsForDate(String date) {
    return getAllCompletions()
        .where((e) => e['completion_date']?.toString() == date)
        .toList();
  }

  Future<void> saveCompletion(String habitId, String date, Map<String, dynamic> data) {
    final copy = Map<String, dynamic>.from(data);
    copy['habit_id'] ??= habitId;
    copy['completion_date'] ??= date;
    final rawId = copy['id']?.toString();
    if (rawId == null || rawId.isEmpty) {
      copy['id'] = _completionKey(habitId, date);
    }
    return _serializedWrite(
      completionsBoxName,
      () => _completionsBox.put(_completionKey(habitId, date), copy),
    );
  }

  Future<void> removeCompletion(String habitId, String date) {
    return _serializedWrite(
      completionsBoxName,
      () => _completionsBox.delete(_completionKey(habitId, date)),
    );
  }

  // --- Tasks ---
  List<Map<String, dynamic>> getAllTasks() {
    return _readBoxMaps(_tasksBox);
  }

  Map<String, dynamic>? getTask(String id) {
    return _safeMap(_tasksBox.get(id));
  }

  List<Map<String, dynamic>> getTasksForDate(String date) {
    return _readBoxMaps(_tasksBox, where: (e) => e['planned_date']?.toString() == date);
  }

  Future<void> saveTask(String id, Map<String, dynamic> data) {
    return _serializedWrite(
      tasksBoxName,
      () => _tasksBox.put(id, Map<String, dynamic>.from(data)),
    );
  }

  Future<void> deleteTask(String id) {
    return _serializedWrite(tasksBoxName, () => _tasksBox.delete(id));
  }

  // --- Goals ---
  List<Map<String, dynamic>> getAllGoals() {
    return _readBoxMaps(_goalsBox);
  }

  Future<void> saveGoal(String id, Map<String, dynamic> data) {
    return _serializedWrite(
      goalsBoxName,
      () => _goalsBox.put(id, Map<String, dynamic>.from(data)),
    );
  }

  Future<void> deleteGoal(String id) {
    return _serializedWrite(goalsBoxName, () => _goalsBox.delete(id));
  }

  // --- Notes ---
  List<Map<String, dynamic>> getAllNotes() {
    return _readBoxMaps(_notesBox, where: (e) => e['is_deleted'] != true);
  }

  Future<void> saveNote(String id, Map<String, dynamic> data) {
    return _serializedWrite(
      notesBoxName,
      () => _notesBox.put(id, Map<String, dynamic>.from(data)),
    );
  }

  Future<void> deleteNote(String id) {
    return _serializedWrite(notesBoxName, () async {
      final note = _safeMap(_notesBox.get(id));
      if (note != null) {
        note['is_deleted'] = true;
        await _notesBox.put(id, note);
      }
    });
  }

  Future<void> purgeNote(String id) {
    return _serializedWrite(notesBoxName, () => _notesBox.delete(id));
  }

  // --- Note Folders ---
  List<Map<String, dynamic>> getAllFolders() {
    return _readBoxMaps(_foldersBox);
  }

  Future<void> saveFolder(String id, Map<String, dynamic> data) {
    return _serializedWrite(
      foldersBoxName,
      () => _foldersBox.put(id, Map<String, dynamic>.from(data)),
    );
  }

  Future<void> deleteFolder(String id) {
    return _serializedWrite(foldersBoxName, () => _foldersBox.delete(id));
  }

  Future<void> deleteCompletionById(String id) {
    return _serializedWrite(completionsBoxName, () async {
      final keysToDelete = <dynamic>[];
      for (final k in _completionsBox.keys) {
        final raw = _completionsBox.get(k);
        if (raw is Map && raw['id']?.toString() == id) {
          keysToDelete.add(k);
        }
      }
      for (final k in keysToDelete) {
        await _completionsBox.delete(k);
      }
    });
  }

  Future<void> deleteRoutineById(String id) {
    return _serializedWrite(routinesBoxName, () async {
      final keysToDelete = <dynamic>[];
      for (final k in _routinesBox.keys) {
        final raw = _routinesBox.get(k);
        if (raw is Map && raw['id']?.toString() == id) {
          keysToDelete.add(k);
        }
      }
      for (final k in keysToDelete) {
        await _routinesBox.delete(k);
      }
    });
  }

  Future<void> deleteAiReport(String id) {
    return _serializedWrite(aiReportsBoxName, () => _aiReportsBox.delete(id));
  }

  // --- Routines (Morning / Evening) ---
  Map<String, dynamic>? getMorningStartup(String date) {
    return _safeMap(_routinesBox.get('morning_$date'));
  }

  Future<void> saveMorningStartup(String date, Map<String, dynamic> data) {
    return _serializedWrite(
      routinesBoxName,
      () => _routinesBox.put('morning_$date', Map<String, dynamic>.from(data)),
    );
  }

  Map<String, dynamic>? getEveningShutdown(String date) {
    return _safeMap(_routinesBox.get('evening_$date'));
  }

  Future<void> saveEveningShutdown(String date, Map<String, dynamic> data) {
    return _serializedWrite(
      routinesBoxName,
      () => _routinesBox.put('evening_$date', Map<String, dynamic>.from(data)),
    );
  }

  List<Map<String, dynamic>> getAllRoutineRecords() {
    return _readBoxMaps(_routinesBox);
  }

  // --- AI Reports ---
  List<Map<String, dynamic>> getAllAiReports() {
    return _readBoxMaps(_aiReportsBox);
  }

  Future<void> saveAiReport(String id, Map<String, dynamic> data) {
    return _serializedWrite(
      aiReportsBoxName,
      () => _aiReportsBox.put(id, Map<String, dynamic>.from(data)),
    );
  }

  // --- Focus Sessions ---
  List<Map<String, dynamic>> getAllFocusSessions() {
    return _readBoxMaps(_focusSessionsBox);
  }

  List<Map<String, dynamic>> getFocusSessionsForDate(String date) {
    return _readBoxMaps(
      _focusSessionsBox,
      where: (e) => e['session_date']?.toString() == date,
    );
  }

  Future<void> saveFocusSession(String id, Map<String, dynamic> data) {
    return _serializedWrite(
      focusSessionsBoxName,
      () => _focusSessionsBox.put(id, Map<String, dynamic>.from(data)),
    );
  }

  Future<void> deleteFocusSession(String id) {
    return _serializedWrite(focusSessionsBoxName, () => _focusSessionsBox.delete(id));
  }

  // --- Sync Queue ---
  List<Map<String, dynamic>> getSyncQueue() {
    return _readBoxMaps(_syncQueueBox);
  }

  Map<String, Map<String, dynamic>> getSyncQueueEntries() {
    final result = <String, Map<String, dynamic>>{};
    for (final key in _syncQueueBox.keys) {
      final map = _safeMap(_syncQueueBox.get(key));
      if (map != null && map.isNotEmpty) {
        result[key.toString()] = map;
      }
    }
    return result;
  }

  Future<void> addToSyncQueue(String id, Map<String, dynamic> item) {
    return _serializedWrite(
      syncQueueBoxName,
      () => _syncQueueBox.put(id, Map<String, dynamic>.from(item)),
    );
  }

  Future<void> removeFromSyncQueue(String id) {
    return _serializedWrite(syncQueueBoxName, () => _syncQueueBox.delete(id));
  }

  Future<void> clearSyncQueue() {
    return _serializedWrite(syncQueueBoxName, () => _syncQueueBox.clear());
  }

  // --- Preferences ---
  dynamic getPreference(String key, {dynamic defaultValue}) {
    return _preferencesBox.get(key, defaultValue: defaultValue);
  }

  Future<void> setPreference(String key, dynamic value) {
    return _serializedWrite(preferencesBoxName, () => _preferencesBox.put(key, value));
  }

  Future<void> removePreference(String key) {
    return _serializedWrite(preferencesBoxName, () => _preferencesBox.delete(key));
  }

  static const String _taskRecurrencePrefKey = 'task_recurrence_rules_v1';

  Map<String, String> getTaskRecurrenceRules() {
    final raw = getPreference(_taskRecurrencePrefKey);
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    return {};
  }

  String? getTaskRecurrence(String taskId) {
    final map = getTaskRecurrenceRules();
    return map[taskId];
  }

  Future<void> setTaskRecurrence(String taskId, String? rule) async {
    final map = getTaskRecurrenceRules();
    if (rule == null || rule.trim().isEmpty || rule == 'none') {
      map.remove(taskId);
    } else {
      map[taskId] = rule.trim().toLowerCase();
    }
    await setPreference(_taskRecurrencePrefKey, map);
  }

  static const String _dayBlueprintsPrefKey = 'planner_day_blueprints_v1';

  List<Map<String, dynamic>> getDayBlueprints() {
    final raw = getPreference(_dayBlueprintsPrefKey);
    if (raw is List) {
      return raw.map((e) => _safeMap(e)).whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  Future<void> saveDayBlueprint(Map<String, dynamic> blueprint) async {
    final list = getDayBlueprints();
    final id = blueprint['id']?.toString() ?? '';
    list.removeWhere((b) => b['id']?.toString() == id);
    list.add(Map<String, dynamic>.from(blueprint));
    await setPreference(_dayBlueprintsPrefKey, list);
  }

  Future<void> deleteDayBlueprint(String blueprintId) async {
    final list = getDayBlueprints();
    list.removeWhere((b) => b['id']?.toString() == blueprintId);
    await setPreference(_dayBlueprintsPrefKey, list);
  }

  // --- Secure Document & PDF Vault ---
  List<Map<String, dynamic>> getAllVaultFiles() {
    return _readBoxMaps(_vaultFilesBox);
  }

  Map<String, dynamic>? getVaultFileById(String id) {
    return _safeMap(_vaultFilesBox.get(id));
  }

  Future<void> saveVaultFile(String id, Map<String, dynamic> data) {
    return _serializedWrite(
      vaultFilesBoxName,
      () => _vaultFilesBox.put(id, Map<String, dynamic>.from(data)),
    );
  }

  Future<void> deleteVaultFile(String id) async {
    await _serializedWrite(vaultFilesBoxName, () => _vaultFilesBox.delete(id));
    await deleteVaultBlob(id);
  }

  String? getVaultBlobBase64(String fileId) {
    return _vaultBlobsBox.get(fileId);
  }

  Future<void> saveVaultBlobBase64(String fileId, String b64) {
    return _serializedWrite(
      vaultBlobsBoxName,
      () => _vaultBlobsBox.put(fileId, b64),
    );
  }

  Future<void> deleteVaultBlob(String fileId) {
    return _serializedWrite(vaultBlobsBoxName, () => _vaultBlobsBox.delete(fileId));
  }

  /// Clears all account-owned entities & pending queue for strict multi-account isolation
  Future<void> clearAllUserData() async {
    await Future.wait([
      _serializedWrite(habitsBoxName, () => _habitsBox.clear()),
      _serializedWrite(completionsBoxName, () => _completionsBox.clear()),
      _serializedWrite(tasksBoxName, () => _tasksBox.clear()),
      _serializedWrite(goalsBoxName, () => _goalsBox.clear()),
      _serializedWrite(notesBoxName, () => _notesBox.clear()),
      _serializedWrite(foldersBoxName, () => _foldersBox.clear()),
      _serializedWrite(routinesBoxName, () => _routinesBox.clear()),
      _serializedWrite(aiReportsBoxName, () => _aiReportsBox.clear()),
      _serializedWrite(focusSessionsBoxName, () => _focusSessionsBox.clear()),
      _serializedWrite(vaultFilesBoxName, () => _vaultFilesBox.clear()),
      _serializedWrite(vaultBlobsBoxName, () => _vaultBlobsBox.clear()),
      _serializedWrite(syncQueueBoxName, () => _syncQueueBox.clear()),
      _serializedWrite(preferencesBoxName, () async {
        await _preferencesBox.delete('last_synced_at');
        await _preferencesBox.delete('focus_active_timer');
        await _preferencesBox.delete('last_eod_digest_date');
      }),
    ]);
  }
}
