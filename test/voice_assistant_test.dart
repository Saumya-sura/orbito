import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/features/assistant/domain/services/voice_braindump_parser.dart';
import 'package:orbito/features/assistant/domain/services/voice_briefing_generator.dart';
import 'package:orbito/features/assistant/domain/services/voice_command_recognizer.dart';
import 'package:orbito/core/services/jarvis_voice_service.dart';
import 'package:orbito/features/assistant/presentation/widgets/voice_modulation_bars.dart';
import 'package:orbito/features/habits/domain/models/habit.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Voice Assistant Suite - VoiceBraindumpParser', () {
    test('splits multi-intent speech stream into task, note, and habit checkin', () {
      final refDate = DateTime(2026, 11, 28);
      const spokenTranscript =
          'Review PRs tomorrow at 10am urgent, also note down Redis caching architecture, and mark meditation as completed';

      final items = VoiceBraindumpParser.parseBraindump(spokenTranscript, referenceDate: refDate);

      expect(items.length, 3);

      // Item 1: Task
      final taskItem = items[0];
      expect(taskItem.type, VoiceIntentType.task);
      expect(taskItem.title.contains('Review PRs'), isTrue);
      expect(taskItem.priority, Priority.urgent);
      expect(taskItem.dueTime, '10am');
      expect(taskItem.plannedDate, DateTime(2026, 11, 29));

      // Item 2: Note
      final noteItem = items[1];
      expect(noteItem.type, VoiceIntentType.note);
      expect(noteItem.details!.contains('Redis caching architecture'), isTrue);

      // Item 3: Habit check-in
      final habitItem = items[2];
      expect(habitItem.type, VoiceIntentType.habitCheckin);
      expect(habitItem.habitTargetName, 'meditation');
    });

    test('extracts voice habit creation intent', () {
      const speech = 'add habit morning walk daily';
      final items = VoiceBraindumpParser.parseBraindump(speech);

      expect(items.length, 1);
      expect(items.first.type, VoiceIntentType.createHabit);
      expect(items.first.title.toLowerCase().contains('morning walk'), isTrue);
    });
  });

  group('Voice Assistant Suite - VoiceBriefingGenerator', () {
    test('synthesizes personalized morning audio briefing with priority anchors and workload assessment', () {
      final now = DateTime(2026, 11, 28);
      final tasks = [
        TaskItem(
          id: 't1',
          title: 'Complete System Architecture',
          plannedDate: '2026-11-28',
          isTopPriority: true,
          estimatedDurationMinutes: 120,
          createdAt: now,
        ),
        TaskItem(
          id: 't2',
          title: 'Review PRs',
          plannedDate: '2026-11-28',
          isTopPriority: true,
          estimatedDurationMinutes: 60,
          createdAt: now,
        ),
      ];

      final habits = [
        Habit(
          id: 'h1',
          title: 'Meditation',
          startDate: now,
          frequencyType: FrequencyType.daily,
          createdAt: now,
        ),
      ];

      final briefing = VoiceBriefingGenerator.generateMorningBriefing(
        userName: 'Saumya',
        date: now,
        todayTasks: tasks,
        scheduledHabits: habits,
        todayCompletions: [],
        capacityHours: 4.5,
      );

      expect(briefing.title, 'Morning Executive Briefing');
      expect(briefing.fullSpeechText.contains('Good morning, Saumya'), isTrue);
      expect(briefing.fullSpeechText.contains('Complete System Architecture'), isTrue);
      expect(briefing.fullSpeechText.contains('well balanced'), isTrue);
      expect(briefing.estimatedSeconds > 0, isTrue);
      expect(briefing.bulletPoints.isNotEmpty, isTrue);
    });

    test('synthesizes evening shutdown debrief acknowledging accomplishments', () {
      final now = DateTime(2026, 11, 28);
      final tasks = [
        TaskItem(
          id: 't1',
          title: 'Task Done',
          plannedDate: '2026-11-28',
          status: TaskStatus.completed,
          createdAt: now,
        ),
      ];

      final debrief = VoiceBriefingGenerator.generateEveningDebrief(
        userName: 'Saumya',
        date: now,
        todayTasks: tasks,
        scheduledHabits: [],
        todayCompletions: [],
        notesCreatedToday: 3,
      );

      expect(debrief.title, 'Evening Shutdown Debrief');
      expect(debrief.fullSpeechText.contains('Good evening, Saumya'), isTrue);
      expect(debrief.fullSpeechText.contains('completed 1 of 1 tasks today'), isTrue);
      expect(debrief.fullSpeechText.contains('3 new notes'), isTrue);
    });
  });

  group('Voice Assistant Suite - VoiceCommandRecognizer', () {
    final habits = [
      Habit(
        id: 'h1',
        title: 'Morning Yoga',
        startDate: DateTime(2026, 11, 1),
        frequencyType: FrequencyType.daily,
        createdAt: DateTime(2026, 11, 1),
      ),
      Habit(
        id: 'h2',
        title: 'Deep Reading',
        startDate: DateTime(2026, 11, 1),
        frequencyType: FrequencyType.daily,
        createdAt: DateTime(2026, 11, 1),
      ),
    ];
    final streaks = {'h1': 14, 'h2': 21};

    test('matches habit check-off voice command', () {
      final res = VoiceCommandRecognizer.recognizeCommand(
        transcript: 'check off Morning Yoga as completed',
        activeHabits: habits,
        habitStreaks: streaks,
      );

      expect(res.type, VoiceCommandType.checkHabit);
      expect(res.matchedHabitId, 'h1');
      expect(res.feedbackMessage.contains('Morning Yoga'), isTrue);
    });

    test('matches streak query voice command', () {
      final res = VoiceCommandRecognizer.recognizeCommand(
        transcript: 'how is my streak for deep reading?',
        activeHabits: habits,
        habitStreaks: streaks,
      );

      expect(res.type, VoiceCommandType.queryStreak);
      expect(res.matchedHabitId, 'h2');
      expect(res.feedbackMessage.contains('21-day streak'), isTrue);
    });

    test('matches routine launch shortcuts', () {
      final morningRes = VoiceCommandRecognizer.recognizeCommand(
        transcript: 'Start morning routine',
        activeHabits: habits,
        habitStreaks: streaks,
      );
      expect(morningRes.type, VoiceCommandType.startRoutine);
      expect(morningRes.routineRoute, '/planner?routine=morning');

      final briefingRes = VoiceCommandRecognizer.recognizeCommand(
        transcript: 'brief me on today',
        activeHabits: habits,
        habitStreaks: streaks,
      );
      expect(briefingRes.type, VoiceCommandType.playBriefing);
    });
  });

  group('Voice Assistant Suite - JarvisVoiceService Contract', () {
    test('singleton instance returns identical instance and initializes default states', () {
      final s1 = JarvisVoiceService();
      final s2 = JarvisVoiceService();
      expect(identical(s1, s2), isTrue);
      expect(s1.isSpeaking, isFalse);
      expect(s1.isListening, isFalse);
      expect(s1.isAmbientMode, isFalse);
    });

    test('safe execution when handling empty text or stopping', () async {
      final service = JarvisVoiceService();
      await service.speak('');
      await service.speak('   ');
      await service.stop();
      await service.stopListening();
      await service.stopAmbientMode();
      expect(service.isSpeaking, isFalse);
      expect(service.isListening, isFalse);
    });

    test('formatSpeechError translates browser/device STT errors clearly and startListening invokes onStop/onError when unavailable', () async {
      expect(
        JarvisVoiceService.formatSpeechError('network'),
        contains('Brave disables Web Speech'),
      );
      expect(
        JarvisVoiceService.formatSpeechError('not-allowed'),
        contains('Microphone permission denied'),
      );
      expect(
        JarvisVoiceService.formatSpeechError('error_no_match'),
        contains('No speech was detected'),
      );

      final service = JarvisVoiceService();
      String? err;
      var stopped = false;
      final started = await service.startListening(
        onResult: (_) {},
        onError: (msg) => err = msg,
        onStop: () => stopped = true,
      );
      expect(started, isFalse);
      expect(stopped, isTrue);
      expect(err, isNotNull);
      expect(service.isListening, isFalse);
    });

    test('normalizeSoundLevel scales negative dB and positive linear levels cleanly', () {
      expect(JarvisVoiceService.normalizeSoundLevel(-2.0), closeTo(0.0, 0.001));
      expect(JarvisVoiceService.normalizeSoundLevel(10.0), closeTo(1.0, 0.001));
      expect(JarvisVoiceService.normalizeSoundLevel(5.0), closeTo(0.5, 0.001));
      expect(JarvisVoiceService.normalizeSoundLevel(120.0), closeTo(1.0, 0.001));
    });

    test('AppPreferencesController clamps voice pitch and speed modulation bounds', () async {
      final prefs = AppPreferencesController();
      await prefs.setJarvisVoiceModulation(pitch: 2.5, speed: 0.1);
      expect(prefs.jarvisVoicePitch, equals(1.4));
      expect(prefs.jarvisVoiceSpeed, equals(0.3));

      await prefs.setJarvisVoiceModulation(pitch: 1.0, speed: 0.5);
      expect(prefs.jarvisVoicePitch, equals(1.0));
      expect(prefs.jarvisVoiceSpeed, equals(0.5));
    });

    testWidgets('VoiceModulationBars renders equalizer bars cleanly in idle and active states',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                VoiceModulationBars(
                  level: 0.0,
                  phase: 0.0,
                  active: false,
                  color: Colors.teal,
                ),
                VoiceModulationBars(
                  level: 0.85,
                  phase: 0.4,
                  active: true,
                  color: Colors.redAccent,
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(VoiceModulationBars), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });

  group('Voice Assistant Suite - JarvisWakeWordDetector (Hands-Free)', () {
    test('accurately identifies wake words in varied formats', () {
      expect(JarvisWakeWordDetector.containsWakeWord('Hey Jarvis, clear the decks'), isTrue);
      expect(JarvisWakeWordDetector.containsWakeWord('OK Jarvis what are my goals'), isTrue);
      expect(JarvisWakeWordDetector.containsWakeWord('Jarvis, wrap up the day'), isTrue);
      expect(JarvisWakeWordDetector.containsWakeWord('hello jarvis'), isTrue);
      expect(JarvisWakeWordDetector.containsWakeWord('just normal text without wake word'), isFalse);
    });

    test('correctly detects pure wake word without trailing command', () {
      expect(JarvisWakeWordDetector.isPureWakeWord('Hey Jarvis'), isTrue);
      expect(JarvisWakeWordDetector.isPureWakeWord('Jarvis!'), isTrue);
      expect(JarvisWakeWordDetector.isPureWakeWord('OK Jarvis?'), isTrue);
      expect(JarvisWakeWordDetector.isPureWakeWord('Hey Jarvis, clear the decks'), isFalse);
    });

    test('extracts trailing command cleanly after wake word', () {
      expect(
        JarvisWakeWordDetector.extractCommand('Hey Jarvis, clear the decks'),
        'clear the decks',
      );
      expect(
        JarvisWakeWordDetector.extractCommand('Jarvis: what is remaining today?'),
        'what is remaining today?',
      );
      expect(
        JarvisWakeWordDetector.extractCommand('OK Jarvis - wrap up the day'),
        'wrap up the day',
      );
    });
  });
}
