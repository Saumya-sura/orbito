import 'package:flutter/material.dart';
import '../../../../shared/models/common_enums.dart';
import '../models/note.dart';

/// Visual metadata & structured block primitives for Markdown callouts and toggles.
enum NoteCalloutType { tip, important, warning, idea, caution, note }

enum NoteContentBlockKind { markdown, callout, toggle }

class NoteContentBlock {
  final NoteContentBlockKind kind;
  final String content;
  final String title;
  final NoteCalloutType calloutType;
  final int toggleIndex;
  final int checkboxOffset;

  const NoteContentBlock._({
    required this.kind,
    required this.content,
    this.title = '',
    this.calloutType = NoteCalloutType.note,
    this.toggleIndex = -1,
    this.checkboxOffset = 0,
  });

  const NoteContentBlock.markdown(String body, {required int checkboxOffset})
      : this._(
          kind: NoteContentBlockKind.markdown,
          content: body,
          checkboxOffset: checkboxOffset,
        );

  const NoteContentBlock.callout({
    required NoteCalloutType type,
    required String title,
    required String body,
    required int checkboxOffset,
  }) : this._(
          kind: NoteContentBlockKind.callout,
          calloutType: type,
          title: title,
          content: body,
          checkboxOffset: checkboxOffset,
        );

  const NoteContentBlock.toggle({
    required String title,
    required String body,
    required int index,
    required int checkboxOffset,
  }) : this._(
          kind: NoteContentBlockKind.toggle,
          title: title,
          content: body,
          toggleIndex: index,
          checkboxOffset: checkboxOffset,
        );
}

