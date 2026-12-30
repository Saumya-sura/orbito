import 'package:flutter/material.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/assistant/domain/services/natural_language_parser.dart';
import 'package:orbito/features/assistant/domain/services/smart_url_metadata_service.dart';
import 'package:intl/intl.dart';
import 'voice_capture_sheet.dart';

class SmartCaptureBar extends StatefulWidget {
  final Function(String input) onSubmit;
  final DateTime? defaultDate;

  const SmartCaptureBar({
    super.key,
    required this.onSubmit,
    this.defaultDate,
  });

  @override
  State<SmartCaptureBar> createState() => _SmartCaptureBarState();
}

class _SmartCaptureBarState extends State<SmartCaptureBar> {
  final _controller = TextEditingController();
  ParsedTaskIntent? _previewIntent;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String val) {
    if (val.trim().length > 3) {
      setState(() {
        _previewIntent = NaturalLanguageParser.parse(
          val,
          defaultPlannedDate: widget.defaultDate,
        );
      });
    } else {
      setState(() {
        _previewIntent = null;
      });
    }
  }

  @override
  void didUpdateWidget(covariant SmartCaptureBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.defaultDate != widget.defaultDate &&
        _controller.text.trim().length > 3) {
      setState(() {
        _previewIntent = NaturalLanguageParser.parse(
          _controller.text,
          defaultPlannedDate: widget.defaultDate,
        );
      });
    }
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    widget.onSubmit(text);
    _controller.clear();
    setState(() => _previewIntent = null);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Input bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.auto_awesome, size: 17, color: primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: const InputDecoration(
                    hintText: 'Add task naturally: "Review PRs Fri 3pm p1"...',
                    border: InputBorder.none,
                    isDense: true,
                    hintStyle: TextStyle(fontSize: 13),
                  ),
                  onChanged: _onChanged,
                  onSubmitted: (_) => _submit(),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.mic, size: 19),
                color: primaryColor,
                tooltip: 'Voice Braindump',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                padding: EdgeInsets.zero,
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (ctx) => VoiceCaptureSheet(
                      onItemsCommitted: () => widget.onSubmit(''),
                    ),
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.arrow_upward, size: 18),
                color: primaryColor,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                padding: EdgeInsets.zero,
                onPressed: _submit,
              ),
            ],
          ),
        ),

        // Live Parsed Tags Preview
        if (_previewIntent != null) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chip(Icons.event, DateFormat('EEE, MMM d').format(_previewIntent!.plannedDate), primaryColor),
                if (_previewIntent!.dueTime != null) ...[
                  const SizedBox(width: 6),
                  _chip(Icons.schedule, _previewIntent!.dueTime!, Colors.blueGrey),
                ],
                const SizedBox(width: 6),
                _chip(Icons.flag, _previewIntent!.priority.displayName, Colors.amber),
                if (_previewIntent!.targetGoalTitle != null) ...[
                  const SizedBox(width: 6),
                  _chip(Icons.track_changes, 'Goal: ${_previewIntent!.targetGoalTitle}', primaryColor),
                ],
                if (_previewIntent!.urlLink != null) ...[
                  const SizedBox(width: 6),
                  _chip(
                    Icons.link,
                    '${SmartUrlMetadataService.analyzeUrl(_previewIntent!.urlLink!).cleanTitle} (${SmartUrlMetadataService.analyzeUrl(_previewIntent!.urlLink!).readingTimeLabel})',
                    Colors.indigo,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _chip(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
