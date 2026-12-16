import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/services/os_reminder_service.dart';

/// Shared interactive Android notification reminder scheduler (`In 15m`, `Pick Time`, `Clear`)
/// for Planner Tasks and Habits (#22). Hidden cleanly on Web / non-Android hosts.
class AndroidItemReminderSection extends StatelessWidget {
  final String itemId;
  final String itemKind; // 'task' or 'habit'
  final String Function() resolveTitle;
  final String? category;
  final int focusMinutes;

  const AndroidItemReminderSection({
    super.key,
    required this.itemId,
    required this.itemKind,
    required this.resolveTitle,
    this.category,
    this.focusMinutes = 25,
  });

  static Future<void> pickAndSchedule(
    BuildContext context, {
    required String itemId,
    required String itemKind,
    required String title,
    String? category,
    int focusMinutes = 25,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked == null || !context.mounted) return;
    final now = DateTime.now();
    var target = DateTime(now.year, now.month, now.day, picked.hour, picked.minute);
    if (!target.isAfter(now)) {
      target = target.add(const Duration(days: 1));
    }
    await OsReminderService.scheduleItemReminder(
      itemId: itemId,
      itemKind: itemKind,
      title: title,
      triggerAt: target,
      category: category,
      focusMinutes: focusMinutes,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Reminder set for ${picked.format(context)} (Done / Snooze 30m / ${focusMinutes}m Focus)'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || itemId.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Interactive Android Notification Reminder',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ActionChip(
              label: const Text('In 15m', style: TextStyle(fontSize: 11)),
              avatar: const Icon(Icons.notifications_active_outlined, size: 14),
              onPressed: () async {
                final title = resolveTitle().trim();
                await OsReminderService.scheduleItemReminder(
                  itemId: itemId,
                  itemKind: itemKind,
                  title: title.isEmpty ? 'Orbito Reminder' : title,
                  triggerAt: DateTime.now().add(const Duration(minutes: 15)),
                  category: category,
                  focusMinutes: focusMinutes,
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Scheduled Android notification (+15m) with Done / Snooze / Focus actions'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
            ActionChip(
              label: const Text('Pick Time', style: TextStyle(fontSize: 11)),
              avatar: const Icon(Icons.schedule_outlined, size: 14),
              onPressed: () {
                final title = resolveTitle().trim();
                pickAndSchedule(
                  context,
                  itemId: itemId,
                  itemKind: itemKind,
                  title: title.isEmpty ? 'Orbito Reminder' : title,
                  category: category,
                  focusMinutes: focusMinutes,
                );
              },
            ),
            ActionChip(
              label: const Text('Clear', style: TextStyle(fontSize: 11)),
              onPressed: () async {
                await OsReminderService.cancelItemReminder(
                  itemId: itemId,
                  itemKind: itemKind,
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Cleared scheduled notification'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}
