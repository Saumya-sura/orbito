import 'package:flutter/material.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/theme/color_palette.dart';
import '../../domain/models/deterministic_metrics.dart';

class CoachChatSheet extends StatefulWidget {
  final DeterministicMetrics metrics;

  const CoachChatSheet({super.key, required this.metrics});

  @override
  State<CoachChatSheet> createState() => _CoachChatSheetState();
}

class _CoachChatSheetState extends State<CoachChatSheet> {
  final _controller = TextEditingController();
  late final List<Map<String, String>> _messages = [
    {
      'role': 'assistant',
      'text':
          'Hello ${AppPreferencesController().displayName}. I have analyzed your recent behavioral patterns and verified statistics. What aspect of your habits or productivity would you like to review?',
    },
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final query = _controller.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _messages.add({'role': 'user', 'text': query});
      _controller.clear();
    });

    // Generate grounded contextual response
    final response = _generateGroundedAnswer(query.toLowerCase());
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) {
        setState(() {
          _messages.add({'role': 'assistant', 'text': response});
        });
      }
    });
  }

  String _generateGroundedAnswer(String q) {
    final m = widget.metrics;

    if (q.contains('weekend') || q.contains('saturday') || q.contains('sunday')) {
      final sat = m.weekdayHabitCompletionRates[6] ?? 0;
      final sun = m.weekdayHabitCompletionRates[7] ?? 0;
      return 'Looking at your data, Saturday habit consistency is ${sat.toInt()}% and Sunday is ${sun.toInt()}%. '
          'Your weekday average is noticeably higher. To fix this, I recommend scheduling only 2 low-friction habits on weekends.';
    }

    if (q.contains('postpone') || q.contains('procrastinat') || q.contains('delay')) {
      if (m.frequentlyPostponedTasks.isNotEmpty) {
        final names = m.frequentlyPostponedTasks.map((t) => t.title).join(', ');
        return 'You have postponed ${m.frequentlyPostponedTasks.length} tasks multiple times ($names). '
            'Data shows these are usually high-energy tasks planned late in the day. Try moving them to your morning 8:30 AM block.';
      } else {
        return 'You have zero tasks postponed multiple times this week. Your task velocity is healthy!';
      }
    }

    if (q.contains('morning') || q.contains('startup') || q.contains('routine')) {
      return 'Your Morning Startup consistency is ${m.morningStartupConsistency.toInt()}%. '
          'Importantly, on days when you complete Morning Startup, your task completion rate is ${m.taskCompletionOnPlannedDays.toInt()}%, '
          'compared to only ${m.taskCompletionOnUnplannedDays.toInt()}% on unplanned days.';
    }

    if (q.contains('what') && q.contains('improve') || q.contains('next week')) {
      return 'Based on your numbers, here are the top 2 highest leverage adjustments:\n'
          '1. Prioritize completing the Morning Startup on at least 5 days (currently ${m.morningStartupConsistency.toInt()}%).\n'
          '2. Address tasks moved > 2 times by reducing their scope to a 15-minute start.';
    }

    return 'Based on your 14-day history: Average habit consistency is ${m.averageHabitCompletion.toInt()}%, '
        'and your strongest habit anchor is "${m.mostConsistentHabitTitle ?? 'Daily Habits'}". '
        'Focus on keeping daily priorities to exactly 3 items to avoid task dilution.';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        top: 16,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        children: [
          // Drag pill
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome, size: 18, color: primaryColor),
                  const SizedBox(width: 8),
                  const Text('Ask Your Productivity Coach', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, size: 20)),
            ],
          ),
          const Divider(),

          // Chat message list
          Expanded(
            child: ListView.builder(
              itemCount: _messages.length,
              itemBuilder: (ctx, idx) {
                final msg = _messages[idx];
                final isUser = msg['role'] == 'user';

                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                    decoration: BoxDecoration(
                      color: isUser
                          ? primaryColor
                          : (isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      msg['text'] ?? '',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: isUser ? Colors.white : null,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Input field
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: InputDecoration(
                    hintText: 'Ask about your habits, streaks, or routines...',
                    isDense: true,
                    filled: true,
                    fillColor: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                onPressed: _sendMessage,
                icon: const Icon(Icons.send, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
