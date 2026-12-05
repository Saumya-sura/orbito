import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

enum JarvisAmbientState {
  idle,
  listeningForWake,
  listeningForCommand,
  processing,
  speaking,
}

class JarvisWakeWordDetector {
  static const List<String> wakePrefixes = [
    'hey jarvis',
    'ok jarvis',
    'okay jarvis',
    'yo jarvis',
    'hello jarvis',
    'hi jarvis',
    'jarvis',
  ];

  static bool containsWakeWord(String text) {
    final lower = text.toLowerCase().trim();
    for (final prefix in wakePrefixes) {
      if (lower.contains(prefix)) return true;
    }
    return false;
  }

  static bool isPureWakeWord(String text) {
    final lower = text.toLowerCase().trim();
    for (final prefix in wakePrefixes) {
      if (lower == prefix ||
          lower == '$prefix.' ||
          lower == '$prefix!' ||
          lower == '$prefix?') {
        return true;
      }
    }
    return false;
  }

  static String extractCommand(String text) {
    final lower = text.toLowerCase().trim();
    for (final prefix in wakePrefixes) {
      final index = lower.indexOf(prefix);
      if (index != -1) {
        final after = text.substring(index + prefix.length).trim();
        final cleaned = after.replaceFirst(RegExp(r'^[,:\s\-]+'), '').trim();
        return cleaned;
      }
    }
    return text.trim();
  }
}

class JarvisVoiceService {
  static final JarvisVoiceService _instance = JarvisVoiceService._internal();
  factory JarvisVoiceService() => _instance;
  JarvisVoiceService._internal();

  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();

  bool _isTtsInitialized = false;
  bool _isSpeechInitialized = false;
  bool _isSpeaking = false;
  bool _isListening = false;
  VoidCallback? onDoneSpeaking;

  // Hands-Free Ambient Listening State
  bool _isAmbientMode = false;
  bool _isAwake = false;
  bool _armFollowUpOnFinish = false;
  Timer? _ambientRestartTimer;
  Timer? _wakeTimeoutTimer;
  Function(String command)? _onAmbientCommandCallback;
  VoidCallback? _onWakeWordDetectedCallback;

  final ValueNotifier<JarvisAmbientState> ambientStateNotifier =
      ValueNotifier<JarvisAmbientState>(JarvisAmbientState.idle);
  final ValueNotifier<double> soundLevelNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<String> liveTranscriptNotifier = ValueNotifier<String>('');

  bool get isSpeaking => _isSpeaking;
  bool get isListening => _isListening;
  bool get isAmbientMode => _isAmbientMode;
  bool get isAwake => _isAwake;