/// Shared formatting, stats, wiki-backlink, checklist, callout, toggle, and URL helpers
/// for Knowledge Base notes.
class NoteFormattingHelper {
  static Color parseHexColor(String? hex, Color fallback) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    final clean = hex.trim().replaceFirst('#', '');
    final full = clean.length == 6 ? 'FF$clean' : clean;
    final parsed = int.tryParse(full, radix: 16);
    return parsed != null ? Color(parsed) : fallback;
  }

  static ({IconData icon, Color accent, String label}) typeVisual(
    NoteType type,
    Color primaryColor,
  ) {
    switch (type) {
      case NoteType.quickCapture:
        return (
          icon: Icons.bolt_rounded,
          accent: const Color(0xFFD4A253),
          label: 'Quick Idea',
        );
      case NoteType.journal:
        return (
          icon: Icons.auto_stories_outlined,
          accent: const Color(0xFF9C8CE0),
          label: 'Journal',
        );
      case NoteType.research:
        return (
          icon: Icons.science_outlined,
          accent: const Color(0xFF4C9A9A),
          label: 'Research',
        );
      case NoteType.standard:
        return (
          icon: Icons.description_outlined,
          accent: primaryColor,
          label: 'Note',
        );
    }
  }

  /// Strips Markdown formatting tokens so list/grid snippets read cleanly.
  static String stripMarkdown(String raw) {
    return raw
        .replaceAll(RegExp(r'```[\s\S]*?```'), ' [code] ')
        .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*>\s*\[!([A-Za-z]+)\]\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*>>>\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*<<<\s*$', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*(?:>\s*)?[-*+]\s+\[[xX ]\]\s*', multiLine: true), '• ')
        .replaceAll(RegExp(r'^\s*[-*>]\s+', multiLine: true), '')
        .replaceAllMapped(RegExp(r'\[\[([^\[\]]+)\]\]'), (m) => m.group(1) ?? '')
        .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m.group(1) ?? '')
        .replaceAll(RegExp(r'[*_`~]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Counts words, estimated reading time, and Markdown task checkboxes (`- [ ]` / `- [x]`).
  static ({
    int words,
    int readingMinutes,
    int totalCheckboxes,
    int checkedCheckboxes,
  }) computeStats(String content) {
    final trimmed = content.trim();
    final words = trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
    final readingMinutes = words == 0 ? 0 : (words / 180).ceil().clamp(1, 999);
    final unchecked =
        RegExp(r'^\s*(?:>\s*)?[-*+]\s+\[ \]', multiLine: true).allMatches(content).length;
    final checked =
        RegExp(r'^\s*(?:>\s*)?[-*+]\s+\[[xX]\]', multiLine: true).allMatches(content).length;
    return (
      words: words,
      readingMinutes: readingMinutes,
      totalCheckboxes: unchecked + checked,
      checkedCheckboxes: checked,
    );
  }

  /// Toggles the [targetIndex]-th Markdown task checkbox (`- [ ]` <-> `- [x]`).
  static String toggleCheckboxAtIndex(String content, int targetIndex) {
    if (targetIndex < 0) return content;
    final pattern = RegExp(r'^(\s*(?:>\s*)?[-*+]\s+\[)([ xX])(\])', multiLine: true);
    int idx = 0;
    return content.replaceAllMapped(pattern, (match) {
      if (idx++ == targetIndex) {
        final nextChar = match.group(2)?.trim().isEmpty == true ? 'x' : ' ';
        return '${match.group(1)}$nextChar${match.group(3)}';
      }
      return match.group(0)!;
    });
  }

  /// Extracts unique `[[Note Title]]` wiki-link targets from Markdown content.
  static List<String> extractWikiLinkTitles(String content) {
    final matches = RegExp(r'\[\[([^\[\]\n]+)\]\]').allMatches(content);
    final seen = <String>{};
    final out = <String>[];
    for (final m in matches) {
      final raw = m.group(1)?.trim() ?? '';
      if (raw.isNotEmpty && seen.add(raw.toLowerCase())) {
        out.add(raw);
      }
    }
    return out;
  }

  /// Resolves matching target note IDs from `[[Note Title]]` syntax.
  static List<String> resolveBacklinkIds(
    String content,
    List<Note> allNotes, {
    String? excludeNoteId,
  }) {
    final titles = extractWikiLinkTitles(content);
    if (titles.isEmpty) return const [];
    final byTitle = <String, String>{};
    for (final n in allNotes) {
      if (n.id == excludeNoteId) continue;
      final key = n.title.trim().toLowerCase();
      if (key.isNotEmpty) {
        byTitle[key] = n.id;
      }
    }
    final ids = <String>{};
    for (final title in titles) {
      final matchId = byTitle[title.toLowerCase()];
      if (matchId != null) {
        ids.add(matchId);
      }
    }
    return ids.toList();
  }

  /// Resolves outgoing (`this -> others`) and incoming (`others -> this`) linked notes.
  static ({List<Note> outgoing, List<Note> incoming}) resolveGraphConnections(
    Note current,
    List<Note> allNotes,
  ) {
    final outgoingIds = <String>{
      ...current.backlinkNoteIds,
      ...resolveBacklinkIds(current.content, allNotes, excludeNoteId: current.id),
    };
    final currentTitleLower = current.title.trim().toLowerCase();
    final outgoing = <Note>[];
    final incoming = <Note>[];

    for (final other in allNotes) {
      if (other.id == current.id) continue;
      if (outgoingIds.contains(other.id)) {
        outgoing.add(other);
      }
      final referencesCurrentById = other.backlinkNoteIds.contains(current.id);
      final referencesCurrentByTitle = currentTitleLower.isNotEmpty &&
          extractWikiLinkTitles(other.content).any((t) => t.toLowerCase() == currentTitleLower);
      if (referencesCurrentById || referencesCurrentByTitle) {
        incoming.add(other);
      }
    }
    return (outgoing: outgoing, incoming: incoming);
  }

  /// Extracts unique HTTP/HTTPS URLs from note content for Smart Read-Later cards.
  static List<String> extractUrls(String content) {
    final matches = RegExp(r'https?://[^\s\)\]>]+').allMatches(content);
    final seen = <String>{};
    final urls = <String>[];
    for (final m in matches) {
      final raw = m.group(0)?.replaceAll(RegExp(r'[.,;:!?]+$'), '') ?? '';
      if (raw.isNotEmpty && seen.add(raw)) {
        urls.add(raw);
      }
    }
    return urls;
  }

  static NoteCalloutType _parseCalloutType(String raw) {
    switch (raw.toUpperCase()) {
      case 'TIP':
        return NoteCalloutType.tip;
      case 'IMPORTANT':
        return NoteCalloutType.important;
      case 'WARNING':
        return NoteCalloutType.warning;
      case 'IDEA':
        return NoteCalloutType.idea;
      case 'CAUTION':
        return NoteCalloutType.caution;
      case 'NOTE':
      default:
        return NoteCalloutType.note;
    }
  }

  static ({IconData icon, Color accent, String label}) calloutVisual(
    NoteCalloutType type,
    Color primaryColor,
  ) {
    switch (type) {
      case NoteCalloutType.tip:
        return (
          icon: Icons.tips_and_updates_rounded,
          accent: const Color(0xFF4C9A9A),
          label: 'TIP',
        );
      case NoteCalloutType.important:
        return (
          icon: Icons.bookmark_added_rounded,
          accent: const Color(0xFF9C8CE0),
          label: 'IMPORTANT',
        );
      case NoteCalloutType.warning:
        return (
          icon: Icons.warning_amber_rounded,
          accent: const Color(0xFFD4A253),
          label: 'WARNING',
        );
      case NoteCalloutType.idea:
        return (
          icon: Icons.lightbulb_outline_rounded,
          accent: const Color(0xFFE2B75B),
          label: 'IDEA',
        );
      case NoteCalloutType.caution:
        return (
          icon: Icons.error_outline_rounded,
          accent: const Color(0xFFE06C75),
          label: 'CAUTION',
        );
      case NoteCalloutType.note:
        return (
          icon: Icons.info_outline_rounded,
          accent: primaryColor,
          label: 'NOTE',
        );
    }
  }

  static int _countCheckboxes(Iterable<String> rawLines) {
    final pattern = RegExp(r'^\s*(?:>\s*)?[-*+]\s+\[[ xX]\]');
    int count = 0;
    for (final line in rawLines) {
      if (pattern.hasMatch(line)) count++;
    }
    return count;
  }

  /// Parses Markdown into interleaved plain Markdown chunks, Obsidian callouts (`> [!TYPE]`),
  /// and collapsible toggles (`>>> Title ... <<<`), preserving sequential checkbox indices.
  static List<NoteContentBlock> parseStructuredBlocks(String content) {
    if (content.isEmpty) return const [];
    final lines = content.split('\n');
    final blocks = <NoteContentBlock>[];
    final plainBuffer = <String>[];
    final calloutHeaderRegex = RegExp(r'^\s*>\s*\[!([A-Za-z]+)\]\s*(.*)$');
    final toggleStartRegex = RegExp(r'^\s*>>>\s*(.+)$');
    final toggleEndRegex = RegExp(r'^\s*<<<\s*$');

    int globalCheckboxCount = 0;
    int toggleCounter = 0;

    void flushPlain() {
      if (plainBuffer.isEmpty) return;
      final body = plainBuffer.join('\n').trimRight();
      final count = _countCheckboxes(plainBuffer);
      if (body.trim().isNotEmpty) {
        blocks.add(
          NoteContentBlock.markdown(
            body,
            checkboxOffset: globalCheckboxCount,
          ),
        );
      }
      globalCheckboxCount += count;
      plainBuffer.clear();
    }

    int i = 0;
    while (i < lines.length) {
      final line = lines[i];

      // 1. Collapsible Toggle: `>>> Title` ... `<<<`
      final toggleMatch = toggleStartRegex.firstMatch(line);
      if (toggleMatch != null) {
        flushPlain();
        final title = toggleMatch.group(1)?.trim() ?? 'Details';
        final rawBodyLines = <String>[];
        i++;
        while (i < lines.length &&
            !toggleEndRegex.hasMatch(lines[i]) &&
            !toggleStartRegex.hasMatch(lines[i])) {
          rawBodyLines.add(lines[i]);
          i++;
        }
        if (i < lines.length && toggleEndRegex.hasMatch(lines[i])) {
          i++;
        }
        final count = _countCheckboxes(rawBodyLines);
        blocks.add(
          NoteContentBlock.toggle(
            title: title,
            body: rawBodyLines.join('\n').trim(),
            index: toggleCounter++,
            checkboxOffset: globalCheckboxCount,
          ),
        );
        globalCheckboxCount += count;
        continue;
      }

      // 2. Callout block: `> [!TIP] Optional Title` followed by `>`-prefixed lines
      final calloutMatch = calloutHeaderRegex.firstMatch(line);
      if (calloutMatch != null) {
        flushPlain();
        final type = _parseCalloutType(calloutMatch.group(1) ?? 'NOTE');
        final customTitle = (calloutMatch.group(2) ?? '').trim();
        final rawCalloutLines = <String>[];
        final cleanBodyLines = <String>[];
        i++;
        while (i < lines.length && lines[i].trimLeft().startsWith('>')) {
          rawCalloutLines.add(lines[i]);
          cleanBodyLines.add(lines[i].replaceFirst(RegExp(r'^\s*>\s?'), ''));
          i++;
        }
        final count = _countCheckboxes(rawCalloutLines);
        blocks.add(
          NoteContentBlock.callout(
            type: type,
            title: customTitle,
            body: cleanBodyLines.join('\n').trim(),
            checkboxOffset: globalCheckboxCount,
          ),
        );
        globalCheckboxCount += count;
        continue;
      }

      plainBuffer.add(line);
      i++;
    }

    flushPlain();
    return blocks;
  }

  /// Smart Note Templates for Knowledge Base creation and in-editor stamping.
  static const List<({
    String id,
    String label,
    NoteType type,
    String title,
    String body,
    List<String> tags,
  })> noteTemplates = [
    (
      id: 'meeting',
      label: 'Meeting',
      type: NoteType.standard,
      title: 'Meeting & Action Brief',
      body:
          '## Context & Attendees\n- \n\n> [!IMPORTANT] Key Decisions\n> - \n\n## Action Items\n- [ ] ',
      tags: ['meeting'],
    ),
    (
      id: 'book',
      label: 'Book / Course',
      type: NoteType.research,
      title: 'Book Summary',
      body:
          '> [!IDEA] Core Thesis\n> What is the main takeaway?\n\n>>> Chapter Highlights\n- \n<<<\n\n## How I Will Apply This\n- [ ] ',
      tags: ['reading', 'learning'],
    ),
    (
      id: 'sprint',
      label: 'Sprint Spec',
      type: NoteType.research,
      title: 'Sprint Specification',
      body:
          '## Objective\n\n\n> [!WARNING] Risks & Unknowns\n> - \n\n## Deliverables\n- [ ] \n\n>>> Technical Notes\n- \n<<<',
      tags: ['sprint', 'spec'],
    ),
    (
      id: 'quick',
      label: 'Quick Idea',
      type: NoteType.quickCapture,
      title: 'Spark Idea',
      body: '> [!TIP] Core Spark\n> \n\n## Next Test\n- [ ] ',
      tags: ['idea'],
    ),
    (
      id: 'project',
      label: 'Project Brief',
      type: NoteType.standard,
      title: 'Project Brief',
      body:
          '## Vision\n\n\n>>> Scope & Architecture\n- \n<<<\n\n## Milestones\n- [ ] ',
      tags: ['project'],
    ),
    (
      id: 'reflection',
      label: 'Reflection',
      type: NoteType.journal,
      title: 'Daily Reflection',
      body:
          '## Highlight\n\n\n> [!TIP] Lesson Learned\n> \n\n## Tomorrow\'s Priority\n- [ ] ',
      tags: ['journal'],
    ),
  ];

  /// Live `/` Slash Commands surfaced inside `NoteEditorView`.
  static const List<({
    String command,
    String label,
    String description,
    IconData icon,
    String snippet,
  })> slashCommands = [
    (
      command: 'tip',
      label: '/tip',
      description: 'Tip callout box',
      icon: Icons.tips_and_updates_rounded,
      snippet: '> [!TIP] Pro Tip\n> ',
    ),
    (
      command: 'important',
      label: '/important',
      description: 'Important callout',
      icon: Icons.bookmark_added_rounded,
      snippet: '> [!IMPORTANT] Key Point\n> ',
    ),
    (
      command: 'warning',
      label: '/warning',
      description: 'Warning callout',
      icon: Icons.warning_amber_rounded,
      snippet: '> [!WARNING] Watch Out\n> ',
    ),
    (
      command: 'idea',
      label: '/idea',
      description: 'Idea callout',
      icon: Icons.lightbulb_outline_rounded,
      snippet: '> [!IDEA] Spark\n> ',
    ),
    (
      command: 'toggle',
      label: '/toggle',
      description: 'Collapsible section',
      icon: Icons.unfold_more_rounded,
      snippet: '>>> Section Title\nWrite details here...\n<<<\n',
    ),
    (
      command: 'tasks',
      label: '/tasks',
      description: 'Action checklist',
      icon: Icons.check_box_outlined,
      snippet: '## Action Items\n- [ ] \n- [ ] ',
    ),
    (
      command: 'meeting',
      label: '/meeting',
      description: 'Meeting agenda block',
      icon: Icons.groups_outlined,
      snippet:
          '## Meeting Notes\n> [!IMPORTANT] Decisions\n> - \n\n## Action Items\n- [ ] ',
    ),
    (
      command: 'book',
      label: '/book',
      description: 'Book / study block',
      icon: Icons.menu_book_outlined,
      snippet:
          '> [!IDEA] Core Thesis\n> \n\n>>> Chapter Highlights\n- \n<<<\n',
    ),
    (
      command: 'sprint',
      label: '/sprint',
      description: 'Sprint & risks block',
      icon: Icons.rocket_launch_outlined,
      snippet:
          '## Sprint Goal\n\n\n> [!WARNING] Risks\n> - \n\n## Deliverables\n- [ ] ',
    ),
    (
      command: 'project',
      label: '/project',
      description: 'Project brief block',
      icon: Icons.architecture_outlined,
      snippet:
          '## Project Vision\n\n\n>>> Scope & Milestones\n- [ ] \n<<<\n',
    ),
    (
      command: 'code',
      label: '/code',
      description: 'Code fence',
      icon: Icons.code_rounded,
      snippet: '```\n\n```',
    ),
    (
      command: 'link',
      label: '/link',
      description: 'Wiki-link another note',
      icon: Icons.link_rounded,
      snippet: '[[',
    ),
  ];
}
