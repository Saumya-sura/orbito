import 'package:flutter/material.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';

/// #B Side-by-side Offline Multi-Device Conflict Diff Sheet.
class SyncConflictDiffSheet extends StatefulWidget {
  const SyncConflictDiffSheet({super.key});

  static Future<void> show(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const SyncConflictDiffSheet(),
    );
  }

  @override
  State<SyncConflictDiffSheet> createState() => _SyncConflictDiffSheetState();
}

class _SyncConflictDiffSheetState extends State<SyncConflictDiffSheet> {
  @override
  Widget build(BuildContext context) {
    final syncMgr = sl<SyncManager>();
    final conflicts = syncMgr.getPendingConflicts();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      title: Row(
        children: [
          const Icon(Icons.compare_arrows_rounded, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Offline Sync Conflicts (${conflicts.length})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: conflicts.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'No offline merge conflicts pending — all devices are in sync.',
                  style: TextStyle(color: Colors.grey),
                ),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: conflicts.map((c) {
                    final localBody = c.table == 'notes'
                        ? (c.localData['content']?.toString() ?? '')
                        : 'Status: ${c.localData['status']} • Slot: ${c.localData['due_time'] ?? 'anytime'}';
                    final remoteBody = c.table == 'notes'
                        ? (c.remoteData['content']?.toString() ?? '')
                        : 'Status: ${c.remoteData['status']} • Slot: ${c.remoteData['due_time'] ?? 'anytime'}';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? CalmColors.darkSurfaceInset
                            : CalmColors.lightSurfaceInset,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: primaryColor.withValues(alpha: 0.25)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${c.table == 'notes' ? 'Note' : 'Task'}: ${c.title}',
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          LayoutBuilder(
                            builder: (ctx, box) {
                              final sideBySide = box.maxWidth >= 420;
                              final localBox = _DiffPane(
                                label: 'THIS DEVICE (LOCAL)',
                                title: c.localData['title']?.toString() ?? '',
                                body: localBody,
                                accent: primaryColor,
                              );
                              final remoteBox = _DiffPane(
                                label: 'CLOUD VERSION (REMOTE)',
                                title: c.remoteData['title']?.toString() ?? '',
                                body: remoteBody,
                                accent: const Color(0xFF38BDF8),
                              );
                              if (sideBySide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: localBox),
                                    const SizedBox(width: 8),
                                    Expanded(child: remoteBox),
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  localBox,
                                  const SizedBox(height: 8),
                                  remoteBox,
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () async {
                                  await syncMgr.resolveConflict(c, keepLocal: true);
                                  if (mounted) setState(() {});
                                },
                                child: const Text('Keep Local', style: TextStyle(fontSize: 11.5)),
                              ),
                              OutlinedButton(
                                onPressed: () async {
                                  await syncMgr.resolveConflict(c, keepLocal: false);
                                  if (mounted) setState(() {});
                                },
                                child: const Text('Use Cloud', style: TextStyle(fontSize: 11.5)),
                              ),
                              if (c.table == 'notes')
                                OutlinedButton(
                                  onPressed: () async {
                                    await syncMgr.resolveConflict(
                                      c,
                                      keepLocal: true,
                                      saveBothIfNote: true,
                                    );
                                    if (mounted) setState(() {});
                                  },
                                  child: const Text('Save Both Copies', style: TextStyle(fontSize: 11.5)),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _DiffPane extends StatelessWidget {
  final String label;
  final String title;
  final String body;
  final Color accent;

  const _DiffPane({
    required this.label,
    required this.title,
    required this.body,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: accent),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            body.isEmpty ? '(empty)' : body,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