  Future<void> init() async {
    if (_isTtsInitialized) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      await _tts.setSpeechRate(0.5); // Calm, measured, executive pacing
      await _tts.setVolume(1.0);

      _tts.setStartHandler(() {
        _isSpeaking = true;
        ambientStateNotifier.value = JarvisAmbientState.speaking;
      });

      _tts.setCompletionHandler(() {
        _isSpeaking = false;
        onDoneSpeaking?.call();
        _onSpeechFinished();
      });

      _tts.setErrorHandler((msg) {
        _isSpeaking = false;
        onDoneSpeaking?.call();
        _onSpeechFinished();
      });

      _isTtsInitialized = true;
    } catch (e) {
      debugPrint('JarvisVoiceService TTS init warning: $e');
    }
  }

  /// Arms an 8-second follow-up listening window after J.A.R.V.I.S. finishes speaking
  void armFollowUpWindow() {
    if (_isAmbientMode) {
      _armFollowUpOnFinish = true;
    }
  }

  void _onSpeechFinished() {
    if (_isAmbientMode) {
      if (_armFollowUpOnFinish) {
        _armFollowUpOnFinish = false;
        _isAwake = true;
        _wakeTimeoutTimer?.cancel();
        _wakeTimeoutTimer = Timer(const Duration(seconds: 8), () {
          if (_isAwake && _isAmbientMode) {
            _isAwake = false;
            ambientStateNotifier.value = JarvisAmbientState.listeningForWake;
          }
        });
      }
      _scheduleAmbientRestart(const Duration(milliseconds: 350));
    } else {
      ambientStateNotifier.value = JarvisAmbientState.idle;
    }
  }

  /// Sets speech rate (0.0 to 1.0)
  Future<void> setSpeechRate(double rate) async {
    try {
      await init();
      await _tts.setSpeechRate(rate);
    } catch (e) {
      debugPrint('JarvisVoiceService setSpeechRate warning: $e');
    }
  }

  /// Speaks text out loud through the device speaker
  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await init();
      // Strip any markdown symbols like *, #, ` before speaking
      final cleanText = text
          .replaceAll(RegExp(r'[*#_`\[\]]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      // Temporarily pause listening while speaking to prevent microphone loopback
      await stopListening();

      _isSpeaking = true;
      ambientStateNotifier.value = JarvisAmbientState.speaking;
      await _tts.speak(cleanText);
    } catch (e) {
      _isSpeaking = false;
      debugPrint('JarvisVoiceService speak warning: $e');
    }
  }

  /// Stops current speech output
  Future<void> stop() async {
    try {
      await _tts.stop();
      _isSpeaking = false;
      if (!_isAmbientMode) {
        ambientStateNotifier.value = JarvisAmbientState.idle;
      }
    } catch (_) {}
  }

  /// Initializes Speech to Text microphone
  Future<bool> initSpeech() async {
    if (_isSpeechInitialized) return true;
    try {
      _isSpeechInitialized = await _speech.initialize(
        onError: (err) {
          debugPrint('STT error: $err');
          if (_isAmbientMode && !_isSpeaking) {
            _scheduleAmbientRestart(const Duration(milliseconds: 1000));
          }
        },
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _isListening = false;
            if (_isAmbientMode &&
                !_isSpeaking &&
                ambientStateNotifier.value != JarvisAmbientState.processing) {
              _scheduleAmbientRestart(const Duration(milliseconds: 300));
            }
          }
        },
      );
      return _isSpeechInitialized;
    } catch (e) {
      debugPrint('JarvisVoiceService STT init warning: $e');
      return false;
    }
  }

  /// Starts manual / push-to-talk listening
  Future<void> startListening({
    required Function(String words) onResult,
    Function(String words)? onFinal,
    Function()? onSoundLevelChanged,
  }) async {
    try {
      final available = await initSpeech();
      if (!available) return;

      // Stop any active speech output when user begins talking
      await stop();

      _isListening = true;
      await _speech.listen(
        onResult: (result) {
          onResult(result.recognizedWords);
          if (result.finalResult && onFinal != null) {
            _isListening = false;
            onFinal(result.recognizedWords);
          }
        },
        listenOptions: stt.SpeechListenOptions(
          partialResults: true,
        ),
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
      );
    } catch (e) {
      _isListening = false;
      debugPrint('JarvisVoiceService listen warning: $e');
    }
  }

  /// Stops listening
  Future<void> stopListening() async {
    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
      _isListening = false;
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // HANDS-FREE AMBIENT 'HEY JARVIS' ENGINE
  // ---------------------------------------------------------------------------

  /// Activates continuous hands-free listening for "Hey Jarvis"
  Future<void> startAmbientMode({
    required Function(String command) onCommandReceived,
    VoidCallback? onWakeWordDetected,
  }) async {
    _isAmbientMode = true;
    _isAwake = false;
    _onAmbientCommandCallback = onCommandReceived;
    _onWakeWordDetectedCallback = onWakeWordDetected;

    await init();
    final available = await initSpeech();
    if (!available) {
      _isAmbientMode = false;
      ambientStateNotifier.value = JarvisAmbientState.idle;
      return;
    }

    ambientStateNotifier.value = JarvisAmbientState.listeningForWake;
    _listenAmbientCycle();
  }

  /// Deactivates hands-free ambient mode
  Future<void> stopAmbientMode() async {
    _isAmbientMode = false;
    _isAwake = false;
    _ambientRestartTimer?.cancel();
    _wakeTimeoutTimer?.cancel();
    _onAmbientCommandCallback = null;
    _onWakeWordDetectedCallback = null;

    await stopListening();
    await stop();
    ambientStateNotifier.value = JarvisAmbientState.idle;
    liveTranscriptNotifier.value = '';
  }

  void _scheduleAmbientRestart(Duration delay) {
    _ambientRestartTimer?.cancel();
    if (!_isAmbientMode || _isSpeaking) return;

    _ambientRestartTimer = Timer(delay, () {
      if (_isAmbientMode && !_isSpeaking && !_speech.isListening) {
        _listenAmbientCycle();
      }
    });
  }

  Future<void> _listenAmbientCycle() async {
    if (!_isAmbientMode || _isSpeaking || _speech.isListening) return;

    try {
      _isListening = true;
      ambientStateNotifier.value = _isAwake
          ? JarvisAmbientState.listeningForCommand
          : JarvisAmbientState.listeningForWake;

      await _speech.listen(
        onResult: (result) {
          final words = result.recognizedWords.trim();
          liveTranscriptNotifier.value = words;

          if (!_isAwake) {
            // Check for wake word in speech stream
            if (JarvisWakeWordDetector.containsWakeWord(words)) {
              _isAwake = true;
              _onWakeWordDetectedCallback?.call();

              // Check if command is embedded in the same breath
              final command = JarvisWakeWordDetector.extractCommand(words);
              if (command.isNotEmpty && (result.finalResult || command.split(' ').length >= 2)) {
                _executeAmbientCommand(command);
              } else {
                ambientStateNotifier.value = JarvisAmbientState.listeningForCommand;
                // Wait for follow-up command up to 10 seconds
                _wakeTimeoutTimer?.cancel();
                _wakeTimeoutTimer = Timer(const Duration(seconds: 10), () {
                  if (_isAwake && _isAmbientMode) {
                    _isAwake = false;
                    ambientStateNotifier.value = JarvisAmbientState.listeningForWake;
                  }
                });
              }
            }
          } else {
            // Already awake, listening directly for the user's command
            if (words.isNotEmpty && (result.finalResult || result.confidence > 0.85)) {
              final clean = JarvisWakeWordDetector.extractCommand(words);
              if (clean.isNotEmpty) {
                _executeAmbientCommand(clean);
              }
            }
          }
        },
        listenOptions: stt.SpeechListenOptions(
          partialResults: true,
        ),
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
      );
    } catch (e) {
      debugPrint('Ambient cycle warning: $e');
      _scheduleAmbientRestart(const Duration(milliseconds: 1000));
    }
  }

  void _executeAmbientCommand(String command) {
    _wakeTimeoutTimer?.cancel();
    _isAwake = false;
    ambientStateNotifier.value = JarvisAmbientState.processing;
    stopListening();

    _onAmbientCommandCallback?.call(command);
  }
}
