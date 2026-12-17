import 'dart:convert';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../di/service_locator.dart';
import '../storage/local_storage_service.dart';
import '../sync/sync_manager.dart';
import 'app_preferences_controller.dart';
import '../../features/vault/data/services/vault_platform_service.dart';

/// #6 Full Offline JSON + Markdown Notes Backup & Restore utility.
class BackupService {
  static final DateFormat _fileStamp = DateFormat('yyyyMMdd_HHmm');

  static Map<String, dynamic> buildJsonSnapshot(LocalStorageService storage) {
    final prefsSnapshot = <String, dynamic>{
      'display_name': AppPreferencesController().displayName,
      'visual_theme': AppPreferencesController().visualTheme.name,
      'theme_mode': AppPreferencesController().themeMode.name,
      'ui_density': AppPreferencesController().uiDensity,
      'daily_focus_quota_mins': AppPreferencesController().dailyFocusQuotaMinutes,
      'weekly_focus_quota_mins': AppPreferencesController().weeklyFocusQuotaMinutes,
      'vacation_mode_enabled': AppPreferencesController().vacationModeEnabled,
      'vacation_start_date': AppPreferencesController().vacationStartDate,
      'vacation_end_date': AppPreferencesController().vacationEndDate,
      'weekday_capacity_hours': AppPreferencesController().weekdayCapacityHours,
      'weekend_capacity_hours': AppPreferencesController().weekendCapacityHours,
      'weekend_recharge_mode': AppPreferencesController().weekendRechargeMode,
      'goal_habit_links_v1': storage.getPreference('goal_habit_links_v1'),
    };

    return {
      'schema': 'orbito_full_backup_v1',
      'exported_at': DateTime.now().toIso8601String(),
      'counts': {
        'habits': storage.getAllHabits().length,
        'completions': storage.getAllCompletions().length,
        'tasks': storage.getAllTasks().length,
        'goals': storage.getAllGoals().length,
        'notes': storage.getAllNotes().length,
        'folders': storage.getAllFolders().length,
        'focus_sessions': storage.getAllFocusSessions().length,
        'routines': storage.getAllRoutineRecords().length,
      },
      'data': {
        'habits': storage.getAllHabits(),
        'habit_completions': storage.getAllCompletions(),
        'tasks': storage.getAllTasks(),
        'goals': storage.getAllGoals(),
        'notes': storage.getAllNotes(),
        'folders': storage.getAllFolders(),
        'focus_sessions': storage.getAllFocusSessions(),
        'routines': storage.getAllRoutineRecords(),
        'preferences': prefsSnapshot,
      },
    };
  }

  static String buildMarkdownArchive(LocalStorageService storage) {
    final notes = storage.getAllNotes()
      ..sort(
        (a, b) => (b['updated_at']?.toString() ?? '')
            .compareTo(a['updated_at']?.toString() ?? ''),
      );
    final foldersById = {
      for (final f in storage.getAllFolders())
        (f['id']?.toString() ?? ''): f['name']?.toString() ?? 'Folder',
    };

    final buf = StringBuffer()
      ..writeln('# Orbito Second Brain Markdown Archive')
      ..writeln('Exported: ${DateFormat('MMM d, yyyy • HH:mm').format(DateTime.now())}')
      ..writeln('Total Notes: ${notes.length}')
      ..writeln();

    for (final n in notes) {
      if (n['is_deleted'] == true) continue;
      final title = n['title']?.toString() ?? 'Untitled Note';
      final tags = (n['tags'] as List?)?.join(', ') ?? '';
      final folder = foldersById[n['folder_id']?.toString() ?? ''] ?? 'Root';
      final content = n['content']?.toString() ?? '';
      buf
        ..writeln('---')
        ..writeln('## $title')
        ..writeln('Folder: $folder${tags.isNotEmpty ? ' | Tags: $tags' : ''}')
        ..writeln()
        ..writeln(content)
        ..writeln();
    }
    return buf.toString();
  }

