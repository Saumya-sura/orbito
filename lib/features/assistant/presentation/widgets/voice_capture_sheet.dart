import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/features/assistant/domain/services/voice_braindump_parser.dart';
import 'package:orbito/features/habits/data/repositories/habit_repository.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/knowledge_base/data/repositories/note_repository.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/shared/models/common_enums.dart';
import 'package:orbito/shared/widgets/calm_card.dart';
import 'package:orbito/shared/widgets/priority_chip.dart';
import 'package:orbito/core/services/jarvis_voice_service.dart';
import 'package:uuid/uuid.dart';

class VoiceCaptureSheet extends StatefulWidget {
  final Function() onItemsCommitted;

  const VoiceCaptureSheet({super.key, required this.onItemsCommitted});

  @override
  State<VoiceCaptureSheet> createState() => _VoiceCaptureSheetState();
}

class _VoiceCaptureSheetState extends State<VoiceCaptureSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  final TextEditingController _transcriptController = TextEditingController();
  bool _isListening = true;
  List<ParsedVoiceItem> _parsedItems = [];
  bool _isProcessing = false;

  final List<String> _exampleSpokenPhrases = [
    'Review PRs tomorrow at 10am urgent, also note down Redis caching architecture, and mark meditation as completed',
    'Submit tax report next Thursday p0, and remind me on Sunday to plan weekly goals',
    'Add habit morning walk daily, also buy groceries at 6pm today',
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    // Initial default prompt
    _transcriptController.text = _exampleSpokenPhrases[0];
    _analyzeTranscript(_transcriptController.text);
  }

  @override
  void dispose() {
    JarvisVoiceService().stopListening();
    _pulseController.dispose();
    _transcriptController.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await JarvisVoiceService().stopListening();
      if (mounted) setState(() => _isListening = false);
    } else {
      if (mounted) {
        setState(() {
          _isListening = true;
          _transcriptController.clear();
        });
      }
      await JarvisVoiceService().startListening(
        onResult: (words) {
          if (mounted) {
            setState(() {
              _transcriptController.text = words;
            });
            _analyzeTranscript(words);
          }
        },
        onFinal: (words) {
          if (mounted) {
            setState(() {
              _transcriptController.text = words;
              _isListening = false;
            });
            _analyzeTranscript(words);
          }
        },
      );
    }
  }

  void _analyzeTranscript(String text) {
    if (text.trim().isEmpty) {
      setState(() => _parsedItems = []);
      return;
    }
    final items = VoiceBraindumpParser.parseBraindump(text);
    setState(() {
      _parsedItems = items;
    });
  }

  Future<void> _commitAllItems() async {
    if (_parsedItems.isEmpty) return;

    setState(() => _isProcessing = true);
    final storage = sl<LocalStorageService>();
    final plannerRepo = sl<PlannerRepository>();
    final noteRepo = sl<NoteRepository>();

    for (final item in _parsedItems) {
      if (item.type == VoiceIntentType.task) {
        final dateStr = item.plannedDate != null
            ? DateFormat('yyyy-MM-dd').format(item.plannedDate!)
            : DateFormat('yyyy-MM-dd').format(DateTime.now());

        final task = TaskItem(
          id: const Uuid().v4(),
          title: item.title,
          plannedDate: dateStr,
          dueTime: item.dueTime,
          priority: item.priority,
          urlLink: item.urlLink,
          createdAt: DateTime.now(),
        );
        await plannerRepo.saveTask(task);
      } else if (item.type == VoiceIntentType.note) {
        final note = Note(
          id: const Uuid().v4(),
          title: item.title,
          content: item.details ?? item.rawTranscript,
          tags: const ['voice_capture'],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await noteRepo.saveNote(note);
      } else if (item.type == VoiceIntentType.habitCheckin) {
        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        final allHabits = storage.getAllHabits();
        final target = item.habitTargetName?.toLowerCase() ?? '';
        for (final h in allHabits) {
          final title = h['title']?.toString() ?? '';
          final habitId = h['id']?.toString() ?? '';
          if (habitId.isNotEmpty && title.toLowerCase().contains(target)) {
            if (sl.isRegistered<HabitRepository>()) {
              final existing = sl<HabitRepository>().getCompletion(habitId, today);
              if (existing == null) {
                await sl<HabitRepository>().toggleCompletion(
                  habitId: habitId,
                  dateStr: today,
                );
              }
            } else {
              await storage.saveCompletion(habitId, today, {
                'id': const Uuid().v4(),
                'habit_id': habitId,
                'completion_date': today,
                'status': 'completed',
                'completed_at': DateTime.now().toIso8601String(),
              });
            }
            break;
          }
        }
      } else if (item.type == VoiceIntentType.createHabit) {
        final now = DateTime.now();
        final habitId = const Uuid().v4();
        if (sl.isRegistered<HabitRepository>()) {
          await sl<HabitRepository>().saveHabit(
            Habit(
              id: habitId,
              title: item.title,
              frequencyType: FrequencyType.daily,
              startDate: now,
              createdAt: now,
            ),
          );
        } else {
          await storage.saveHabit(habitId, {
            'id': habitId,
            'title': item.title,
            'frequency_type': 'daily',
            'is_active': true,
            'start_date': now.toIso8601String(),
            'created_at': now.toIso8601String(),
          });
        }
      }
    }

    widget.onItemsCommitted();
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Committed ${_parsedItems.length} voice items to your system!',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? CalmColors.darkPrimary
        : CalmColors.lightPrimary;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.mic, color: primaryColor, size: 22),
                  const SizedBox(width: 8),
                  const Text(
                    'Voice Braindump & Capture',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Speak naturally. Orbito splits tasks, notes, habits, and check-ins automatically.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 16),

          // Calm Pulse Waveform
          Center(
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale = 1.0 + (_pulseController.value * 0.18);
                final alpha = 0.15 - (_pulseController.value * 0.08);

                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 80 * scale,
                      height: 80 * scale,
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: alpha),
                        shape: BoxShape.circle,
                      ),
                    ),
                    InkWell(
                      onTap: _toggleListening,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: _isListening ? primaryColor : Colors.grey,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: primaryColor.withValues(alpha: 0.3),
                              blurRadius: 12,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Icon(
                          _isListening ? Icons.mic : Icons.mic_off,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          // Speech Transcript Input Box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isDark
                  ? CalmColors.darkSurfaceInset
                  : CalmColors.lightSurfaceInset,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? CalmColors.darkBorder : CalmColors.lightBorder,
              ),
            ),
            child: TextField(
              controller: _transcriptController,
              maxLines: 2,
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                hintText: 'Spoken transcript appears here...',
              ),
              onChanged: _analyzeTranscript,
            ),
          ),
          const SizedBox(height: 10),

          // Quick Example Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _exampleSpokenPhrases.map((phrase) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(
                      phrase.length > 28
                          ? '${phrase.substring(0, 28)}...'
                          : phrase,
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () {
                      _transcriptController.text = phrase;
                      _analyzeTranscript(phrase);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // Parsed Items Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ACTIONABLE CARDS DETECTED (${_parsedItems.length})',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              if (_parsedItems.isNotEmpty)
                Text(
                  'Review before commit',
                  style: TextStyle(
                    fontSize: 11,
                    color: primaryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Parsed Items List
          Expanded(
            child: _parsedItems.isEmpty
                ? const Center(
                    child: Text(
                      'No actionable items parsed yet. Speak or select a preset.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: _parsedItems.length,
                    itemBuilder: (ctx, i) {
                      final item = _parsedItems[i];
                      return Dismissible(
                        key: ValueKey('voice_item_$i'),
                        onDismissed: (_) {
                          setState(() => _parsedItems.removeAt(i));
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: CalmCard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                _iconForType(item.type, primaryColor),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      if (item.plannedDate != null)
                                        Text(
                                          'Scheduled: ${DateFormat('EEE, MMM d').format(item.plannedDate!)}${item.dueTime != null ? " at ${item.dueTime}" : ""}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      if (item.details != null &&
                                          item.type == VoiceIntentType.note)
                                        Text(
                                          item.details!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (item.type == VoiceIntentType.task)
                                  PriorityChip(priority: item.priority),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Commit Action Bar
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _parsedItems.isEmpty || _isProcessing
                  ? null
                  : _commitAllItems,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _isProcessing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline, size: 20),
              label: Text(
                _isProcessing
                    ? 'Committing...'
                    : 'Commit ${_parsedItems.length} Items to System',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconForType(VoiceIntentType type, Color primaryColor) {
    switch (type) {
      case VoiceIntentType.task:
        return Icon(Icons.task_alt, color: primaryColor, size: 20);
      case VoiceIntentType.note:
        return const Icon(
          Icons.article_outlined,
          color: Colors.indigo,
          size: 20,
        );
      case VoiceIntentType.habitCheckin:
        return const Icon(Icons.check_circle, color: Colors.teal, size: 20);
      case VoiceIntentType.createHabit:
        return const Icon(
          Icons.spa_outlined,
          color: Colors.deepOrange,
          size: 20,
        );
    }
  }
}
