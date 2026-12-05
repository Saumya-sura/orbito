import 'package:orbito/features/habits/domain/models/habit.dart';

enum VoiceCommandType {
  checkHabit,
  queryStreak,
  startRoutine,
  playBriefing,
  unknown,
}

class VoiceCommandResult {
  final VoiceCommandType type;
  final String speechTranscript;
  final String feedbackMessage;
  final String? matchedHabitId;
  final String? routineRoute;

  const VoiceCommandResult({
    required this.type,
    required this.speechTranscript,
    required this.feedbackMessage,
    this.matchedHabitId,
    this.routineRoute,
  });
}

class VoiceCommandRecognizer {
  /// Interprets hands-free vocal shortcuts into immediate app actions
  static VoiceCommandResult recognizeCommand({
    required String transcript,
    required List<Habit> activeHabits,
    required Map<String, int> habitStreaks,
  }) {
    final lower = transcript.toLowerCase().trim();

    // 1. Play Daily Briefing
    if (lower.contains('brief me') ||
        lower.contains('morning briefing') ||
        lower.contains('what is on my plate') ||
        lower.contains("what's on my plate") ||
        lower.contains('summarize my day')) {
      return VoiceCommandResult(
        type: VoiceCommandType.playBriefing,
        speechTranscript: transcript,
        feedbackMessage: 'Opening today\'s audio executive briefing.',
      );
    }

    // 2. Start Routines
    if (lower.contains('morning startup') || lower.contains('morning routine') || lower.contains('start my morning')) {
      return VoiceCommandResult(
        type: VoiceCommandType.startRoutine,
        speechTranscript: transcript,
        feedbackMessage: 'Launching Morning Startup routine.',
        routineRoute: '/planner?routine=morning',
      );
    }

    if (lower.contains('evening shutdown') || lower.contains('evening routine') || lower.contains('close out my day')) {
      return VoiceCommandResult(
        type: VoiceCommandType.startRoutine,
        speechTranscript: transcript,
        feedbackMessage: 'Launching Evening Shutdown reflection.',
        routineRoute: '/planner?routine=evening',
      );
    }

    // 3. Streak queries: "how is my streak for [habit]", "what's my streak for [habit]"
    final streakQueryRegex = RegExp(r'\b(?:streak\s+for|streak\s+on|how\s+is\s+my\s+streak\s+for)\s+([a-zA-Z0-9_\s]+?)(?:\?|$)', caseSensitive: false);
    final streakMatch = streakQueryRegex.firstMatch(lower);
    if (streakMatch != null) {
      final queryName = streakMatch.group(1)!.trim();
      for (final h in activeHabits) {
        if (h.title.toLowerCase().contains(queryName)) {
          final streak = habitStreaks[h.id] ?? 0;
          return VoiceCommandResult(
            type: VoiceCommandType.queryStreak,
            speechTranscript: transcript,
            feedbackMessage: 'You are on a $streak-day streak for "${h.title}". Consistent execution!',
            matchedHabitId: h.id,
          );
        }
      }
    }

    // 4. Habit check-in: "done with [habit]", "check off [habit]", "completed [habit]"
    final checkoffRegex = RegExp(r'\b(?:done\s+with|check\s*off|completed|finished|mark)\s+([a-zA-Z0-9_\s]+?)(?:\s+as\s+done|\s+as\s+completed)?$', caseSensitive: false);
    final checkoffMatch = checkoffRegex.firstMatch(lower);
    if (checkoffMatch != null) {
      final queryName = checkoffMatch.group(1)!.trim();
      for (final h in activeHabits) {
        if (h.title.toLowerCase().contains(queryName)) {
          return VoiceCommandResult(
            type: VoiceCommandType.checkHabit,
            speechTranscript: transcript,
            feedbackMessage: 'Checked off "${h.title}". Habit logged for today.',
            matchedHabitId: h.id,
          );
        }
      }
    }

    return VoiceCommandResult(
      type: VoiceCommandType.unknown,
      speechTranscript: transcript,
      feedbackMessage: 'Voice input transcribed into Smart Capture.',
    );
  }
}
