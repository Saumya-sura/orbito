import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/core/services/voice_speech_service.dart';
import 'package:orbito/features/assistant/domain/services/voice_braindump_parser.dart';
import 'package:orbito/features/assistant/domain/services/voice_briefing_generator.dart';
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

  group('Voice Assistant Suite - VoiceSpeechService Contract', () {
    test('singleton instance returns identical instance and initializes default states', () {
      final s1 = VoiceSpeechService();
      final s2 = VoiceSpeechService();
      expect(identical(s1, s2), isTrue);
      expect(s1.isSpeaking, isFalse);
      expect(s1.isListening, isFalse);
    });

    test('safe execution when handling empty text or stopping', () async {
      final service = VoiceSpeechService();
      await service.speak('');
      await service.speak('   ');
      await service.stop();
      await service.stopListening();
      expect(service.isSpeaking, isFalse);
      expect(service.isListening, isFalse);
    });

    test('formatSpeechError translates browser/device STT errors clearly and startListening invokes onStop/onError when unavailable', () async {
      expect(
        VoiceSpeechService.formatSpeechError('network'),
        contains('Brave disables Web Speech'),
      );
      expect(
        VoiceSpeechService.formatSpeechError('not-allowed'),
        contains('Microphone permission denied'),
      );
      expect(
        VoiceSpeechService.formatSpeechError('error_no_match'),
        contains('No speech was detected'),
      );

      final service = VoiceSpeechService();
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
      expect(VoiceSpeechService.normalizeSoundLevel(-2.0), closeTo(0.0, 0.001));
      expect(VoiceSpeechService.normalizeSoundLevel(10.0), closeTo(1.0, 0.001));
      expect(VoiceSpeechService.normalizeSoundLevel(5.0), closeTo(0.5, 0.001));
      expect(VoiceSpeechService.normalizeSoundLevel(120.0), closeTo(1.0, 0.001));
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
}
