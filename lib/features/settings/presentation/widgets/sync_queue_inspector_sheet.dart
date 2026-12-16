import 'package:flutter/material.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';

/// Interactive Offline Sync Queue Inspector & Conflict Guard drawer under Settings -> Cloud Sync.
class SyncQueueInspectorSheet extends StatefulWidget {
  const SyncQueueInspectorSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SyncQueueInspectorSheet(),
    );
  }

  @override
  State<SyncQueueInspectorSheet> createState() => _SyncQueueInspectorSheetState();
}

class _SyncQueueInspectorSheetState extends State<SyncQueueInspectorSheet> {
  final LocalStorageService _storage = sl<LocalStorageService>();
  final AppPreferencesController _prefs = AppPreferencesController();
  bool _flushing = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final entries = _storage.getSyncQueueEntries();
    final counts = {
      'Tasks': _storage.getAllTasks().length,
      'Notes': _storage.getAllNotes().length,
      'Folders': _storage.getAllFolders().length,
      'Habits': _storage.getAllHabits().length,
      'Goals': _storage.getAllGoals().length,
      'Focus': _storage.getAllFocusSessions().length,
    };

    return Container(
      margin: const EdgeInsets.only(top: 64),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.storage_rounded, size: 19, color: primaryColor),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Offline Sync Queue & Conflict Guard',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'LOCAL CACHE HEALTH',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Colors.grey),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: counts.entries
                    .map(
                      (e) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${e.key}: ${e.value}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 14),
              const Text(
                'CONFLICT RESOLUTION GUARD',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Colors.grey),
              ),
              const SizedBox(height: 6),
              AnimatedBuilder(
                animation: _prefs,
                builder: (_, _) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Last Write Wins', style: TextStyle(fontSize: 11)),
                      selected: _prefs.syncConflictStrategy == 'last_write_wins',
                      onSelected: (_) => _prefs.setSyncConflictStrategy('last_write_wins'),
                    ),
                    ChoiceChip(
                      label: const Text('Keep Local First', style: TextStyle(fontSize: 11)),
                      selected: _prefs.syncConflictStrategy == 'keep_local',
                      onSelected: (_) => _prefs.setSyncConflictStrategy('keep_local'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'PENDING OFFLINE QUEUE (${entries.length})',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                  if (entries.isNotEmpty)
                    TextButton.icon(
                      onPressed: _flushing
                          ? null
                          : () async {
                              setState(() => _flushing = true);
                              if (sl.isRegistered<SyncManager>()) {
                                await sl<SyncManager>().synchronize();
                              }
                              if (mounted) setState(() => _flushing = false);
                            },
                      icon: const Icon(Icons.sync, size: 14),
                      label: Text(
                        _flushing ? 'Syncing...' : 'Flush Now',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (entries.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'All local changes are flushed cleanly — 0 pending offline queue entries.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                )
              else
                ...entries.entries.take(20).map((entry) {
                  final map = entry.value;
                  final table = map['table']?.toString() ?? 'unknown';
                  final action = map['action']?.toString() ?? 'upsert';
                  final isDelete = action.contains('delete');
                  return Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        isDelete ? Icons.delete_outline_rounded : Icons.cloud_upload_outlined,
                        size: 18,
                        color: isDelete ? Colors.redAccent : primaryColor,
                      ),
                      title: Text(
                        '$table • $action',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        entry.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        tooltip: 'Discard Queued Item',
                        onPressed: () async {
                          await _storage.removeFromSyncQueue(entry.key);
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
