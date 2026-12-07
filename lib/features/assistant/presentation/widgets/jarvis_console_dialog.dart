import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/focus_session_controller.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/features/assistant/data/repositories/assistant_repository.dart';
import 'package:orbito/features/assistant/domain/services/jarvis_protocol_engine.dart';
import 'package:orbito/features/focus/data/repositories/focus_repository.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/domain/services/focus_gamification_engine.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/habits/domain/services/streak_calculator.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/habits/data/repositories/habit_repository.dart';
import 'package:orbito/features/knowledge_base/data/repositories/note_repository.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/goals/data/repositories/goal_repository.dart';
import 'package:orbito/shared/models/common_enums.dart';
import 'package:orbito/core/services/jarvis_voice_service.dart';
import 'package:uuid/uuid.dart';
import 'jarvis_focus_sprint_dialog.dart';
import 'voice_modulation_bars.dart';

class JarvisConsoleDialog extends StatefulWidget {
  final VoidCallback onStateModified;
  final bool autoStartListening;

  const JarvisConsoleDialog({
    super.key,
    required this.onStateModified,
    this.autoStartListening = false,
  });

  @override
  State<JarvisConsoleDialog> createState() => _JarvisConsoleDialogState();
}

class _JarvisConsoleDialogState extends State<JarvisConsoleDialog> with TickerProviderStateMixin {
  late AnimationController _rotationController;
  late AnimationController _pulseController;
  final TextEditingController _commandController = TextEditingController();

  late String _currentDialogue =
      'At your service, ${AppPreferencesController().displayName}. Systems online. Ready for command.';
  JarvisReadinessReport? _telemetryReport;
  FocusStatsSummary? _focusSummary;
  bool _isProcessing = false;
  bool _isVoiceOutputEnabled = true;
  bool _isListening = false;
  bool _isHandsFreeAmbient = false;
  bool _showModulationPanel = false;
  String? _voiceStatusBanner;
  final List<({String label, Future<void> Function() revert})> _undoStack = [];

  final List<String> _quickProtocols = [
    'System telemetry status',
    'Can I finish on time today?',
    'Start 25 minute pomodoro on deep craft',
    'Add task review weekly plan tomorrow 10am high',
    'Wrap up the day & stage tomorrow',
  ];

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    _refreshTelemetry();

