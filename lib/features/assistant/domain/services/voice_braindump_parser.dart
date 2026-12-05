import 'package:orbito/features/assistant/domain/services/natural_language_parser.dart';
import 'package:orbito/shared/models/common_enums.dart';

enum VoiceIntentType {
  task,
  note,
  habitCheckin,
  createHabit,
}

class ParsedVoiceItem {
  final VoiceIntentType type;
  final String rawTranscript;
  final String title;
  final String? details;
  final DateTime? plannedDate;
  final String? dueTime;
  final Priority priority;
  final String? urlLink;
  final String? targetGoalTitle;
  final String? habitTargetName;

  const ParsedVoiceItem({
    required this.type,
    required this.rawTranscript,
    required this.title,
    this.details,
    this.plannedDate,
    this.dueTime,
    this.priority = Priority.medium,
    this.urlLink,
    this.targetGoalTitle,
    this.habitTargetName,
  });
}

class VoiceBraindumpParser {
  /// Splits a continuous stream of spoken consciousness into individual actionable items
  static List<ParsedVoiceItem> parseBraindump(String speechTranscript, {DateTime? referenceDate}) {
    final now = referenceDate ?? DateTime.now();
    final clean = speechTranscript.trim();
    if (clean.isEmpty) return [];

    // Split stream on common speech transitions:
    // "also", "and then", "then", "secondly", "thirdly", "plus", "another thing is", "and remind me", "and note"
    final splitRegex = RegExp(
      r'(?:[,;.]?\s+(?:and also|and then|another thing is|also|secondly|thirdly|plus|and)\s+|;\s*|\.\s+)',
      caseSensitive: false,
    );

    final rawSegments = clean
        .split(splitRegex)
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && s.length > 2)
        .toList();

    if (rawSegments.isEmpty) {
      rawSegments.add(clean);
    }

    final List<ParsedVoiceItem> parsedItems = [];

    for (final seg in rawSegments) {
      final item = _parseSegment(seg, now);
      if (item != null) {
        parsedItems.add(item);
      }
    }

    return parsedItems;
  }

  static ParsedVoiceItem? _parseSegment(String segment, DateTime now) {
    final lower = segment.toLowerCase();

    // 1. Habit check-off command (e.g. "mark yoga completed", "checked off meditation", "done with reading")
    final checkinRegex = RegExp(r'\b(?:mark|check\s*off|done\s+with|finished)\s+([a-zA-Z0-9_\s]+?)(?:\s+as\s+completed|\s+as\s+done|\s+completed|\s+done)?$', caseSensitive: false);
    final checkinMatch = checkinRegex.firstMatch(lower);
    if (checkinMatch != null) {
      final habitName = checkinMatch.group(1)?.trim() ?? '';
      return ParsedVoiceItem(
        type: VoiceIntentType.habitCheckin,
        rawTranscript: segment,
        title: 'Check in habit: $habitName',
        habitTargetName: habitName,
      );
    }

    // 2. Note / Idea capture (e.g. "note down that ...", "remember that ...", "capture idea: ...")
    final noteRegex = RegExp(r'\b(?:note(?:\s+down)?|remember\s+that|idea\s*:?|write\s+down)\s+(.+)$', caseSensitive: false);
    final noteMatch = noteRegex.firstMatch(segment);
    if (noteMatch != null) {
      final content = noteMatch.group(1)?.trim() ?? segment;
      final title = content.length > 36 ? '${content.substring(0, 36)}...' : content;
      return ParsedVoiceItem(
        type: VoiceIntentType.note,
        rawTranscript: segment,
        title: title,
        details: content,
      );
    }

    // 3. New Habit creation (e.g. "add habit morning walk daily", "new habit reading")
    final habitCreateRegex = RegExp(r'\b(?:add\s+habit|new\s+habit|create\s+habit)\s+([a-zA-Z0-9_\s]+?)(?:\s+(daily|everyday|weekdays))?$', caseSensitive: false);
    final habitCreateMatch = habitCreateRegex.firstMatch(lower);
    if (habitCreateMatch != null) {
      final title = habitCreateMatch.group(1)?.trim() ?? 'New Habit';
      return ParsedVoiceItem(
        type: VoiceIntentType.createHabit,
        rawTranscript: segment,
        title: title,
        details: 'Voice created habit',
      );
    }

    // 4. Default: Task with Natural Language Parser (date, time, priority, goal, link)
    final intent = NaturalLanguageParser.parse(segment, referenceDate: now);
    return ParsedVoiceItem(
      type: VoiceIntentType.task,
      rawTranscript: segment,
      title: intent.title,
      plannedDate: intent.plannedDate,
      dueTime: intent.dueTime,
      priority: intent.priority,
      urlLink: intent.urlLink,
      targetGoalTitle: intent.targetGoalTitle,
    );
  }
}
