import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../shared/models/common_enums.dart';
import '../network/supabase_service.dart';
import '../services/app_preferences_controller.dart';
import '../services/home_widget_service.dart';
import '../storage/local_storage_service.dart';

typedef CloudTableFetcher = Future<List<Map<String, dynamic>>> Function(
  String table,
  String userId,
);
typedef CloudUpsertHandler = Future<void> Function(
  String table,
  Map<String, dynamic> data,
);
typedef CloudDeleteHandler = Future<void> Function(
  String table,
  String id,
);
typedef CloudCompositeDeleteHandler = Future<void> Function(
  String habitId,
  String completionDate,
);

/// #B Represents an offline concurrent edit conflict detected during sync.
class SyncConflictRecord {
  final String id;
  final String table; // 'tasks' or 'notes'
  final String entityId;
  final String title;
  final Map<String, dynamic> localData;
  final Map<String, dynamic> remoteData;
  final DateTime detectedAt;

  const SyncConflictRecord({
    required this.id,
    required this.table,
    required this.entityId,
    required this.title,
    required this.localData,
    required this.remoteData,
    required this.detectedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'table': table,
        'entity_id': entityId,
        'title': title,
        'local_data': localData,
        'remote_data': remoteData,
        'detected_at': detectedAt.toIso8601String(),
      };

  factory SyncConflictRecord.fromMap(Map<String, dynamic> map) {
    return SyncConflictRecord(
      id: map['id']?.toString() ?? '',
      table: map['table']?.toString() ?? 'notes',
      entityId: map['entity_id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Untitled Item',
      localData: map['local_data'] is Map
          ? Map<String, dynamic>.from(map['local_data'] as Map)
          : const {},
      remoteData: map['remote_data'] is Map
          ? Map<String, dynamic>.from(map['remote_data'] as Map)
          : const {},
      detectedAt:
          DateTime.tryParse(map['detected_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

/// Summary of the most recent synchronization run
class SyncSummary {
  final bool success;
  final int pushedCount;
  final int pulledCount;
  final List<String> warnings;
  final String? error;
  final DateTime timestamp;

  const SyncSummary({
    required this.success,
    required this.pushedCount,
    required this.pulledCount,
    this.warnings = const [],
    this.error,
    required this.timestamp,
  });

  String describe() {
    if (!success) {
      return error ?? 'Sync paused or failed.';
    }
    final base = 'Synced: pushed $pushedCount, pulled $pulledCount';
    if (warnings.isEmpty) return base;
    return '$base (${warnings.length} table notice${warnings.length == 1 ? '' : 's'})';
  }
}

/// Offline-first, strict multi-account isolated Supabase Sync + Realtime Manager
class SyncManager {
  final LocalStorageService _storage;
  final SupabaseService _supabase;

  // Optional test/override hooks for deterministic unit verification
  final CloudTableFetcher? _tableFetcher;
  final CloudUpsertHandler? _tableUpserter;
  final CloudDeleteHandler? _tableDeleter;
  final CloudCompositeDeleteHandler? _completionDeleter;
  final String? Function()? _userIdResolver;

  /// Increments whenever local or remote cloud data changes so live views auto-reload.
  final ValueNotifier<int> dataRevision = ValueNotifier<int>(0);

  SyncStatus _status = SyncStatus.offline;
  SyncSummary? _lastSummary;
  bool _isSyncInFlight = false;
  RealtimeChannel? _realtimeChannel;
  String? _subscribedUserId;

  SyncManager({
    required LocalStorageService storage,
    required SupabaseService supabase,
    CloudTableFetcher? tableFetcher,
    CloudUpsertHandler? tableUpserter,
    CloudDeleteHandler? tableDeleter,
    CloudCompositeDeleteHandler? completionDeleter,
    String? Function()? userIdResolver,
  })  : _storage = storage,
        _supabase = supabase,
        _tableFetcher = tableFetcher,
        _tableUpserter = tableUpserter,
        _tableDeleter = tableDeleter,
        _completionDeleter = completionDeleter,
        _userIdResolver = userIdResolver {
    _status = _supabase.isInitialized ? SyncStatus.synced : SyncStatus.offline;
  }

  static const String conflictsPrefKey = 'sync_conflicts_v1';

  SyncStatus get status => _status;
  int get pendingQueueCount => _storage.getSyncQueue().length;
  SyncSummary? get lastSummary => _lastSummary;
  int get lastPushedCount => _lastSummary?.pushedCount ?? 0;
  int get lastPulledCount => _lastSummary?.pulledCount ?? 0;
  bool get isRealtimeActive => _realtimeChannel != null && _subscribedUserId != null;

  List<SyncConflictRecord> getPendingConflicts() {
    final raw = _storage.getPreference(conflictsPrefKey);
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((m) => SyncConflictRecord.fromMap(Map<String, dynamic>.from(m)))
        .where((c) => c.id.isNotEmpty)
        .toList();
  }

  Future<void> _recordConflict(SyncConflictRecord conflict) async {
    final list = getPendingConflicts()
        .where((c) => !(c.table == conflict.table && c.entityId == conflict.entityId))
        .toList()
      ..add(conflict);
    await _storage.setPreference(
      conflictsPrefKey,
      list.map((c) => c.toMap()).toList(),
    );
  }

  Future<void> resolveConflict(
    SyncConflictRecord conflict, {
    required bool keepLocal,
    bool saveBothIfNote = false,
  }) async {
    final userId = _userIdResolver?.call() ?? _supabase.currentUser?.id;
    final ownerKey = (userId == null || userId.isEmpty) ? 'guest' : userId;

    if (saveBothIfNote && conflict.table == 'notes') {
      final copyId = '${conflict.entityId}_copy_${DateTime.now().millisecondsSinceEpoch}';
      final remoteCopy = Map<String, dynamic>.from(conflict.remoteData)
        ..['id'] = copyId
        ..['title'] = '${conflict.title} (Cloud Copy)'
        ..['updated_at'] = DateTime.now().toIso8601String();
      await _storage.saveNote(conflict.entityId, conflict.localData);
      await _storage.saveNote(copyId, remoteCopy);
      await _storage.addToSyncQueue('note_${conflict.entityId}', {
        'table': 'notes',
        'action': 'upsert',
        'owner_id': ownerKey,
        'data': conflict.localData,
      });
      await _storage.addToSyncQueue('note_$copyId', {
        'table': 'notes',
        'action': 'upsert',
        'owner_id': ownerKey,
        'data': remoteCopy,
      });
    } else if (keepLocal) {
      final bumped = Map<String, dynamic>.from(conflict.localData)
        ..['updated_at'] = DateTime.now().toIso8601String();
      if (conflict.table == 'tasks') {
        await _storage.saveTask(conflict.entityId, bumped);
        await _storage.addToSyncQueue('task_${conflict.entityId}', {
          'table': 'tasks',
          'action': 'upsert',
          'owner_id': ownerKey,
          'data': bumped,
        });
      } else {
        await _storage.saveNote(conflict.entityId, bumped);
        await _storage.addToSyncQueue('note_${conflict.entityId}', {
          'table': 'notes',
          'action': 'upsert',
          'owner_id': ownerKey,
          'data': bumped,
        });
      }
    } else {
      if (conflict.table == 'tasks') {
        await _storage.saveTask(conflict.entityId, conflict.remoteData);
      } else {
        await _storage.saveNote(conflict.entityId, conflict.remoteData);
      }
    }

    final remaining = getPendingConflicts()
        .where((c) => c.id != conflict.id)
        .map((c) => c.toMap())
        .toList();
    await _storage.setPreference(conflictsPrefKey, remaining);
    notifyDataChanged(refreshWidgets: true);
    await synchronize();
  }

  bool get _hasInjectedTransport => _tableFetcher != null;

  void notifyDataChanged({bool refreshWidgets = false}) {
    dataRevision.value++;
    if (refreshWidgets) {
      try {
        HomeWidgetService.syncAllWidgets();
      } catch (_) {}
    }
  }

  /// Ensures Account 1 and Account 2 can NEVER leak local Hive data or queue items to each other.
  Future<void> ensureAccountIsolation(String? userId) async {
    final prevOwner =
        _storage.getPreference('active_owner_id', defaultValue: 'local_guest')?.toString() ??
        'local_guest';
    final hadAuth = _storage.getPreference('had_authenticated_user', defaultValue: false) == true;

    if (userId == null || userId.isEmpty) {
      await stopRealtimeSync();
      if (prevOwner != 'local_guest') {
        await _storage.clearAllUserData();
        await AppPreferencesController().resetProfileForSignOut();
        await _storage.setPreference('active_owner_id', 'local_guest');
        notifyDataChanged();
      }
      return;
    }

    if (prevOwner != userId && (prevOwner != 'local_guest' || hadAuth)) {
      await stopRealtimeSync();
      await _storage.clearAllUserData();
      await AppPreferencesController().resetProfileForSignOut();
      notifyDataChanged();
    }

    await _storage.setPreference('active_owner_id', userId);
    await _storage.setPreference('had_authenticated_user', true);
  }

  /// Safely flushes outbound items for current user, closes Realtime, signs out, and wipes local cache.
  Future<void> signOutCleanly() async {
    if (_supabase.isAuthenticated) {
      await synchronize();
    }
    await stopRealtimeSync();
    await _supabase.signOut();
    await _storage.clearAllUserData();
    await AppPreferencesController().resetProfileForSignOut();
    await _storage.setPreference('active_owner_id', 'local_guest');
    _status = SyncStatus.offline;
    notifyDataChanged(refreshWidgets: true);
  }

  /// Subscribes to instant Postgres Realtime changes strictly filtered to the signed-in `user_id`.
  Future<void> startRealtimeSync() async {
    if (!_supabase.isInitialized || !_supabase.isAuthenticated) return;
    final client = _supabase.client;
    final userId = _supabase.currentUser?.id;
    if (client == null || userId == null || userId.isEmpty) return;

    if (_realtimeChannel != null && _subscribedUserId == userId) return;
    await stopRealtimeSync();

    _subscribedUserId = userId;
    final channel = client.channel('orbito_sync_$userId');

    void listenTable(String table, {String filterColumn = 'user_id'}) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: filterColumn,
          value: userId,
        ),
        callback: (payload) => _handleRealtimeEvent(userId, table, payload),
      );
    }

    listenTable('profiles', filterColumn: 'id');
    listenTable('user_preferences');
    listenTable('habits');
    listenTable('habit_completions');
    listenTable('tasks');
    listenTable('goals');
    listenTable('folders');
    listenTable('notes');
    listenTable('morning_startups');
    listenTable('evening_shutdowns');
    listenTable('focus_sessions');
    listenTable('ai_analysis_reports');
    listenTable('vault_files');

    channel.subscribe();
    _realtimeChannel = channel;
    debugPrint('SyncManager: Realtime channel subscribed for user $userId');
  }

  Future<void> stopRealtimeSync() async {
    final existing = _realtimeChannel;
    _realtimeChannel = null;
    _subscribedUserId = null;
    if (existing != null) {
      try {
        await existing.unsubscribe();
      } catch (_) {}
    }
  }

  Future<void> _handleRealtimeEvent(
    String expectedUserId,
    String table,
    PostgresChangePayload payload,
  ) async {
    // Reject stale events if account switched in-flight
    if (_supabase.currentUser?.id != expectedUserId) return;

    try {
      final event = payload.eventType;
      final newRow = Map<String, dynamic>.from(payload.newRecord);
      final oldRow = Map<String, dynamic>.from(payload.oldRecord);

      if (event == PostgresChangeEvent.delete) {
        final delId = oldRow['id']?.toString();
        switch (table) {
          case 'habits':
            if (delId != null) await _storage.deleteHabit(delId);
            break;
          case 'habit_completions':
            final hId = oldRow['habit_id']?.toString();
            final dateStr = _normalizeDateOnly(oldRow['completion_date']?.toString() ?? '');
            if (hId != null && dateStr.isNotEmpty) {
              await _storage.removeCompletion(hId, dateStr);
            } else if (delId != null) {
              await _storage.deleteCompletionById(delId);
            }
            break;
          case 'tasks':
            if (delId != null) await _storage.deleteTask(delId);
            break;
          case 'goals':
            if (delId != null) await _storage.deleteGoal(delId);
            break;
          case 'folders':
            if (delId != null) await _storage.deleteFolder(delId);
            break;
          case 'notes':
            if (delId != null) await _storage.purgeNote(delId);
            break;
          case 'morning_startups':
          case 'evening_shutdowns':
            if (delId != null) await _storage.deleteRoutineById(delId);
            break;
          case 'focus_sessions':
            if (delId != null) await _storage.deleteFocusSession(delId);
            break;
          case 'ai_analysis_reports':
            if (delId != null) await _storage.deleteAiReport(delId);
            break;
          case 'vault_files':
            if (delId != null) await _storage.deleteVaultFile(delId);
            break;
        }
        notifyDataChanged(refreshWidgets: true);
        return;
      }

      // INSERT / UPDATE
      if (newRow.isEmpty) return;
      final rowOwner = (table == 'profiles' ? newRow['id'] : newRow['user_id'])?.toString();
      if (rowOwner != null && rowOwner != expectedUserId) return;

      switch (table) {
        case 'profiles':
          final name = newRow['display_name']?.toString();
          if (name != null && name.trim().isNotEmpty) {
            await AppPreferencesController().setDisplayName(name, notifyCloud: false);
          }
          break;
        case 'user_preferences':
          await AppPreferencesController().applyRemotePreferences(newRow);
          break;
        case 'habits':
          final id = newRow['id']?.toString();
          if (id != null) {
            await _storage.saveHabit(id, _normalizeRow(newRow, dateFields: const ['start_date', 'end_date']));
          }
          break;
        case 'habit_completions':
          final hId = newRow['habit_id']?.toString() ?? '';
          final dateStr = _normalizeDateOnly(newRow['completion_date']?.toString() ?? '');
          if (hId.isNotEmpty && dateStr.isNotEmpty) {
            await _storage.saveCompletion(hId, dateStr, _normalizeRow(newRow, dateFields: const ['completion_date']));
          }
          break;
        case 'tasks':
          final id = newRow['id']?.toString();
          if (id != null) {
            await _storage.saveTask(id, _normalizeRow(newRow, dateFields: const ['planned_date']));
          }
          break;
        case 'goals':
          final id = newRow['id']?.toString();
          if (id != null) {
            await _storage.saveGoal(id, _normalizeRow(newRow, dateFields: const ['target_date']));
          }
          break;
        case 'folders':
          final id = newRow['id']?.toString();
          if (id != null) {
            await _storage.saveFolder(id, newRow);
          }
          break;
        case 'notes':
          final id = newRow['id']?.toString();
          if (id != null) {
            await _storage.saveNote(id, newRow);
          }
          break;
        case 'morning_startups':
          final dateStr = _normalizeDateOnly(newRow['routine_date']?.toString() ?? '');
          if (dateStr.isNotEmpty) {
            await _storage.saveMorningStartup(dateStr, _normalizeRow(newRow, dateFields: const ['routine_date']));
          }
          break;
        case 'evening_shutdowns':
          final dateStr = _normalizeDateOnly(newRow['routine_date']?.toString() ?? '');
          if (dateStr.isNotEmpty) {
            await _storage.saveEveningShutdown(dateStr, _normalizeRow(newRow, dateFields: const ['routine_date']));
          }
          break;
        case 'focus_sessions':
          final id = newRow['id']?.toString();
          if (id != null) {
            await _storage.saveFocusSession(id, _normalizeRow(newRow, dateFields: const ['session_date']));
          }
          break;
        case 'ai_analysis_reports':
          final id = newRow['id']?.toString();
          if (id != null) {
            await _storage.saveAiReport(id, _normalizeRow(newRow, dateFields: const ['period_start', 'period_end']));
          }
          break;
        case 'vault_files':
          final id = newRow['id']?.toString();
          if (id != null) {
            await _storage.saveVaultFile(id, newRow);
          }
          break;
      }
      notifyDataChanged(refreshWidgets: true);
    } catch (e) {
      debugPrint('SyncManager: Realtime merge error ($table): $e');
    }
  }

  /// Pushes user profile & preferences immediately when authenticated
  Future<void> pushPreferencesToCloud() async {
    if (!_supabase.isInitialized || !_supabase.isAuthenticated || _supabase.currentUser == null) {
      return;
    }
    final userId = _supabase.currentUser!.id;
    final prefs = AppPreferencesController();
    try {
      await _supabase.client!.from('profiles').upsert({
        'id': userId,
        'email': _supabase.currentUser?.email,
        'display_name': prefs.displayName,
        'updated_at': DateTime.now().toIso8601String(),
      });
      await SupabaseService.upsertWithOptionalColumnFallback(
        _supabase.client!,
        'user_preferences',
        prefs.toRemoteUserPreferencesMap(userId),
      );
    } catch (e) {
      debugPrint('SyncManager: Preferences cloud push skipped: $e');
    }
  }

  Future<bool> synchronize({bool reconcileDeletes = true}) async {
    final userId = _userIdResolver?.call() ?? _supabase.currentUser?.id;
    if (!_hasInjectedTransport && (!_supabase.isInitialized || !_supabase.isAuthenticated)) {
      _status = SyncStatus.offline;
      _lastSummary = SyncSummary(
        success: false,
        pushedCount: 0,
        pulledCount: 0,
        error: 'Offline or unauthenticated',
        timestamp: DateTime.now(),
      );
      return false;
    }
    if (userId == null || userId.isEmpty) {
      _status = SyncStatus.offline;
      return false;
    }
    if (_isSyncInFlight) return true;

    _isSyncInFlight = true;
    _status = SyncStatus.syncing;
    debugPrint('SyncManager: Starting isolated sync for user $userId...');

    int pushed = 0;
    int pulled = 0;
    final warnings = <String>[];
    final pendingEntityKeys = <String>{};

    try {
      if (!_hasInjectedTransport) {
        await ensureAccountIsolation(userId);
      }

      // 1. Snapshot offline-queued tasks/notes before flushing so true two-device conflicts are caught (#B)
      final entries = _storage.getSyncQueueEntries();
      final offlineConcurrentLocal = <String, Map<String, dynamic>>{};
      for (final item in entries.values) {
        final tbl = item['table']?.toString() ?? '';
        if ((tbl == 'tasks' || tbl == 'notes') && item['action'] == 'upsert') {
          final data = item['data'];
          if (data is Map) {
            final id = data['id']?.toString() ?? '';
            if (id.isNotEmpty) {
              offlineConcurrentLocal['$tbl:$id'] = Map<String, dynamic>.from(data);
            }
          }
        }
      }
      final prePushLastSynced = DateTime.tryParse(
        _storage.getPreference('last_synced_at')?.toString() ?? '',
      )?.toUtc();
      final orderedEntries = entries.entries.toList()
        ..sort((a, b) => _syncQueuePriority(a.value).compareTo(_syncQueuePriority(b.value)));
      for (final entry in orderedEntries) {
        final queueKey = entry.key;
        final item = entry.value;
        final itemOwner = item['owner_id']?.toString();
        if (itemOwner != null && itemOwner != 'guest' && itemOwner != userId) {
          // Foreign account entry — discard cleanly so zero cross-account contamination happens
          await _storage.removeFromSyncQueue(queueKey);
          continue;
        }

        final table = item['table']?.toString() ?? '';
        final action = item['action']?.toString() ?? '';

        try {
          if (action == 'upsert') {
            final data = Map<String, dynamic>.from(item['data'] as Map);
            data['user_id'] = userId;
            await _upsertRemote(table, data);
          } else if (action == 'delete') {
            final id = item['id'].toString();
            await _deleteRemote(table, id);
          } else if (action == 'delete_composite') {
            final habitId = item['habit_id'].toString();
            final dateStr = _normalizeDateOnly(item['completion_date'].toString());
            await _deleteRemoteCompletion(habitId, dateStr);
          }

          await _storage.removeFromSyncQueue(queueKey);
          pushed++;
        } catch (e) {
          warnings.add('Push $table ($action): $e');
          final entityKey = _pendingEntityKey(table, item);
          if (entityKey != null) {
            pendingEntityKeys.add(entityKey);
          }
          debugPrint('SyncManager: Failed pushing queue key "$queueKey": $e');
        }
      }

      // 2. Pull remote cloud rows and conflict-merge with local Hive stores
      Future<List<Map<String, dynamic>>> fetchTable(String table, {String filterColumn = 'user_id'}) async {
        if (_tableFetcher != null) {
          return await _tableFetcher(table, userId);
        }
        final rows = await _supabase.client!
            .from(table)
            .select()
            .eq(filterColumn, userId);
        return (rows as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }

      // Profile & User Preferences sync (non-injected transport or available tables)
      if (!_hasInjectedTransport) {
        try {
          final profiles = await fetchTable('profiles', filterColumn: 'id');
          if (profiles.isNotEmpty) {
            final remoteName = profiles.first['display_name']?.toString();
            if (remoteName != null && remoteName.trim().isNotEmpty) {
              await AppPreferencesController().setDisplayName(remoteName, notifyCloud: false);
            }
          }
        } catch (_) {}

        try {
          final prefsRows = await fetchTable('user_preferences');
          if (prefsRows.isNotEmpty) {
            await AppPreferencesController().applyRemotePreferences(prefsRows.first);
          }
        } catch (_) {}
      }

      pulled += await _pullIdTable(
        table: 'habits',
        fetch: () => fetchTable('habits'),
        localAll: () => _storage.getAllHabits(),
        saveLocal: _storage.saveHabit,
        deleteLocal: _storage.deleteHabit,
        dateFields: const ['start_date', 'end_date'],
        pendingKeys: pendingEntityKeys,
        reconcileDeletes: reconcileDeletes,
        warnings: warnings,
      );

      pulled += await _pullHabitCompletions(
        fetch: () => fetchTable('habit_completions'),
        pendingKeys: pendingEntityKeys,
        reconcileDeletes: reconcileDeletes,
        warnings: warnings,
      );

      pulled += await _pullIdTable(
        table: 'tasks',
        fetch: () => fetchTable('tasks'),
        localAll: () => _storage.getAllTasks(),
        saveLocal: _storage.saveTask,
        deleteLocal: _storage.deleteTask,
        dateFields: const ['planned_date'],
        pendingKeys: pendingEntityKeys,
        offlineConcurrentLocal: offlineConcurrentLocal,
        prePushLastSynced: prePushLastSynced,
        reconcileDeletes: reconcileDeletes,
        warnings: warnings,
      );

      pulled += await _pullIdTable(
        table: 'goals',
        fetch: () => fetchTable('goals'),
        localAll: () => _storage.getAllGoals(),
        saveLocal: _storage.saveGoal,
        deleteLocal: _storage.deleteGoal,
        dateFields: const ['target_date'],
        pendingKeys: pendingEntityKeys,
        reconcileDeletes: reconcileDeletes,
        warnings: warnings,
      );

      pulled += await _pullIdTable(
        table: 'folders',
        fetch: () => fetchTable('folders'),
        localAll: () => _storage.getAllFolders(),
        saveLocal: _storage.saveFolder,
        deleteLocal: _storage.deleteFolder,
        timestampFields: const ['created_at'],
        pendingKeys: pendingEntityKeys,
        reconcileDeletes: reconcileDeletes,
        warnings: warnings,
      );

      pulled += await _pullIdTable(
        table: 'notes',
        fetch: () => fetchTable('notes'),
        localAll: () => _storage.getAllNotes(),
        saveLocal: _storage.saveNote,
        deleteLocal: _storage.purgeNote,
        pendingKeys: pendingEntityKeys,
        offlineConcurrentLocal: offlineConcurrentLocal,
        prePushLastSynced: prePushLastSynced,
        reconcileDeletes: reconcileDeletes,
        warnings: warnings,
      );

      pulled += await _pullRoutineTable(
        table: 'morning_startups',
        fetch: () => fetchTable('morning_startups'),
        getLocal: _storage.getMorningStartup,
        saveLocal: _storage.saveMorningStartup,
        pendingKeys: pendingEntityKeys,
        warnings: warnings,
      );

      pulled += await _pullRoutineTable(
        table: 'evening_shutdowns',
        fetch: () => fetchTable('evening_shutdowns'),
        getLocal: _storage.getEveningShutdown,
        saveLocal: _storage.saveEveningShutdown,
        pendingKeys: pendingEntityKeys,
        warnings: warnings,
      );

      pulled += await _pullIdTable(
        table: 'focus_sessions',
        fetch: () => fetchTable('focus_sessions'),
        localAll: () => _storage.getAllFocusSessions(),
        saveLocal: _storage.saveFocusSession,
        deleteLocal: _storage.deleteFocusSession,
        dateFields: const ['session_date'],
        timestampFields: const ['completed_at', 'started_at'],
        pendingKeys: pendingEntityKeys,
        reconcileDeletes: reconcileDeletes,
        warnings: warnings,
      );

      pulled += await _pullIdTable(
        table: 'ai_analysis_reports',
        fetch: () => fetchTable('ai_analysis_reports'),
        localAll: () => _storage.getAllAiReports(),
        saveLocal: _storage.saveAiReport,
        deleteLocal: _storage.deleteAiReport,
        dateFields: const ['period_start', 'period_end'],
        timestampFields: const ['created_at'],
        pendingKeys: pendingEntityKeys,
        reconcileDeletes: reconcileDeletes,
        warnings: warnings,
      );

      // Sync File Vault metadata safely (isolate missing-table notice when remote schema is older)
      final vaultWarnings = <String>[];
      pulled += await _pullIdTable(
        table: 'vault_files',
        fetch: () => fetchTable('vault_files'),
        localAll: () => _storage.getAllVaultFiles(),
        saveLocal: _storage.saveVaultFile,
        deleteLocal: _storage.deleteVaultFile,
        timestampFields: const ['updated_at', 'created_at'],
        pendingKeys: pendingEntityKeys,
        reconcileDeletes: reconcileDeletes,
        warnings: vaultWarnings,
      );

      await _storage.setPreference('last_synced_at', DateTime.now().toIso8601String());

      if (!_hasInjectedTransport) {
        await startRealtimeSync();
      }

      notifyDataChanged(refreshWidgets: pulled > 0 || pushed > 0);

      _status = SyncStatus.synced;
      _lastSummary = SyncSummary(
        success: true,
        pushedCount: pushed,
        pulledCount: pulled,
        warnings: warnings,
        timestamp: DateTime.now(),
      );
      debugPrint('SyncManager: ${_lastSummary!.describe()}');
      return true;
    } catch (e) {
      debugPrint('SyncManager: Sync failed: $e');
      _status = SyncStatus.error;
      _lastSummary = SyncSummary(
        success: false,
        pushedCount: pushed,
        pulledCount: pulled,
        warnings: warnings,
        error: e.toString(),
        timestamp: DateTime.now(),
      );
      return false;
    } finally {
      _isSyncInFlight = false;
    }
  }

  Future<void> _upsertRemote(String table, Map<String, dynamic> data) async {
    if (_tableUpserter != null) {
      await _tableUpserter(table, data);
      return;
    }
    final client = _supabase.client!;
    switch (table) {
      case 'habit_completions':
        await client.from(table).upsert(
              data,
              onConflict: 'habit_id,completion_date,user_id',
            );
        break;
      case 'morning_startups':
      case 'evening_shutdowns':
        await client.from(table).upsert(
              data,
              onConflict: 'routine_date,user_id',
            );
        break;
      default:
        await SupabaseService.upsertWithOptionalColumnFallback(client, table, data);
        break;
    }
  }

  Future<void> _deleteRemote(String table, String id) async {
    if (_tableDeleter != null) {
      await _tableDeleter(table, id);
      return;
    }
    await _supabase.client!.from(table).delete().eq('id', id);
  }

  Future<void> _deleteRemoteCompletion(String habitId, String dateStr) async {
    if (_completionDeleter != null) {
      await _completionDeleter(habitId, dateStr);
      return;
    }
    await _supabase.client!
        .from('habit_completions')
        .delete()
        .eq('habit_id', habitId)
        .eq('completion_date', dateStr);
  }

  Future<int> _pullIdTable({
    required String table,
    required Future<List<Map<String, dynamic>>> Function() fetch,
    required List<Map<String, dynamic>> Function() localAll,
    required Future<void> Function(String id, Map<String, dynamic> data) saveLocal,
    Future<void> Function(String id)? deleteLocal,
    List<String> dateFields = const [],
    List<String> timestampFields = const ['updated_at', 'completed_at', 'created_at'],
    required Set<String> pendingKeys,
    Map<String, Map<String, dynamic>> offlineConcurrentLocal = const {},
    DateTime? prePushLastSynced,
    required bool reconcileDeletes,
    required List<String> warnings,
  }) async {
    try {
      final remoteRows = await fetch();
      final localById = <String, Map<String, dynamic>>{};
      for (final row in localAll()) {
        final id = row['id']?.toString();
        if (id != null && id.isNotEmpty) {
          localById[id] = row;
        }
      }

      final remoteIds = <String>{};
      int merged = 0;
      for (final raw in remoteRows) {
        final id = raw['id']?.toString();
        if (id == null || id.isEmpty) continue;
        remoteIds.add(id);
        if (pendingKeys.contains('$table:$id')) continue;

        final normalized = _normalizeRow(raw, dateFields: dateFields);
        final local = localById[id];

        // Detect concurrent offline conflict for tasks/notes (#B)
        final concurrentPrePush = offlineConcurrentLocal['$table:$id'];
        if (concurrentPrePush != null && prePushLastSynced != null) {
          final remoteTs = _extractTimestamp(normalized, timestampFields);
          final localContent = table == 'notes'
              ? '${concurrentPrePush['title']}|${concurrentPrePush['content']}'
              : '${concurrentPrePush['title']}|${concurrentPrePush['status']}';
          final remoteContent = table == 'notes'
              ? '${normalized['title']}|${normalized['content']}'
              : '${normalized['title']}|${normalized['status']}';
          if (remoteTs != null &&
              remoteTs.isAfter(prePushLastSynced) &&
              localContent != remoteContent) {
            await _recordConflict(
              SyncConflictRecord(
                id: '${table}_$id',
                table: table,
                entityId: id,
                title: normalized['title']?.toString() ?? 'Item',
                localData: concurrentPrePush,
                remoteData: normalized,
                detectedAt: DateTime.now(),
              ),
            );
          }
        }

        if (shouldPreferRemote(local, normalized, timestampFields: timestampFields)) {
          final optCols = SupabaseService.optionalColumnsByTable[table];
          if (optCols != null && local != null) {
            for (final col in optCols) {
              if (normalized[col] == null && local[col] != null) {
                normalized[col] = local[col];
              }
            }
          }
          await saveLocal(id, normalized);
          merged++;
        }
      }

      // Reconcile items deleted on another device if previously synced cleanly
      final hasSyncedOnce = _storage.getPreference('synced_once_$table', defaultValue: false) == true;
      if (reconcileDeletes && hasSyncedOnce && deleteLocal != null) {
        for (final localId in localById.keys) {
          if (!remoteIds.contains(localId) && !pendingKeys.contains('$table:$localId')) {
            await deleteLocal(localId);
          }
        }
      }
      await _storage.setPreference('synced_once_$table', true);

      return merged;
    } catch (e) {
      warnings.add('$table: $e');
      debugPrint('SyncManager: Skipping pull for $table: $e');
      return 0;
    }
  }

  Future<int> _pullHabitCompletions({
    required Future<List<Map<String, dynamic>>> Function() fetch,
    required Set<String> pendingKeys,
    required bool reconcileDeletes,
    required List<String> warnings,
  }) async {
    try {
      final remoteRows = await fetch();
      final localByComposite = <String, Map<String, dynamic>>{};
      for (final row in _storage.getAllCompletions()) {
        final hId = row['habit_id']?.toString() ?? '';
        final date = _normalizeDateOnly(row['completion_date']?.toString() ?? '');
        if (hId.isNotEmpty && date.isNotEmpty) {
          localByComposite['${hId}_$date'] = row;
        }
      }

      final remoteComposites = <String>{};
      int merged = 0;
      for (final raw in remoteRows) {
        final habitId = raw['habit_id']?.toString() ?? '';
        final dateStr = _normalizeDateOnly(raw['completion_date']?.toString() ?? '');
        if (habitId.isEmpty || dateStr.isEmpty) continue;
        final composite = '${habitId}_$dateStr';
        remoteComposites.add(composite);
        if (pendingKeys.contains('habit_completions:$composite')) continue;

        final normalized = _normalizeRow(raw, dateFields: const ['completion_date']);
        final local = localByComposite[composite];
        if (shouldPreferRemote(
          local,
          normalized,
          timestampFields: const ['completed_at'],
        )) {
          await _storage.saveCompletion(habitId, dateStr, normalized);
          merged++;
        }
      }

      final hasSyncedOnce = _storage.getPreference('synced_once_habit_completions', defaultValue: false) == true;
      if (reconcileDeletes && hasSyncedOnce) {
        for (final entry in localByComposite.entries) {
          if (!remoteComposites.contains(entry.key) &&
              !pendingKeys.contains('habit_completions:${entry.key}')) {
            final hId = entry.value['habit_id']?.toString() ?? '';
            final dStr = _normalizeDateOnly(entry.value['completion_date']?.toString() ?? '');
            if (hId.isNotEmpty && dStr.isNotEmpty) {
              await _storage.removeCompletion(hId, dStr);
            }
          }
        }
      }
      await _storage.setPreference('synced_once_habit_completions', true);

      return merged;
    } catch (e) {
      warnings.add('habit_completions: $e');
      debugPrint('SyncManager: Skipping pull for habit_completions: $e');
      return 0;
    }
  }

  Future<int> _pullRoutineTable({
    required String table,
    required Future<List<Map<String, dynamic>>> Function() fetch,
    required Map<String, dynamic>? Function(String date) getLocal,
    required Future<void> Function(String date, Map<String, dynamic> data) saveLocal,
    required Set<String> pendingKeys,
    required List<String> warnings,
  }) async {
    try {
      final remoteRows = await fetch();
      int merged = 0;
      for (final raw in remoteRows) {
        final dateStr = _normalizeDateOnly(raw['routine_date']?.toString() ?? '');
        if (dateStr.isEmpty) continue;
        if (pendingKeys.contains('$table:$dateStr')) continue;

        final normalized = _normalizeRow(raw, dateFields: const ['routine_date']);
        final local = getLocal(dateStr);
        if (shouldPreferRemote(
          local,
          normalized,
          timestampFields: const ['completed_at'],
        )) {
          await saveLocal(dateStr, normalized);
          merged++;
        }
      }
      return merged;
    } catch (e) {
      warnings.add('$table: $e');
      debugPrint('SyncManager: Skipping pull for $table: $e');
      return 0;
    }
  }

  /// Determines whether a remote record should overwrite a local record
  @visibleForTesting
  static bool shouldPreferRemote(
    Map<String, dynamic>? local,
    Map<String, dynamic> remote, {
    List<String> timestampFields = const ['updated_at', 'completed_at', 'created_at'],
  }) {
    if (local == null) return true;
    final localTs = _extractTimestamp(local, timestampFields);
    final remoteTs = _extractTimestamp(remote, timestampFields);

    if (localTs == null && remoteTs != null) return true;
    if (localTs == null && remoteTs == null) return false;
    if (remoteTs == null) return false;
    return remoteTs.isAfter(localTs!);
  }

  static DateTime? _extractTimestamp(
    Map<String, dynamic> row,
    List<String> fields,
  ) {
    for (final field in fields) {
      final raw = row[field];
      if (raw != null) {
        final parsed = DateTime.tryParse(raw.toString());
        if (parsed != null) return parsed.toUtc();
      }
    }
    return null;
  }

  static Map<String, dynamic> _normalizeRow(
    Map<String, dynamic> raw, {
    List<String> dateFields = const [],
  }) {
    final copy = Map<String, dynamic>.from(raw);
    for (final field in dateFields) {
      final val = copy[field];
      if (val != null) {
        copy[field] = _normalizeDateOnly(val.toString());
      }
    }
    return copy;
  }

  static String _normalizeDateOnly(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split('T').first.split(' ').first;
  }

  static int _syncQueuePriority(Map<String, dynamic> item) {
    final action = item['action']?.toString() ?? '';
    final table = item['table']?.toString() ?? '';
    if (action == 'upsert') {
      return switch (table) {
        'habits' => 0,
        'goals' => 1,
        'folders' => 2,
        'tasks' => 3,
        'notes' => 4,
        'habit_completions' => 5,
        _ => 6,
      };
    }
    return table == 'habit_completions' ? 6 : 7;
  }

  static String? _pendingEntityKey(String table, Map<String, dynamic> item) {
    if (table == 'habit_completions') {
      final data = item['data'];
      final habitId = item['habit_id']?.toString() ??
          (data is Map ? data['habit_id']?.toString() : null);
      final rawDate = item['completion_date']?.toString() ??
          (data is Map ? data['completion_date']?.toString() : null);
      if (habitId != null && rawDate != null) {
        return 'habit_completions:${habitId}_${_normalizeDateOnly(rawDate)}';
      }
      return null;
    }
    if (table == 'morning_startups' || table == 'evening_shutdowns') {
      final data = item['data'];
      final dateStr = data is Map ? data['routine_date']?.toString() : null;
      if (dateStr != null) return '$table:${_normalizeDateOnly(dateStr)}';
      return null;
    }
    final data = item['data'];
    final id = item['id']?.toString() ?? (data is Map ? data['id']?.toString() : null);
    return id != null ? '$table:$id' : null;
  }
}
