import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../focus/data/repositories/focus_repository.dart';
import '../../../focus/domain/models/focus_session.dart';
import '../../domain/models/routine_models.dart';
import '../../domain/models/task_item.dart';

class EveningShutdownDialog extends StatefulWidget {
  final List<TaskItem> completedToday;
  final List<TaskItem> incompleteToday;
  final Function(EveningShutdown shutdown) onComplete;

  const EveningShutdownDialog({
    super.key,
    required this.completedToday,
    required this.incompleteToday,
    required this.onComplete,
  });

  @override
  State<EveningShutdownDialog> createState() => _EveningShutdownDialogState();
}

class _EveningShutdownDialogState extends State<EveningShutdownDialog> {
  final _achievementController = TextEditingController();
  final _challengesController = TextEditingController();
  final _gratitudeController = TextEditingController();
  final _tomorrowIntentionController = TextEditingController();

  @override
  void dispose() {
    _achievementController.dispose();
    _challengesController.dispose();
    _gratitudeController.dispose();
    _tomorrowIntentionController.dispose();
    super.dispose();
  }

  void _finish() {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final shutdown = EveningShutdown(
      id: const Uuid().v4(),
      routineDate: todayStr,
      biggestAchievement: _achievementController.text.trim().isEmpty ? null : _achievementController.text.trim(),
      challengesFaced: _challengesController.text.trim().isEmpty ? null : _challengesController.text.trim(),
      gratitude: _gratitudeController.text.trim().isEmpty ? null : _gratitudeController.text.trim(),
      tomorrowIntention: _tomorrowIntentionController.text.trim().isEmpty ? null : _tomorrowIntentionController.text.trim(),
      isCompleted: true,
      completedAt: DateTime.now(),
    );

    widget.onComplete(shutdown);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkLavender : CalmColors.lightLavender;
    final FocusStatsSummary? focusStats = sl.isRegistered<FocusRepository>()
        ? sl<FocusRepository>().getStatsSummary()
        : null;

    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Evening Shutdown & Reflection'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            children: [
              // Summary Banner
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(Icons.nightlight_round, color: primaryColor, size: 28),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Day Completed', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          Text(
                            '${widget.completedToday.length} tasks completed • ${widget.incompleteToday.length} pending',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (focusStats != null) ...[
                const SizedBox(height: 14),
                Builder(
                  builder: (context) {
                    final p = context.orbitoTheme.palette;
                    final darkSurface = OrbitoThemePalettes.activePreset.dark;
                    final accent = p.primary;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: context.orbitoTheme.isDark ? p.surfaceInset : darkSurface.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: accent.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.center_focus_strong, color: darkSurface.primary, size: 15),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'END-OF-DAY FOCUS LEDGER (DAY • WEEK • MONTH)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: darkSurface.primary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            children: [
                              Text(
                                'Today: ${focusStats.today.formattedDuration} (${focusStats.today.sessionCount})',
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Week: ${focusStats.thisWeek.formattedDuration}',
                                style: TextStyle(color: darkSurface.textMain, fontSize: 12),
                              ),
                              Text(
                                'Month: ${focusStats.thisMonth.formattedDuration}',
                                style: TextStyle(color: darkSurface.secondary, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                          if (focusStats.today.earnedTags.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: focusStats.today.earnedTags.map((tag) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: darkSurface.primaryTint,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '★ $tag',
                                    style: TextStyle(color: darkSurface.primary, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 24),

              // Reflection Prompts (Apple Journal style)
              const Text('Reflection Prompts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('Take 2 minutes to close your mental loops before resting.', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 16),

              TextField(
                controller: _achievementController,
                decoration: const InputDecoration(
                  labelText: 'What was your biggest achievement today?',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                controller: _challengesController,
                decoration: const InputDecoration(
                  labelText: 'What friction did you encounter, and why?',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                controller: _gratitudeController,
                decoration: const InputDecoration(
                  labelText: 'What are you grateful for today?',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                controller: _tomorrowIntentionController,
                decoration: const InputDecoration(
                  labelText: 'Intention for tomorrow',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 32),

              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _finish,
                icon: const Icon(Icons.bedtime, size: 18),
                label: const Text('Complete Shutdown & Rest 🌙', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