  static Future<bool> exportFullJsonFile() async {
    if (!sl.isRegistered<LocalStorageService>()) return false;
    final payload = const JsonEncoder.withIndent('  ')
        .convert(buildJsonSnapshot(sl<LocalStorageService>()));
    final bytes = Uint8List.fromList(utf8.encode(payload));
    final fileName = 'orbito_backup_${_fileStamp.format(DateTime.now())}.json';
    return openOrDownloadPlatformDocument(
      bytes: bytes,
      fileName: fileName,
      mimeType: 'application/json',
      forceDownload: true,
    );
  }

  static Future<bool> exportMarkdownArchiveFile() async {
    if (!sl.isRegistered<LocalStorageService>()) return false;
    final md = buildMarkdownArchive(sl<LocalStorageService>());
    final bytes = Uint8List.fromList(utf8.encode(md));
    final fileName = 'orbito_notes_${_fileStamp.format(DateTime.now())}.md';
    return openOrDownloadPlatformDocument(
      bytes: bytes,
      fileName: fileName,
      mimeType: 'text/markdown',
      forceDownload: true,
    );
  }

  static Future<({bool success, String message, int restoredCount})>
      restoreFromJsonBytes(
    Uint8List bytes,
    LocalStorageService storage,
  ) async {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map) {
        return (
          success: false,
          message: 'Invalid backup file structure.',
          restoredCount: 0,
        );
      }
      final rawData = decoded['data'];
      if (rawData is! Map) {
        return (
          success: false,
          message: 'Missing backup data payload.',
          restoredCount: 0,
        );
      }

      int restored = 0;

      List<Map<String, dynamic>> extractList(String key) {
        final raw = rawData[key];
        if (raw is! List) return const [];
        return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }

      for (final f in extractList('folders')) {
        final id = f['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          await storage.saveFolder(id, f);
          restored++;
        }
      }
      for (final h in extractList('habits')) {
        final id = h['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          await storage.saveHabit(id, h);
          restored++;
        }
      }
      for (final c in extractList('habit_completions')) {
        final hId = c['habit_id']?.toString() ?? '';
        final d = c['completion_date']?.toString() ?? '';
        if (hId.isNotEmpty && d.isNotEmpty) {
          await storage.saveCompletion(hId, d, c);
          restored++;
        }
      }
      for (final t in extractList('tasks')) {
        final id = t['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          await storage.saveTask(id, t);
          restored++;
        }
      }
      for (final g in extractList('goals')) {
        final id = g['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          await storage.saveGoal(id, g);
          restored++;
        }
      }
      for (final n in extractList('notes')) {
        final id = n['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          await storage.saveNote(id, n);
          restored++;
        }
      }
      for (final s in extractList('focus_sessions')) {
        final id = s['id']?.toString() ?? const Uuid().v4();
        await storage.saveFocusSession(id, s);
        restored++;
      }
      for (final r in extractList('routines')) {
        final d = r['routine_date']?.toString() ?? '';
        final id = r['id']?.toString() ?? '';
        if (d.isNotEmpty) {
          if (id.startsWith('morning_') || r.containsKey('priorities_json')) {
            await storage.saveMorningStartup(d, r);
          } else {
            await storage.saveEveningShutdown(d, r);
          }
          restored++;
        }
      }

      final prefsMap = rawData['preferences'];
      if (prefsMap is Map) {
        if (prefsMap['goal_habit_links_v1'] is Map) {
          await storage.setPreference(
            'goal_habit_links_v1',
            Map<String, dynamic>.from(prefsMap['goal_habit_links_v1'] as Map),
          );
        }
        await AppPreferencesController()
            .applyRemotePreferences(Map<String, dynamic>.from(prefsMap));
      }

      if (sl.isRegistered<SyncManager>()) {
        sl<SyncManager>().notifyDataChanged(refreshWidgets: true);
      }

      return (
        success: true,
        message: 'Restored $restored items cleanly from backup.',
        restoredCount: restored,
      );
    } catch (e) {
      return (
        success: false,
        message: 'Restore failed: $e',
        restoredCount: 0,
      );
    }
  }
}
