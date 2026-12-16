import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:orbito/core/services/focus_chime_player.dart';
import 'package:orbito/core/services/focus_soundscape_player.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';

class FocusAlarmService {
  static final FocusAlarmService _instance = FocusAlarmService._internal();
  factory FocusAlarmService() => _instance;
  FocusAlarmService._internal();

  static const MethodChannel _channel = MethodChannel('com.example.orbito/focus_alarm');
  static Future<void> Function(String action)? externalFocusControlHandler;

  final ValueNotifier<bool> isRingingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<FocusSession?> ringingSessionNotifier = ValueNotifier<FocusSession?>(null);
  final ValueNotifier<String> activeRhymeNotifier = ValueNotifier<String>('');
  final ValueNotifier<bool> hasPendingBreakNotifier = ValueNotifier<bool>(false);

  Timer? _loopTimer;
  Timer? _hapticTimer;
  bool _channelBound = false;

  bool get isRinging => isRingingNotifier.value;

  void ensureChannelListener() {
    if (_channelBound || kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _channelBound = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onExternalStopAlarm') {
        await dismissAlarm();
      } else if (call.method == 'onExternalFocusControl' && call.arguments is String) {
        final handler = externalFocusControlHandler;
        if (handler != null) {
          await handler(call.arguments as String);
        }
      }
    });
  }

  /// Must be invoked inside user interaction (e.g. Start Focus tap) so WebAudio is unlocked
  void warmUpAudio() {
    FocusChimePlayer.unlockAudio();
  }

  /// Triggers a persistent repeating chime + rhythmic rhyme alert that stays ON until dismissed!
  Future<void> triggerPersistentCompletionAlarm({
    required FocusSession session,
    required String rhyme,
    bool hasPendingBreak = false,
    bool enableAudioLoop = true,
  }) async {
    _cancelTimersOnly();

    ringingSessionNotifier.value = session;
    activeRhymeNotifier.value = rhyme;
    hasPendingBreakNotifier.value = hasPendingBreak;
    isRingingNotifier.value = true;
    ensureChannelListener();

    // Pause any active ambient soundscape so completion chime & rhyme are crystal clear
    await FocusSoundscapePlayer.stop();

    if (!enableAudioLoop) return;

    // 1. Trigger native Android looping alarm stream + ongoing persistent notification
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod('startAlarm', {
          'title': 'Focus Complete • ${session.achievedTagName}',
          'body': rhyme,
        });
      } catch (_) {}
    }

    // 2. Immediate chime + haptic
    _playBeat();

    // 3. Relentless pulse vibration every 2.5s while ringing
    _hapticTimer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      if (!isRingingNotifier.value) return;
      try {
        HapticFeedback.heavyImpact();
      } catch (_) {}
    });

    // 4. Repeat chime every 8 seconds indefinitely until user taps off
    _loopTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!isRingingNotifier.value) return;
      _playBeat();
    });
  }

  void _playBeat() {
    FocusChimePlayer.playChimeSequence();
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  /// Explicit user dismissal: the ONLY way to silence the alarm!
  Future<void> dismissAlarm() async {
    isRingingNotifier.value = false;
    _cancelTimersOnly();
    FocusChimePlayer.stopChime();

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod('stopAlarm');
      } catch (_) {}
    }
  }

  void clearSessionBanner() {
    ringingSessionNotifier.value = null;
    activeRhymeNotifier.value = '';
    hasPendingBreakNotifier.value = false;
  }

  void _cancelTimersOnly() {
    _loopTimer?.cancel();
    _loopTimer = null;
    _hapticTimer?.cancel();
    _hapticTimer = null;
  }
}
