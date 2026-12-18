import '../../../../shared/models/common_enums.dart';

class ParsedTaskIntent {
  final String title;
  final DateTime plannedDate;
  final String? dueTime;
  final Priority priority;
  final String? urlLink;
  final String? targetGoalTitle;

  const ParsedTaskIntent({
    required this.title,
    required this.plannedDate,
    this.dueTime,
    this.priority = Priority.medium,
    this.urlLink,
    this.targetGoalTitle,
  });
}

class NaturalLanguageParser {
  /// Robust offline-first parser extracting task titles, dates, times, priorities, links, and goal associations.
  /// When the input has no explicit date keyword (`today`, `tomorrow`, etc.), defaults to [defaultPlannedDate]
  /// (falling back to [referenceDate] / now). Explicit relative date words always resolve relative to [referenceDate] / now.
  static ParsedTaskIntent parse(
    String input, {
    DateTime? referenceDate,
    DateTime? defaultPlannedDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    var working = input.trim();

    // 1. Detect URL
    final urlRegex = RegExp(r'https?://[^\s]+');
    final urlMatch = urlRegex.firstMatch(working);
    String? url;
    if (urlMatch != null) {
      var rawUrl = urlMatch.group(0)!;
      // Strip trailing punctuation like comma, dot, semicolon
      rawUrl = rawUrl.replaceAll(RegExp(r'[,.;)]+$'), '');
      url = rawUrl;
      working = working.replaceFirst(urlMatch.group(0)!, '').trim();
    }

    // 2. Detect Priority
    Priority priority = Priority.medium;
    final lower = working.toLowerCase();
    final urgentFullRegex = RegExp(r'\b(urgent|p0|asap|critical)\b', caseSensitive: false);
    final highExplicitRegex = RegExp(r'\b(high(?:\s+prio(?:rity)?)?|p1|important)\b', caseSensitive: false);
    final highEdgeRegex = RegExp(r'(?:,\s*|\s+)high\b(?=\s*$|\s*,)|^\s*high\b[,:\s]+', caseSensitive: false);
    final lowEdgeRegex = RegExp(r'(?:,\s*|\s+)low\b(?=\s*$|\s*,)|^\s*low\b[,:\s]+', caseSensitive: false);
    final medRegex = RegExp(r'\b(?:medium|normal)\s+prio(?:rity)?\b|\bp2\b|(?:,\s*|\s+)(?:medium|normal)\b(?=\s*$|\s*,)', caseSensitive: false);

    if (urgentFullRegex.hasMatch(lower)) {
      priority = Priority.urgent;
      working = working.replaceAll(urgentFullRegex, '').trim();
    } else if (RegExp(r'\b(high\s+prio(?:rity)?|p1|important)\b').hasMatch(lower) ||
        highEdgeRegex.hasMatch(working)) {
      priority = Priority.high;
      working = working
          .replaceAll(RegExp(r'\b(high\s+prio(?:rity)?|p1|important)\b', caseSensitive: false), '')
          .replaceAll(highEdgeRegex, ' ')
          .trim();
      // Also catch `high` when only explicit standalone token precedes/follows time or date
      if (RegExp(r'(?:,\s*|\s+)high(?:\s|$)', caseSensitive: false).hasMatch(working)) {
        working = working.replaceAll(highExplicitRegex, ' ').trim();
      }
    } else if (RegExp(r'\b(low\s+prio(?:rity)?|p3)\b').hasMatch(lower) ||
        lowEdgeRegex.hasMatch(working)) {
      priority = Priority.low;
      working = working
          .replaceAll(RegExp(r'\b(low\s+prio(?:rity)?|p3)\b', caseSensitive: false), '')
          .replaceAll(lowEdgeRegex, ' ')
          .trim();
    } else if (medRegex.hasMatch(working)) {
      priority = Priority.medium;
      working = working.replaceAll(medRegex, ' ').trim();
    }

    // 3. Detect Goal Link (e.g. "link to DevOps" or "goal: Career")
    String? goalTitle;
    final goalRegex = RegExp(r'(?:link to|goal:?)\s+([a-zA-Z0-9_\s]+?)(?:,|$|\bat\b|\bon\b)', caseSensitive: false);
    final goalMatch = goalRegex.firstMatch(working);
    if (goalMatch != null) {
      goalTitle = goalMatch.group(1)?.trim();
      working = working.replaceFirst(goalMatch.group(0)!, '').trim();
    }

    // 4. Detect Time (e.g. "at 3pm", "5pm", "at 3:30 PM", "10am", "at 14:00")
    String? dueTime;
    final explicitTimeRegex = RegExp(
      r'\b(?:at|by|@)\s+(\d{1,2}(?::\d{2})?\s*(?:am|pm)?)\b',
      caseSensitive: false,
    );
    final bareAmPmRegex = RegExp(
      r'\b(\d{1,2}(?::\d{2})?\s*(?:am|pm))\b',
      caseSensitive: false,
    );
    final timeMatch =
        explicitTimeRegex.firstMatch(working) ?? bareAmPmRegex.firstMatch(working);
    if (timeMatch != null) {
      dueTime = timeMatch.group(1)?.replaceAll(RegExp(r'\s+'), '').toLowerCase();
      working = working.replaceFirst(timeMatch.group(0)!, ' ').trim();
    }

    // 5. Detect Date (e.g. "tomorrow", "today", "next thursday", "in 3 days")
    final fallbackBase = defaultPlannedDate ?? now;
    DateTime targetDate = DateTime(fallbackBase.year, fallbackBase.month, fallbackBase.day);
    final nowDay = DateTime(now.year, now.month, now.day);
    final datePatterns = [
      {'regex': RegExp(r'\btomorrow\b', caseSensitive: false), 'days': 1},
      {'regex': RegExp(r'\btoday\b', caseSensitive: false), 'days': 0},
      {'regex': RegExp(r'\bin\s+(\d+)\s+days?\b', caseSensitive: false), 'dynamic': true},
      {'regex': RegExp(r'\bnext\s+(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b', caseSensitive: false), 'weekday': true},
    ];

    for (final p in datePatterns) {
      final reg = p['regex'] as RegExp;
      final m = reg.firstMatch(working);
      if (m != null) {
        targetDate = nowDay;
        if (p['days'] != null) {
          targetDate = targetDate.add(Duration(days: p['days'] as int));
        } else if (p['dynamic'] == true) {
          final count = int.tryParse(m.group(1) ?? '1') ?? 1;
          targetDate = targetDate.add(Duration(days: count));
        } else if (p['weekday'] == true) {
          final dayName = m.group(1)!.toLowerCase();
          final dayMap = {
            'monday': 1,
            'tuesday': 2,
            'wednesday': 3,
            'thursday': 4,
            'friday': 5,
            'saturday': 6,
            'sunday': 7,
          };
          final targetWeekday = dayMap[dayName] ?? 1;
          int daysAhead = targetWeekday - targetDate.weekday;
          if (daysAhead <= 0) daysAhead += 7;
          targetDate = targetDate.add(Duration(days: daysAhead));
        }
        working = working.replaceFirst(m.group(0)!, ' ').trim();
        break;
      }
    }

    // 6. Clean up residual command words ("remind me to", "add task", etc.) & whitespace
    var title = working
        .replaceAll(RegExp(r'^(remind me to|remind me|add task|schedule)\s+', caseSensitive: false), '')
        .replaceAll(RegExp(r'^[,;\s\-]+|[,;\s\-]+$'), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();

    if (title.isEmpty) {
      title = url != null ? 'Review Link' : 'New Task';
    }

    return ParsedTaskIntent(
      title: title,
      plannedDate: targetDate,
      dueTime: dueTime,
      priority: priority,
      urlLink: url,
      targetGoalTitle: goalTitle,
    );
  }
}
