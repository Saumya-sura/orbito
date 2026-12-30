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
import 'package:orbito/core/services/voice_speech_service.dart';
import 'package:uuid/uuid.dart';
import 'voice_modulation_bars.dart';

class VoiceCaptureSheet extends StatefulWidget {
  final Function() onItemsCommitted;
  final bool autoStartListening;

  const VoiceCaptureSheet({
    super.key,
    required this.onItemsCommitted,
    this.autoStartListening = false,
  });

  @override
  State<VoiceCaptureSheet> createState() => _VoiceCaptureSheetState();
}

class _VoiceCaptureSheetState extends State<VoiceCaptureSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  final TextEditingController _transcriptController = TextEditingController();
  bool _isListening = false;
  bool _manualStopRequested = false;
  String? _voiceError;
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

    if (widget.autoStartListening) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isListening) {
          _toggleListening();
        }
      });
    } else {
      // Initial default prompt
      _transcriptController.text = _exampleSpokenPhrases[0];
      _analyzeTranscript(_transcriptController.text);
    }
  }

  @override
  void dispose() {
    VoiceSpeechService().stopListening();
    _pulseController.dispose();
    _transcriptController.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      _manualStopRequested = true;
      await VoiceSpeechService().stopListening();
      if (mounted) {
        setState(() => _isListening = false);
        _analyzeTranscript(_transcriptController.text);
      }
    } else {
      _manualStopRequested = false;
      if (mounted) {
        setState(() {
          _isListening = true;
          _voiceError = null;
          _transcriptController.clear();
          _parsedItems = [];
        });
      }
      final started = await VoiceSpeechService().startListening(
        onResult: (words) {
          if (mounted) {
            setState(() {
              _voiceError = null;
              _transcriptController.value = TextEditingValue(
                text: words,
                selection: TextSelection.collapsed(offset: words.length),
              );
            });
            _analyzeTranscript(words);
          }
        },
        onFinal: (words) {
          if (mounted) {
            setState(() {
              _voiceError = null;
              _transcriptController.value = TextEditingValue(
                text: words,
                selection: TextSelection.collapsed(offset: words.length),
              );
              _isListening = false;
            });
            _analyzeTranscript(words);
          }
        },
        onStop: () {
          if (mounted && _isListening) {
            final hadSpeech = _transcriptController.text.trim().isNotEmpty;
            setState(() {
              _isListening = false;
              if (!hadSpeech && !_manualStopRequested && _voiceError == null) {
                _voiceError =
                    'No speech detected — tap the mic and speak clearly, or type / pick an example below.';
              }
            });
          }
        },
        onError: (err) {
          if (mounted) {
            setState(() {
              _isListening = false;
              _voiceError = err;
            });
          }
        },
      );
      if (!started && mounted && _isListening) {
        setState(() {
          _isListening = false;
          _voiceError ??=
              VoiceSpeechService().speechErrorNotifier.value ??
              'Microphone could not start. Check permissions or type below.';
        });
      }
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
              final existing = sl<HabitRepository>().getCompletion(
                habitId,
                today,
              );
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
    final mq = MediaQuery.of(context);
    final keyboardHeight = mq.viewInsets.bottom;
    final sheetHeight = (mq.size.height - keyboardHeight - 24).clamp(
      260.0,
      mq.size.height * 0.86,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardHeight),
      child: Material(
        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SizedBox(
          height: sheetHeight,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              mq.size.width < 380 ? 16 : 20,
              14,
              mq.size.width < 380 ? 16 : 20,
              14,
            ),
            child: SafeArea(
              top: false,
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
                  const SizedBox(height: 12),

                  // Header
                  Row(
                    children: [
                      Icon(Icons.mic, color: primaryColor, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Voice Braindump & Capture',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (keyboardHeight < 80) ...[
                            const Text(
                              'Speak naturally. Orbito splits tasks, notes, habits, and check-ins automatically.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Calm Pulse Waveform (reacts to live voice/mic modulation level)
                          Center(
                            child: AnimatedBuilder(
                              animation: Listenable.merge([
                                _pulseController,
                                VoiceSpeechService().voiceLevelNotifier,
                              ]),
                              builder: (context, child) {
                                final voiceLevel = VoiceSpeechService()
                                    .voiceLevelNotifier
                                    .value;
                                final scale = _isListening
                                    ? 1.0 +
                                          (_pulseController.value * 0.16) +
                                          (voiceLevel * 0.22)
                                    : 1.0 + (_pulseController.value * 0.12);
                                final alpha = _isListening
                                    ? (0.24 +
                                              (voiceLevel * 0.18) -
                                              (_pulseController.value * 0.08))
                                          .clamp(0.1, 0.5)
                                    : 0.14 - (_pulseController.value * 0.06);
                                final activeColor = _isListening
                                    ? Colors.redAccent
                                    : primaryColor;

                                return Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      width:
                                          (keyboardHeight > 80 ? 54 : 80) *
                                          scale,
                                      height:
                                          (keyboardHeight > 80 ? 54 : 80) *
                                          scale,
                                      decoration: BoxDecoration(
                                        color: activeColor.withValues(
                                          alpha: alpha,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    Semantics(
                                      button: true,
                                      label: _isListening
                                          ? 'Stop voice capture'
                                          : 'Start voice capture',
                                      child: InkWell(
                                        onTap: _toggleListening,
                                        customBorder: const CircleBorder(),
                                        child: Container(
                                          width: keyboardHeight > 80 ? 44 : 58,
                                          height: keyboardHeight > 80 ? 44 : 58,
                                          decoration: BoxDecoration(
                                            color: _isListening
                                                ? Colors.redAccent
                                                : primaryColor.withValues(
                                                    alpha: 0.16,
                                                  ),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: activeColor.withValues(
                                                alpha: 0.55,
                                              ),
                                              width: 1.5,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: activeColor.withValues(
                                                  alpha: _isListening
                                                      ? 0.42
                                                      : 0.18,
                                                ),
                                                blurRadius: _isListening
                                                    ? 16 + (voiceLevel * 10)
                                                    : 10,
                                                spreadRadius: _isListening
                                                    ? 3 + (voiceLevel * 2)
                                                    : 1,
                                              ),
                                            ],
                                          ),
                                          child: Icon(
                                            _isListening
                                                ? Icons.mic
                                                : Icons.mic_none,
                                            color: _isListening
                                                ? Colors.white
                                                : primaryColor,
                                            size: keyboardHeight > 80 ? 22 : 26,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: _isListening
                                ? AnimatedBuilder(
                                    animation: Listenable.merge([
                                      _pulseController,
                                      VoiceSpeechService().voiceLevelNotifier,
                                    ]),
                                    builder: (context, _) {
                                      return Column(
                                        children: [
                                          VoiceModulationBars(
                                            level: VoiceSpeechService()
                                                .voiceLevelNotifier
                                                .value,
                                            phase: _pulseController.value,
                                            active: true,
                                            color: Colors.redAccent,
                                            barCount: 9,
                                            maxHeight: 16,
                                          ),
                                          const SizedBox(height: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.redAccent
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: Colors.redAccent
                                                    .withValues(alpha: 0.45),
                                              ),
                                            ),
                                            child: const Text(
                                              'Listening... speak naturally (tap mic to stop)',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.redAccent,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  )
                                : Text(
                                    'Tap mic to dictate',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isDark
                                          ? Colors.white54
                                          : Colors.black45,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 10),

                          // Speech Transcript Input Box
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? CalmColors.darkSurfaceInset
                                  : CalmColors.lightSurfaceInset,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isDark
                                    ? CalmColors.darkBorder
                                    : CalmColors.lightBorder,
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

                          if (_voiceError != null) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.amber.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                _voiceError!,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark
                                      ? Colors.amberAccent
                                      : Colors.amber.shade900,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],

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
                          const SizedBox(height: 12),

                          // Parsed Items Header
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'ACTIONABLE CARDS DETECTED (${_parsedItems.length})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                              if (_parsedItems.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Text(
                                  'Review',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: primaryColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Parsed Items List
                          if (_parsedItems.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: Text(
                                  'No actionable items parsed yet. Speak or select a preset.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            )
                          else
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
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
                                                    item.type ==
                                                        VoiceIntentType.note)
                                                  Text(
                                                    item.details!,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.grey,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          if (item.type == VoiceIntentType.task)
                                            PriorityChip(
                                              priority: item.priority,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),

                  // Commit Action Bar
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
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
            ),
          ),
        ),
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