    if (widget.autoStartListening) {
      _currentDialogue =
          'At your service, ${AppPreferencesController().displayName}. Listening for your voice command...';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isListening) {
          _toggleListening();
        }
      });
    } else {
      // Initialize TTS and speak initial greeting if voice output is enabled
      JarvisVoiceService().init().then((_) {
        if (_isVoiceOutputEnabled && mounted && !_isListening) {
          JarvisVoiceService().speak(_currentDialogue);
        }
      });
    }
  }

  @override
  void dispose() {
    JarvisVoiceService().stopAmbientMode();
    JarvisVoiceService().stop();
    JarvisVoiceService().stopListening();
    _rotationController.dispose();
    _pulseController.dispose();
    _commandController.dispose();
    super.dispose();
  }

  Future<void> _toggleHandsFreeAmbient() async {
    if (_isHandsFreeAmbient) {
      await JarvisVoiceService().stopAmbientMode();
      if (mounted) {
        setState(() {
          _isHandsFreeAmbient = false;
          _voiceStatusBanner = null;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _isHandsFreeAmbient = true;
          _isVoiceOutputEnabled = true;
          _voiceStatusBanner = null;
        });
      }
      final started = await JarvisVoiceService().startAmbientMode(
        onCommandReceived: (command) {
          if (mounted) {
            _executeCommand(command);
          }
        },
        onWakeWordDetected: () {
          if (mounted) {
            setState(() {
              _voiceStatusBanner = null;
              _currentDialogue =
                  'Wake word detected. Listening for command, ${AppPreferencesController().displayName}...';
            });
          }
        },
        onError: (err) {
          if (mounted) {
            setState(() {
              _voiceStatusBanner = err;
            });
          }
        },
      );
      if (!started && mounted) {
        setState(() {
          _isHandsFreeAmbient = false;
          _voiceStatusBanner = JarvisVoiceService().speechErrorNotifier.value ??
              'Hands-free voice could not start. Check mic permission or browser support.';
          _currentDialogue = _voiceStatusBanner!;
        });
        return;
      }
      if (mounted && _isVoiceOutputEnabled) {
        JarvisVoiceService().speak('Hands-free desk mode activated. I am listening for "Hey Jarvis".');
      }
    }
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      final spoken = _commandController.text.trim();
      await JarvisVoiceService().stopListening();
      if (mounted) {
        setState(() {
          _isListening = false;
        });
        if (spoken.isNotEmpty) {
          _executeCommand(spoken);
        }
      }
    } else {
      if (mounted) {
        setState(() {
          _isListening = true;
          _voiceStatusBanner = null;
        });
      }
      await JarvisVoiceService().startListening(
        onResult: (words) {
          if (mounted) {
            setState(() {
              _commandController.value = TextEditingValue(
                text: words,
                selection: TextSelection.collapsed(offset: words.length),
              );
            });
          }
        },
        onFinal: (words) {
          if (mounted) {
            setState(() {
              _commandController.value = TextEditingValue(
                text: words,
                selection: TextSelection.collapsed(offset: words.length),
              );
              _isListening = false;
            });
            if (words.trim().isNotEmpty) {
              _executeCommand(words);
            }
          }
        },
        onStop: () {
          if (mounted && _isListening) {
            setState(() => _isListening = false);
          }
        },
        onError: (err) {
          if (mounted) {
            setState(() {
              _isListening = false;
              _voiceStatusBanner = err;
              _currentDialogue = err;
            });
          }
        },
      );
    }
  }

  void _refreshTelemetry() {
    final storage = sl<LocalStorageService>();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final habits = storage.getAllHabits().map((h) => Habit.fromMap(h)).toList();
    final completions = storage.getCompletionsForDate(today).map((c) => HabitCompletion.fromMap(c)).toList();
    final tasks = storage.getTasksForDate(today).map((t) => TaskItem.fromMap(t)).toList();
    final morning = storage.getMorningStartup(today);
    final evening = storage.getEveningShutdown(today);
    final focusSessions = sl.isRegistered<FocusRepository>()
        ? sl<FocusRepository>().getAllSessions()
        : <FocusSession>[];
    final focusSummary = FocusAnalyticsEngine.summarize(sessions: focusSessions);

    final report = JarvisProtocolEngine.computeReadinessIndex(
      userName: AppPreferencesController().displayName,
      todayTasks: tasks,
      scheduledHabits: habits,
      todayCompletions: completions,
      isMorningDone: morning?['is_completed'] == true,
      isEveningDone: evening?['is_completed'] == true,
      focusSessions: focusSessions,
    );

    setState(() {
      _telemetryReport = report;
      _focusSummary = focusSummary;
    });
  }

  Future<void> _executeCommand(String command) async {
    final clean = command.trim();
    if (clean.isEmpty) return;

    setState(() {
      _isProcessing = true;
      _commandController.clear();
    });

    final storage = sl<LocalStorageService>();
    final plannerRepo = sl<PlannerRepository>();
    final habitRepo = sl<HabitRepository>();
    final noteRepo = sl<NoteRepository>();
    final goalRepo = sl<GoalRepository>();

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final habits = habitRepo.getHabits();
    final completions = storage.getCompletionsForDate(today).map((c) => HabitCompletion.fromMap(c)).toList();
    final tasks = plannerRepo.getTasksForDate(today);
    final notes = noteRepo.getAllNotes();
    final goals = goalRepo.getAllGoals();
    final morning = storage.getMorningStartup(today);
    final evening = storage.getEveningShutdown(today);
    final focusSessions = sl.isRegistered<FocusRepository>()
        ? sl<FocusRepository>().getAllSessions()
        : <FocusSession>[];

    final allCompletions = storage.getAllCompletions().map((c) => HabitCompletion.fromMap(c)).toList();
    final streaks = <String, int>{};
    for (final h in habits) {
      final habitComps = allCompletions.where((c) => c.habitId == h.id).toList();
      streaks[h.id] = StreakCalculator.calculateCurrentStreak(
        habit: h,
        completions: habitComps,
      );
    }

    final activeUser = AppPreferencesController().displayName;
    final response = JarvisProtocolEngine.processCommand(
      input: clean,
      userName: activeUser,
      tasks: tasks,
      habits: habits,
      completions: completions,
      notes: notes,
      goals: goals,
      focusSessions: focusSessions,
      streaks: streaks,
      isMorningDone: morning?['is_completed'] == true,
      isEveningDone: evening?['is_completed'] == true,
    );

    String finalDialogue = response.spokenDialogue;

    // Side effects & reversible Undo history based on command
    if (response.actionType == JarvisActionType.undoLastAction) {
      if (_undoStack.isEmpty) {
        finalDialogue = 'No recent action in this session to undo, $activeUser.';
      } else {
        final undoEntry = _undoStack.removeLast();
        await undoEntry.revert();
        finalDialogue = 'Reverted last action: ${undoEntry.label}.';
        widget.onStateModified();
      }
    } else if (response.actionType == JarvisActionType.createTask) {
      final rawInput = response.metadata['rawInput'] as String? ?? clean;
      if (sl.isRegistered<AssistantRepository>()) {
        final created = await sl<AssistantRepository>().createFromNaturalLanguage(rawInput);
        _undoStack.add((
          label: 'Created task "${created.title}"',
          revert: () => plannerRepo.deleteTask(created.id),
        ));
        finalDialogue = 'Added task "${created.title}" (${created.plannedDate}), $activeUser.';
      } else {
        final newTask = TaskItem(
          id: const Uuid().v4(),
          title: rawInput,
          plannedDate: today,
          createdAt: DateTime.now(),
        );
        await plannerRepo.saveTask(newTask);
        _undoStack.add((
          label: 'Created task "${newTask.title}"',
          revert: () => plannerRepo.deleteTask(newTask.id),
        ));
      }
      widget.onStateModified();
    } else if (response.actionType == JarvisActionType.completeTask) {
      final taskId = response.metadata['taskId'] as String?;
      if (taskId != null) {
        final match = tasks.firstWhere((t) => t.id == taskId);
        final previousStatus = match.status;
        final previousCompletedAt = match.completedAt;
        await plannerRepo.saveTask(
          match.copyWith(status: TaskStatus.completed, completedAt: DateTime.now()),
        );
        _undoStack.add((
          label: 'Completed "${match.title}"',
          revert: () => plannerRepo.saveTask(
            match.copyWith(status: previousStatus, completedAt: previousCompletedAt),
          ),
        ));
        widget.onStateModified();
      }
    } else if (response.actionType == JarvisActionType.createQuickNote) {
      final title = response.metadata['title'] as String? ?? 'Voice Note';
      final content = response.metadata['content'] as String? ?? clean;
      final now = DateTime.now();
      final note = Note(
        id: const Uuid().v4(),
        title: title,
        content: content,
        createdAt: now,
        updatedAt: now,
      );
      await noteRepo.saveNote(note);
      _undoStack.add((
        label: 'Saved note "$title"',
        revert: () => noteRepo.deleteNote(note.id),
      ));
      widget.onStateModified();
    } else if (response.actionType == JarvisActionType.startFocusDirect) {
      final modeStr = response.metadata['mode'] as String? ?? 'pomodoro';
      final subModeStr = response.metadata['subMode'] as String? ?? 'pomodoroCycle';
      final mins = (response.metadata['minutes'] as int?) ?? 25;
      final taskTitle = response.metadata['taskTitle'] as String? ?? 'Focused Session';
      final focusCtrl = FocusSessionController();

      if (modeStr == 'customOwn') {
        focusCtrl.startCustomOwn(
          subMode: FocusSubMode.fromString(subModeStr),
          customMinutes: mins,
          category: 'Deep Work',
          taskTitle: taskTitle,
        );
      } else {
        focusCtrl.startPomodoro(
          focusMinutes: mins,
          breakMinutes: 5,
          rounds: 1,
          category: 'Deep Work',
          taskTitle: taskTitle,
        );
      }

      if (mounted) {
        if (_isVoiceOutputEnabled) {
          JarvisVoiceService().speak(finalDialogue);
        }
        Navigator.pop(context);
        context.go('/focus?mode=$modeStr');
        return;
      }
    } else if (response.actionType == JarvisActionType.clearTheDecks) {
      final tomorrowStr = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 1)));
      final movedSnapshots = <TaskItem>[];
      for (final t in tasks) {
        if (!t.isCompleted && !t.isTopPriority && t.priority != Priority.urgent) {
          movedSnapshots.add(t);
          final updated = t.copyWith(plannedDate: tomorrowStr, postponedCount: t.postponedCount + 1);
          await plannerRepo.saveTask(updated);
        }
      }
      if (movedSnapshots.isNotEmpty) {
        _undoStack.add((
          label: 'Swept ${movedSnapshots.length} task(s) to tomorrow',
          revert: () async {
            for (final prev in movedSnapshots) {
              await plannerRepo.saveTask(prev);
            }
          },
        ));
      }
      widget.onStateModified();
    } else if (response.actionType == JarvisActionType.standDown) {
      await storage.saveEveningShutdown(today, {
        'id': const Uuid().v4(),
        'routine_date': today,
        'is_completed': true,
        'completed_at': DateTime.now().toIso8601String(),
      });
      widget.onStateModified();
    } else if (response.actionType == JarvisActionType.eveningDebriefAndStaging) {
      final tomorrowStr = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 1)));
      for (final t in tasks) {
        if (!t.isCompleted && !t.isTopPriority && t.priority != Priority.urgent) {
          final updated = t.copyWith(plannedDate: tomorrowStr, postponedCount: t.postponedCount + 1);
          await plannerRepo.saveTask(updated);
        }
      }
      final staged = response.metadata['staged'] as List<dynamic>? ?? [];
      for (final s in staged) {
        final title = s.toString();
        for (final t in tasks) {
          if (t.title == title) {
            final updated = t.copyWith(plannedDate: tomorrowStr, isTopPriority: true);
            await plannerRepo.saveTask(updated);
            break;
          }
        }
      }
      await storage.saveEveningShutdown(today, {
        'id': const Uuid().v4(),
        'routine_date': today,
        'is_completed': true,
        'completed_at': DateTime.now().toIso8601String(),
      });
      widget.onStateModified();
    } else if (response.actionType == JarvisActionType.collisionWarning && clean.toLowerCase().contains('resolve')) {
      final taskTitle = response.metadata['taskToDefer'] as String?;
      if (taskTitle != null) {
        final tomorrowStr = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 1)));
        for (final t in tasks) {
          if (t.title == taskTitle) {
            final updated = t.copyWith(plannedDate: tomorrowStr, postponedCount: t.postponedCount + 1);
            await plannerRepo.saveTask(updated);
            break;
          }
        }
        widget.onStateModified();
      }
    } else if (response.actionType == JarvisActionType.cognitiveDebtAudit && response.metadata['isPurged'] == true) {
      final somedayStr = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 30)));
      for (final t in tasks) {
        if (!t.isCompleted && t.postponedCount >= 3) {
          final updated = t.copyWith(plannedDate: somedayStr, priority: Priority.low, isTopPriority: false);
          await plannerRepo.saveTask(updated);
        }
      }
      widget.onStateModified();
    } else if (response.actionType == JarvisActionType.habitCheckin) {
      final habitName = response.metadata['habit'] as String?;
      if (habitName != null) {
        for (final h in habits) {
          if (h.title == habitName) {
            final existing = habitRepo.getCompletion(h.id, today);
            if (existing == null) {
              await habitRepo.toggleCompletion(habitId: h.id, dateStr: today);
              _undoStack.add((
                label: 'Logged habit "${h.title}"',
                revert: () => habitRepo.toggleCompletion(habitId: h.id, dateStr: today),
              ));
            }
            break;
          }
        }
      }
      widget.onStateModified();
    } else if (response.actionType == JarvisActionType.initiateFocus) {
      final taskTitle = response.metadata['taskTitle'] as String? ?? 'Deep Work Focus Sprint';
      if (mounted) {
        Navigator.pop(context);
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => JarvisFocusSprintDialog(
            taskTitle: taskTitle,
            sprintMinutes: 45,
          ),
        );
        return;
      }
    } else if (response.actionType == JarvisActionType.launchFocusCentre) {
      final mode = response.metadata['mode'] as String? ?? 'centre';
      if (mounted) {
        if (_isVoiceOutputEnabled) {
          JarvisVoiceService().speak(finalDialogue);
        }
        Navigator.pop(context);
        context.go('/focus?mode=$mode');
        return;
      }
    }

    _refreshTelemetry();

    setState(() {
      _currentDialogue = finalDialogue;
      _isProcessing = false;
    });

    if (_isVoiceOutputEnabled) {
      if (_isHandsFreeAmbient) {
        JarvisVoiceService().armFollowUpWindow();
      }
      JarvisVoiceService().speak(finalDialogue);
    }
  }

  @override
  Widget build(BuildContext context) {
    const obsidianBg = Color(0xFF0F1210);
    const luminousSage = Color(0xFF8EAA97);
    const forestAccent = Color(0xFF3D5A45);
    final viewportSize = MediaQuery.sizeOf(context);
    final isCompactViewport = viewportSize.height < 740 || viewportSize.width < 520;
    final isNarrowWidth = viewportSize.width < 430;
    final reactorBoxSize = isCompactViewport ? 132.0 : 190.0;
    final outerRingSize = isCompactViewport ? 124.0 : 180.0;
    final innerRingSize = isCompactViewport ? 96.0 : 140.0;
    final coreSize = isCompactViewport ? 58.0 : 80.0;

    return Scaffold(
      backgroundColor: obsidianBg,
      body: SafeArea(
        child: Column(
          children: [
            // Top HUD Bar
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isNarrowWidth ? 12 : 20,
                vertical: isCompactViewport ? 8 : 12,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: luminousSage,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: luminousSage, blurRadius: 8, spreadRadius: 2),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            isNarrowWidth ? 'JARVIS CONSOLE' : 'JARVIS CONSOLE // ORBITO OS',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: luminousSage,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_undoStack.isNotEmpty)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          icon: const Icon(Icons.undo, color: Color(0xFFD4A253), size: 18),
                          tooltip: 'Undo: ${_undoStack.last.label}',
                          onPressed: () => _executeCommand('undo'),
                        ),
                      // Hands-Free Desk Ambient Mode Pill
                      InkWell(
                        onTap: _toggleHandsFreeAmbient,
                        borderRadius: BorderRadius.circular(16),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          padding: EdgeInsets.symmetric(
                            horizontal: isNarrowWidth ? 8 : 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _isHandsFreeAmbient
                                ? luminousSage.withValues(alpha: 0.22)
                                : Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _isHandsFreeAmbient ? luminousSage : Colors.white24,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isHandsFreeAmbient ? Icons.hearing : Icons.hearing_disabled,
                                size: 13,
                                color: _isHandsFreeAmbient ? luminousSage : Colors.grey,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _isHandsFreeAmbient
                                    ? (isNarrowWidth ? 'AMBIENT ON' : 'HEY JARVIS: ON')
                                    : (isNarrowWidth ? 'AMBIENT OFF' : 'HEY JARVIS: OFF'),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color: _isHandsFreeAmbient ? luminousSage : Colors.grey,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        icon: Icon(
                          Icons.tune,
                          color: _showModulationPanel ? luminousSage : Colors.white70,
                          size: 19,
                        ),
                        tooltip: 'Voice Modulation (Pitch & Speed)',
                        onPressed: () {
                          setState(() => _showModulationPanel = !_showModulationPanel);
                        },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        icon: Icon(
                          _isVoiceOutputEnabled ? Icons.volume_up : Icons.volume_off,
                          color: _isVoiceOutputEnabled ? luminousSage : Colors.grey,
                          size: 19,
                        ),
                        tooltip: _isVoiceOutputEnabled ? 'Mute Voice Output' : 'Enable Voice Output',
                        onPressed: () {
                          setState(() {
                            _isVoiceOutputEnabled = !_isVoiceOutputEnabled;
                            if (!_isVoiceOutputEnabled) {
                              JarvisVoiceService().stop();
                            }
                          });
                        },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        icon: const Icon(Icons.close, color: Colors.white70, size: 21),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (_showModulationPanel) _buildModulationDrawer(luminousSage),

            // Middle Content: Reactor Animation & Telemetry
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: isNarrowWidth ? 16 : 24, vertical: 4),
                child: Column(
                  children: [
                    SizedBox(height: isCompactViewport ? 4 : 10),

                    // Luminous Reactor Core Animation (modulated live by voice/mic level)
                    Center(
                      child: SizedBox(
                        width: reactorBoxSize,
                        height: reactorBoxSize,
                        child: AnimatedBuilder(
                          animation: Listenable.merge([
                            _rotationController,
                            _pulseController,
                            JarvisVoiceService().voiceLevelNotifier,
                            JarvisVoiceService().speakingNotifier,
                          ]),
                          builder: (context, child) {
                            final pulse = _pulseController.value;
                            final angle = _rotationController.value * 2 * math.pi;
                            final voiceLevel = JarvisVoiceService().voiceLevelNotifier.value;
                            final isSpeakingNow = JarvisVoiceService().speakingNotifier.value;
                            final isAudioActive = _isListening || isSpeakingNow || _isHandsFreeAmbient;
                            final reactiveColor = _isListening ? Colors.redAccent : luminousSage;

                            return Stack(
                              alignment: Alignment.center,
                              children: [
                                // Outer rotating orbital ring
                                Transform.rotate(
                                  angle: angle,
                                  child: Container(
                                    width: outerRingSize + (pulse * 8) + (voiceLevel * 18),
                                    height: outerRingSize + (pulse * 8) + (voiceLevel * 18),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: reactiveColor.withValues(
                                          alpha: isAudioActive ? (0.3 + voiceLevel * 0.45).clamp(0.3, 0.85) : 0.25,
                                        ),
                                        width: isAudioActive ? (1.5 + voiceLevel * 1.5) : 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                                // Counter-rotating segmented ring
                                Transform.rotate(
                                  angle: -angle * (1.5 + voiceLevel * 0.8),
                                  child: Container(
                                    width: innerRingSize + (voiceLevel * 10),
                                    height: innerRingSize + (voiceLevel * 10),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: (_isListening ? Colors.redAccent : forestAccent).withValues(
                                          alpha: isAudioActive ? 0.68 : 0.5,
                                        ),
                                        width: 2.5,
                                      ),
                                    ),
                                  ),
                                ),
                                // Inner glowing core
                                Container(
                                  width: coreSize + (voiceLevel * 8),
                                  height: coreSize + (voiceLevel * 8),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: (_isListening ? Colors.redAccent : forestAccent)
                                        .withValues(alpha: _isListening ? 0.35 : 0.4),
                                    boxShadow: [
                                      BoxShadow(
                                        color: reactiveColor.withValues(
                                          alpha: (0.32 + (pulse * 0.18) + (voiceLevel * 0.3)).clamp(0.25, 0.9),
                                        ),
                                        blurRadius: 22 + (voiceLevel * 18),
                                        spreadRadius: 4 + (voiceLevel * 5),
                                      ),
                                    ],
                                  ),
                                  child: Center(
                                    child: Icon(
                                      _isProcessing
                                          ? Icons.memory
                                          : _isListening
                                              ? Icons.mic
                                              : Icons.graphic_eq,
                                      color: Colors.white,
                                      size: isCompactViewport ? 24 : 32,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    // Live Voice Modulation Visualizer Strip
                    AnimatedBuilder(
                      animation: Listenable.merge([
                        _pulseController,
                        JarvisVoiceService().voiceLevelNotifier,
                        JarvisVoiceService().speakingNotifier,
                      ]),
                      builder: (context, _) {
                        final level = JarvisVoiceService().voiceLevelNotifier.value;
                        final isSpeakingNow = JarvisVoiceService().speakingNotifier.value;
                        final showMeter = _isListening || isSpeakingNow || level > 0.02;
                        if (!showMeter) return const SizedBox.shrink();

                        final color = _isListening ? Colors.redAccent : luminousSage;
                        final statusLabel = _isListening
                            ? 'MIC MODULATION ACTIVE'
                            : 'VOCAL MODULATION ACTIVE';

                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Column(
                            children: [
                              VoiceModulationBars(
                                level: level,
                                phase: _pulseController.value,
                                active: true,
                                color: color,
                                barCount: 11,
                                maxHeight: 22,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                statusLabel,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    // Ambient Hands-Free Status Badge
                    if (_isHandsFreeAmbient) ...[
                      const SizedBox(height: 12),
                      ValueListenableBuilder<JarvisAmbientState>(
                        valueListenable: JarvisVoiceService().ambientStateNotifier,
                        builder: (context, state, _) {
                          String label = 'STANDBY';
                          Color color = Colors.grey;
                          IconData icon = Icons.mic_none;
                          if (state == JarvisAmbientState.listeningForWake) {
                            label = 'LISTENING FOR "HEY JARVIS"...';
                            color = luminousSage;
                            icon = Icons.hearing;
                          } else if (state == JarvisAmbientState.listeningForCommand) {
                            label = '"HEY JARVIS" HEARD // SPEAK COMMAND';
                            color = const Color(0xFFFFB74D);
                            icon = Icons.mic;
                          } else if (state == JarvisAmbientState.processing) {
                            label = 'EXECUTING PROTOCOL...';
                            color = Colors.lightBlueAccent;
                            icon = Icons.hourglass_top;
                          } else if (state == JarvisAmbientState.speaking) {
                            label = 'JARVIS TRANSMITTING VOCAL RESPONSE';
                            color = const Color(0xFF66BB6A);
                            icon = Icons.volume_up;
                          }

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: color.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(icon, size: 13, color: color),
                                const SizedBox(width: 8),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: color,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      ValueListenableBuilder<String>(
                        valueListenable: JarvisVoiceService().liveTranscriptNotifier,
                        builder: (context, transcript, _) {
                          if (transcript.isEmpty) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '"$transcript"',
                              style: const TextStyle(
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                                color: Color(0xFFB0C4B8),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        },
                      ),
                    ],
                    if (_isListening && !_isHandsFreeAmbient) ...[
                      const SizedBox(height: 10),
                      ValueListenableBuilder<String>(
                        valueListenable: JarvisVoiceService().liveTranscriptNotifier,
                        builder: (context, transcript, _) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.35)),
                            ),
                            child: Text(
                              transcript.isEmpty
                                  ? 'Listening... speak your command now'
                                  : 'Heard: "$transcript"',
                              style: const TextStyle(fontSize: 11, color: Colors.white),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        },
                      ),
                    ],
                    if (_voiceStatusBanner != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.amber.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          _voiceStatusBanner!,
                          style: const TextStyle(fontSize: 11, color: Colors.amberAccent),
                        ),
                      ),
                    ],
                    SizedBox(height: isCompactViewport ? 12 : 16),

                    // Live Jarvis Spoken Dialogue Box
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(isCompactViewport ? 14 : 18),
                      decoration: BoxDecoration(
                        color: const Color(0xFF161C18),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: luminousSage.withValues(alpha: 0.4),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: luminousSage.withValues(alpha: 0.08),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.shield_outlined, color: luminousSage, size: 14),
                              const SizedBox(width: 6),
                              Text(
                                'J.A.R.V.I.S. PROTOCOL VOCAL RESPONSE',
                                style: TextStyle(
                                  color: luminousSage.withValues(alpha: 0.9),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _currentDialogue,
                            style: const TextStyle(
                              color: Color(0xFFE8EFEA),
                              fontSize: 13,
                              height: 1.5,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: isCompactViewport ? 12 : 18),

                    // Telemetry HUD Matrix Cards
                    if (_telemetryReport != null)
                      Row(
                        children: [
                          // Readiness Dial Card
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF131815),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('READINESS INDEX', style: TextStyle(color: Colors.grey, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1)),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${_telemetryReport!.overallScore}%',
                                    style: const TextStyle(color: luminousSage, fontSize: 24, fontWeight: FontWeight.bold),
                                  ),
                                  Text(_telemetryReport!.statusGrade, style: const TextStyle(color: Colors.grey, fontSize: 10)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Workload Telemetry Card
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF131815),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('FOCUS CAPACITY', style: TextStyle(color: Colors.grey, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1)),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${_telemetryReport!.workloadHours.toStringAsFixed(1)}h',
                                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                                  ),
                                  Text('Target: ${_telemetryReport!.capacityHours}h baseline', style: const TextStyle(color: Colors.grey, fontSize: 10)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (_focusSummary != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131815),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: luminousSage.withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'FOCUS LOG // DAY • WEEK • MONTH',
                                    style: TextStyle(color: Colors.grey, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${_focusSummary!.today.formattedDuration}  •  ${_focusSummary!.thisWeek.formattedDuration}  •  ${_focusSummary!.thisMonth.formattedDuration}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    'Rank: ${_focusSummary!.rankProfile.rankTitle} (${_focusSummary!.rankProfile.totalXp} XP)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: luminousSage, fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () {
                                Navigator.pop(context);
                                context.go('/focus');
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: luminousSage,
                                backgroundColor: luminousSage.withValues(alpha: 0.14),
                              ),
                              child: const Text('Focus Centre', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),

                    // Quick Autonomous Protocols
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'AUTONOMOUS COMMAND PROTOCOLS',
                        style: TextStyle(color: Colors.grey[400], fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.1),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _quickProtocols.map((protocol) {
                        return ActionChip(
                          backgroundColor: const Color(0xFF18201B),
                          side: BorderSide(color: luminousSage.withValues(alpha: 0.2)),
                          label: Text(
                            protocol,
                            style: const TextStyle(color: Color(0xFFD0DDD3), fontSize: 11),
                          ),
                          onPressed: () => _executeCommand(protocol),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Spoken Command Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFF131815),
                border: Border(top: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                children: [
                  // Microphone toggle button
                  InkWell(
                    onTap: _toggleListening,
                    customBorder: const CircleBorder(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _isListening ? const Color(0xFFC2410C) : const Color(0xFF1B241F),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _isListening ? Colors.redAccent : luminousSage.withValues(alpha: 0.4),
                          width: _isListening ? 2 : 1,
                        ),
                        boxShadow: _isListening
                            ? [
                                const BoxShadow(
                                  color: Color(0x66C2410C),
                                  blurRadius: 10,
                                  spreadRadius: 2,
                                )
                              ]
                            : null,
                      ),
                      child: Icon(
                        _isListening ? Icons.mic : Icons.mic_none,
                        color: _isListening ? Colors.white : luminousSage,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B241F),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: _isListening ? Colors.redAccent : luminousSage.withValues(alpha: 0.3),
                        ),
                      ),
                      child: TextField(
                        controller: _commandController,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          hintText: _isListening
                              ? 'Listening to your voice...'
                              : 'Speak or type command: "Jarvis, clear the decks"...',
                          hintStyle: TextStyle(
                            color: _isListening ? Colors.redAccent.shade100 : Colors.grey,
                            fontSize: 12,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onSubmitted: _executeCommand,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: () {
                      if (_commandController.text.isNotEmpty) {
                        _executeCommand(_commandController.text);
                      }
                    },
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: luminousSage,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _isProcessing ? Icons.hourglass_top : Icons.arrow_upward,
                        color: Colors.black,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModulationDrawer(Color luminousSage) {
    final prefs = AppPreferencesController();
    return AnimatedBuilder(
      animation: prefs,
      builder: (context, _) {
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF151C18),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: luminousSage.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'VOICE MODULATION // PITCH & PACE',
                    style: TextStyle(
                      color: luminousSage,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: luminousSage,
                    ),
                    icon: const Icon(Icons.play_arrow, size: 15),
                    label: const Text('Test Voice', style: TextStyle(fontSize: 11)),
                    onPressed: () {
                      setState(() => _isVoiceOutputEnabled = true);
                      JarvisVoiceService().speak(
                        'Voice modulation calibrated, ${prefs.displayName}.',
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _buildModulationPresetChip('Deep', 0.80, 0.45, luminousSage, prefs),
                  _buildModulationPresetChip('Natural', 1.00, 0.50, luminousSage, prefs),
                  _buildModulationPresetChip('Crisp', 1.20, 0.58, luminousSage, prefs),
                ],
              ),
              Row(
                children: [
                  const SizedBox(
                    width: 54,
                    child: Text('Pitch', style: TextStyle(color: Colors.white70, fontSize: 11)),
                  ),
                  Expanded(
                    child: Slider(
                      value: prefs.jarvisVoicePitch,
                      min: 0.6,
                      max: 1.4,
                      divisions: 16,
                      activeColor: luminousSage,
                      onChanged: (v) {
                        JarvisVoiceService().applyVoiceModulation(pitch: v);
                      },
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${prefs.jarvisVoicePitch.toStringAsFixed(2)}x',
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  const SizedBox(
                    width: 54,
                    child: Text('Speed', style: TextStyle(color: Colors.white70, fontSize: 11)),
                  ),
                  Expanded(
                    child: Slider(
                      value: prefs.jarvisVoiceSpeed,
                      min: 0.3,
                      max: 0.85,
                      divisions: 11,
                      activeColor: luminousSage,
                      onChanged: (v) {
                        JarvisVoiceService().applyVoiceModulation(rate: v);
                      },
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${prefs.jarvisVoiceSpeed.toStringAsFixed(2)}x',
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModulationPresetChip(
    String label,
    double pitch,
    double speed,
    Color luminousSage,
    AppPreferencesController prefs,
  ) {
    final selected = (prefs.jarvisVoicePitch - pitch).abs() < 0.04 &&
        (prefs.jarvisVoiceSpeed - speed).abs() < 0.04;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 10.5)),
      selected: selected,
      visualDensity: VisualDensity.compact,
      selectedColor: luminousSage.withValues(alpha: 0.25),
      backgroundColor: Colors.white.withValues(alpha: 0.06),
      labelStyle: TextStyle(
        color: selected ? luminousSage : Colors.white70,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
      side: BorderSide(
        color: selected ? luminousSage : Colors.white24,
      ),
      onSelected: (_) {
        JarvisVoiceService().applyVoiceModulation(pitch: pitch, rate: speed);
      },
    );
  }
}
