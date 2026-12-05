import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/assistant/domain/models/ghost_task.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';

class GhostTaskTriageDialog extends StatefulWidget {
  final List<GhostTaskItem> ghostTasks;
  final VoidCallback onTriaged;

  const GhostTaskTriageDialog({
    super.key,
    required this.ghostTasks,
    required this.onTriaged,
  });

  @override
  State<GhostTaskTriageDialog> createState() => _GhostTaskTriageDialogState();
}

class _GhostTaskTriageDialogState extends State<GhostTaskTriageDialog> {
  late List<GhostTaskItem> _activeItems;
  final Set<String> _triagedIds = {};

  @override
  void initState() {
    super.initState();
    _activeItems = List.from(widget.ghostTasks);
  }

  Future<void> _sliceTask(GhostTaskItem item) async {
    final plannerRepo = sl<PlannerRepository>();
    final microStarter = item.createMicroStarter();
    await plannerRepo.saveTask(microStarter);

    setState(() {
      _triagedIds.add(item.originalTask.id);
      _activeItems.removeWhere((t) => t.originalTask.id == item.originalTask.id);
    });

    widget.onTriaged();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sliced "${item.originalTask.title}" into a 10m starter!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _relegateTask(GhostTaskItem item) async {
    final plannerRepo = sl<PlannerRepository>();
    final somedayDate = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 14)));
    final relegated = item.relegateToSomeday(somedayDate);
    await plannerRepo.saveTask(relegated);

    setState(() {
      _triagedIds.add(item.originalTask.id);
      _activeItems.removeWhere((t) => t.originalTask.id == item.originalTask.id);
    });

    widget.onTriaged();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Relegated "${item.originalTask.title}" to Someday backlog.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _discardTask(GhostTaskItem item) async {
    final plannerRepo = sl<PlannerRepository>();
    await plannerRepo.deleteTask(item.originalTask.id);

    setState(() {
      _triagedIds.add(item.originalTask.id);
      _activeItems.removeWhere((t) => t.originalTask.id == item.originalTask.id);
    });

    widget.onTriaged();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Discarded "${item.originalTask.title}" with pride. Mental clutter released.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Dialog(
      backgroundColor: isDark ? const Color(0xFF141815) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isDark ? const Color(0xFF2E3D32) : const Color(0xFFE2E0D8),
        ),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.psychology_alt_outlined, color: Colors.amber, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ghost Task Graveyard',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Deferred 3+ times. Zero shame — slice, relegate, or release.',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Task List
              Expanded(
                child: _activeItems.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_outline, size: 44, color: primaryColor),
                            const SizedBox(height: 12),
                            const Text(
                              'Graveyard Cleared',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'All procrastination ghosts have been triaged.',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: _activeItems.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 14),
                        itemBuilder: (ctx, idx) {
                          final item = _activeItems[idx];
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1A221D) : const Color(0xFFF7F6F2),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDark ? const Color(0xFF28362D) : const Color(0xFFE5E2DA),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.originalTask.title,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Deferred ${item.postponedCount}x',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.orange,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item.frictionDiagnosis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontStyle: FontStyle.italic,
                                    color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                // Action Triplet
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      icon: const Icon(Icons.content_cut, size: 14),
                                      label: const Text('Slice 10m Starter', style: TextStyle(fontSize: 11)),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: primaryColor,
                                        side: BorderSide(color: primaryColor.withValues(alpha: 0.4)),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      ),
                                      onPressed: () => _sliceTask(item),
                                    ),
                                    OutlinedButton.icon(
                                      icon: const Icon(Icons.archive_outlined, size: 14),
                                      label: const Text('Someday Backlog', style: TextStyle(fontSize: 11)),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.blueGrey,
                                        side: BorderSide(color: Colors.blueGrey.withValues(alpha: 0.4)),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      ),
                                      onPressed: () => _relegateTask(item),
                                    ),
                                    OutlinedButton.icon(
                                      icon: const Icon(Icons.delete_outline, size: 14),
                                      label: const Text('Discard with Pride', style: TextStyle(fontSize: 11)),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.redAccent,
                                        side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.4)),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      ),
                                      onPressed: () => _discardTask(item),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              const SizedBox(height: 12),
              // Footer
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done Triaging', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
