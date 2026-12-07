import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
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
  Function(String error)? _onAmbientErrorCallback;

  // Manual push-to-talk callbacks & state
  Function(String words)? _manualOnFinal;
  VoidCallback? _manualOnStop;
  Function(String error)? _manualOnError;
  String _lastRecognizedWords = '';
  bool _manualFinalDelivered = false;
  int _listenSessionSeq = 0;
  Timer? _modulationDecayTimer;
  int _modulationTick = 0;

  final ValueNotifier<JarvisAmbientState> ambientStateNotifier =
      ValueNotifier<JarvisAmbientState>(JarvisAmbientState.idle);
  final ValueNotifier<double> soundLevelNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<double> voiceLevelNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<bool> speakingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String> liveTranscriptNotifier = ValueNotifier<String>('');
  final ValueNotifier<String?> speechErrorNotifier = ValueNotifier<String?>(null);

  bool get isSpeaking => _isSpeaking;
  bool get isListening => _isListening;
  bool get isAmbientMode => _isAmbientMode;
  bool get isAwake => _isAwake;

  Future<void> init() async {
    if (_isTtsInitialized) return;
    try {
      final prefs = AppPreferencesController();
      await _tts.setLanguage('en-US');
      await _tts.setPitch(prefs.jarvisVoicePitch);
      await _tts.setSpeechRate(prefs.jarvisVoiceSpeed);
      await _tts.setVolume(1.0);

      _tts.setStartHandler(() {
        _isSpeaking = true;
        speakingNotifier.value = true;
        ambientStateNotifier.value = JarvisAmbientState.speaking;
        _startModulationLoop();
      });

      _tts.setProgressHandler((text, start, end, word) {
        if (_isSpeaking) {
          _pulseVoiceLevel(0.62 + ((word.length % 4) * 0.09));
        }
      });

      _tts.setCompletionHandler(() {
        _isSpeaking = false;
        speakingNotifier.value = false;
        _stopModulationIfIdle();
        onDoneSpeaking?.call();
        _onSpeechFinished();
      });

      _tts.setErrorHandler((msg) {
        _isSpeaking = false;
        speakingNotifier.value = false;
        _stopModulationIfIdle();
        onDoneSpeaking?.call();
        _onSpeechFinished();
      });

      _isTtsInitialized = true;
    } catch (e) {
      debugPrint('JarvisVoiceService TTS init warning: $e');
    }
  }

  /// Normalizes platform microphone sound levels into a clean `0.0..1.0` range.
  static double normalizeSoundLevel(double rawLevel) {
    if (rawLevel <= 0) {
      // Handle native speech_to_text negative dB baselines (~ -2..10) smoothly
      return ((rawLevel + 2.0) / 12.0).clamp(0.0, 1.0);
    }
    if (rawLevel <= 12.0) {
      return (rawLevel / 10.0).clamp(0.0, 1.0);
    }
    // Scale 0..100 or higher linear/RMS readings down safely
    return (rawLevel / 60.0).clamp(0.0, 1.0);
  }

  void _startModulationLoop() {
    if (_modulationDecayTimer != null) return;
    _modulationDecayTimer = Timer.periodic(
      const Duration(milliseconds: 85),
      (_) {
        _modulationTick++;
        if (!_isListening && !_isSpeaking) {
          voiceLevelNotifier.value = 0.0;
          _modulationDecayTimer?.cancel();
          _modulationDecayTimer = null;
          return;
        }
        final current = voiceLevelNotifier.value;
        if (_isSpeaking) {
          // Synthesized vocal cadence envelope while J.A.R.V.I.S. speaks
          final wave = 0.42 + (0.28 * ((math.sin(_modulationTick * 0.75) + 1) / 2));
          voiceLevelNotifier.value = ((current * 0.45) + (wave * 0.55)).clamp(0.2, 0.95);
        } else {
          // Gentle decay toward idle mic noise floor when waiting between words
          final floor = 0.14 + (0.06 * ((math.sin(_modulationTick * 0.45) + 1) / 2));
          final decayed = (current * 0.78).clamp(floor, 1.0);
          voiceLevelNotifier.value = decayed;
        }
      },
    );
  }

  void _pulseVoiceLevel(double target) {
    final clamped = target.clamp(0.0, 1.0);
    if (clamped > voiceLevelNotifier.value) {
      voiceLevelNotifier.value = clamped;
    }
    _startModulationLoop();
  }

  void _stopModulationIfIdle() {
    if (!_isListening && !_isSpeaking) {
      _modulationDecayTimer?.cancel();
      _modulationDecayTimer = null;
      voiceLevelNotifier.value = 0.0;
      soundLevelNotifier.value = 0.0;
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

  /// Sets speech rate (0.3 to 0.9)
  Future<void> setSpeechRate(double rate) async {
    try {
      await init();
      await _tts.setSpeechRate(rate.clamp(0.3, 0.9));
    } catch (e) {
      debugPrint('JarvisVoiceService setSpeechRate warning: $e');
    }
  }

  /// Sets vocal pitch modulation (0.6 to 1.4)
  Future<void> setPitch(double pitch) async {
    try {
      await init();
      await _tts.setPitch(pitch.clamp(0.6, 1.4));
    } catch (e) {
      debugPrint('JarvisVoiceService setPitch warning: $e');
    }
  }

  /// Applies & persists both pitch and speech pace modulation for J.A.R.V.I.S.
  Future<void> applyVoiceModulation({
    double? pitch,
    double? rate,
  }) async {
    await AppPreferencesController().setJarvisVoiceModulation(
      pitch: pitch,
      speed: rate,
    );
    if (pitch != null) await setPitch(pitch);
    if (rate != null) await setSpeechRate(rate);
  }

  /// Speaks text out loud through the device speaker
  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await init();
      final prefs = AppPreferencesController();
      await _tts.setPitch(prefs.jarvisVoicePitch);
      await _tts.setSpeechRate(prefs.jarvisVoiceSpeed);
      // Strip any markdown symbols like *, #, ` before speaking
      final cleanText = text
          .replaceAll(RegExp(r'[*#_`\[\]]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      // Temporarily pause listening while speaking to prevent microphone loopback
      await stopListening();

      _isSpeaking = true;
      speakingNotifier.value = true;
      _startModulationLoop();
      ambientStateNotifier.value = JarvisAmbientState.speaking;
      await _tts.speak(cleanText);
    } catch (e) {
      _isSpeaking = false;
      speakingNotifier.value = false;
      _stopModulationIfIdle();
      debugPrint('JarvisVoiceService speak warning: $e');
    }
  }

  /// Stops current speech output
  Future<void> stop() async {
    try {
      await _tts.stop();
      _isSpeaking = false;
      speakingNotifier.value = false;
      _stopModulationIfIdle();
      if (!_isAmbientMode) {
        ambientStateNotifier.value = JarvisAmbientState.idle;
      }
    } catch (_) {}
  }

  static String formatSpeechError(String raw) {
    final lower = raw.toLowerCase().trim();
    if (lower.contains('network')) {
      return 'Browser speech service is blocked or offline (Brave disables Web Speech by default—try Chrome/Edge or enable microphone/speech services).';
    }
    if (lower.contains('not-allowed') ||
        lower.contains('permission') ||
        lower.contains('audio')) {
      return 'Microphone permission denied. Allow microphone access in your browser or phone settings and try again.';
    }
    if (lower.contains('no-speech') ||
        lower.contains('no_match') ||
        lower.contains('timeout')) {
      return 'No speech was detected. Tap the mic and speak clearly.';
    }
    if (lower.contains('not-available') ||
        lower.contains('service-not-allowed') ||
        lower.contains('unavailable')) {
      return 'Speech recognition is unavailable on this browser or device.';
    }
    if (lower.contains('aborted')) {
      return 'Microphone session reset — tap the mic again and speak clearly.';
    }
    return 'Voice recognition error: $raw';
  }

  /// Initializes Speech to Text microphone
  Future<bool> initSpeech() async {
    if (_isSpeechInitialized) return true;
    try {
      _isSpeechInitialized = await _speech.initialize(
        onError: (err) {
          debugPrint('STT error: $err');
          final friendly = formatSpeechError(err.errorMsg);
          speechErrorNotifier.value = friendly;
          _isListening = false;
          _stopModulationIfIdle();

          if (_isAmbientMode && !_isSpeaking) {
            _onAmbientErrorCallback?.call(friendly);
            _scheduleAmbientRestart(const Duration(milliseconds: 1200));
          } else {
            final onErr = _manualOnError;
            final onStop = _manualOnStop;
            _clearManualCallbacks();
            onErr?.call(friendly);
            onStop?.call();
          }
        },
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _isListening = false;
            _stopModulationIfIdle();
            if (_isAmbientMode &&
                !_isSpeaking &&
                ambientStateNotifier.value != JarvisAmbientState.processing) {
              _scheduleAmbientRestart(const Duration(milliseconds: 300));
            } else if (!_isAmbientMode) {
              final onFinal = _manualOnFinal;
              final onStop = _manualOnStop;
              final pendingWords = _lastRecognizedWords.trim();
              final shouldDeliverFinal =
                  !_manualFinalDelivered && pendingWords.isNotEmpty && onFinal != null;
              _manualFinalDelivered = true;
              _clearManualCallbacks();
              if (shouldDeliverFinal) {
                onFinal(pendingWords);
              }
              onStop?.call();
            }
          }
        },
      );
      if (!_isSpeechInitialized) {
        speechErrorNotifier.value ??=
            'Speech recognition unavailable or microphone permission denied on this device/browser.';
      }
      return _isSpeechInitialized;
    } catch (e) {
      debugPrint('JarvisVoiceService STT init warning: $e');
      speechErrorNotifier.value = formatSpeechError(e.toString());
      return false;
    }
  }

  void _clearManualCallbacks() {
    _manualOnFinal = null;
    _manualOnStop = null;
    _manualOnError = null;
  }

  /// Starts manual / push-to-talk listening. Returns true if mic started listening.
  Future<bool> startListening({
    required Function(String words) onResult,
    Function(String words)? onFinal,
    VoidCallback? onStop,
    Function(String errorMessage)? onError,
    Function()? onSoundLevelChanged,
  }) async {
    speechErrorNotifier.value = null;
    _lastRecognizedWords = '';
    _manualFinalDelivered = false;
    liveTranscriptNotifier.value = '';
    final sessionSeq = ++_listenSessionSeq;

    try {
      final wasSpeaking = _isSpeaking;
      // Stop any active speech output & cancel leftover STT session to prevent Web InvalidState races
      await stop();
      if (_speech.isListening) {
        await _speech.cancel();
        await Future<void>.delayed(const Duration(milliseconds: 180));
      } else if (wasSpeaking) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }

      if (sessionSeq != _listenSessionSeq) return false;

      final available = await initSpeech();
      if (sessionSeq != _listenSessionSeq) return false;
      if (!available) {
        _isListening = false;
        final msg = speechErrorNotifier.value ??
            'Microphone or speech recognition is unavailable. Try Chrome/Edge or grant mic permission.';
        onError?.call(msg);
        onStop?.call();
        return false;
      }

      _manualOnFinal = onFinal;
      _manualOnStop = onStop;
      _manualOnError = onError;
      _isListening = true;
      _pulseVoiceLevel(0.24);

      Future<void> beginListen() {
        return _speech.listen(
          onResult: (result) {
            if (sessionSeq != _listenSessionSeq) return;
            final words = result.recognizedWords;
            final delta = words.length - _lastRecognizedWords.length;
            _lastRecognizedWords = words;
            liveTranscriptNotifier.value = words;
            if (delta > 0) {
              // Real speech cadence burst for both Web & mobile visual reactivity
              _pulseVoiceLevel(0.48 + ((delta.clamp(1, 12)) / 12.0) * 0.48);
            }
            onResult(words);

            if (result.finalResult) {
              _isListening = false;
              _manualFinalDelivered = true;
              _stopModulationIfIdle();
              final finalCb = _manualOnFinal;
              final stopCb = _manualOnStop;
              _clearManualCallbacks();
              if (words.trim().isNotEmpty) {
                finalCb?.call(words);
              }
              stopCb?.call();
            }
          },
          onSoundLevelChange: (level) {
            soundLevelNotifier.value = level;
            _pulseVoiceLevel(normalizeSoundLevel(level));
            onSoundLevelChanged?.call();
          },
          listenOptions: stt.SpeechListenOptions(
            partialResults: true,
            cancelOnError: true,
            listenMode: stt.ListenMode.dictation,
            listenFor: const Duration(seconds: 30),
            pauseFor: const Duration(seconds: 4),
          ),
        );
      }

      try {
        await beginListen();
      } catch (firstErr) {
        if (sessionSeq != _listenSessionSeq) return false;
        await _speech.cancel();
        await Future<void>.delayed(const Duration(milliseconds: 220));
        if (sessionSeq != _listenSessionSeq) return false;
        await beginListen();
      }
      return true;
    } catch (e) {
      _isListening = false;
      final msg = formatSpeechError(e.toString());
      speechErrorNotifier.value = msg;
      _clearManualCallbacks();
      onError?.call(msg);
      onStop?.call();
      debugPrint('JarvisVoiceService listen warning: $e');
      return false;
    }
  }

  /// Stops listening
  Future<void> stopListening() async {
    try {
      _listenSessionSeq++;
      _clearManualCallbacks();
      if (_speech.isListening) {
        await _speech.stop();
      }
      _isListening = false;
      _stopModulationIfIdle();
    } catch (_) {
      _isListening = false;
      _stopModulationIfIdle();
    }
  }

  // ---------------------------------------------------------------------------
  // HANDS-FREE AMBIENT 'HEY JARVIS' ENGINE
  // ---------------------------------------------------------------------------

  /// Activates continuous hands-free listening for "Hey Jarvis"
  Future<bool> startAmbientMode({
    required Function(String command) onCommandReceived,
    VoidCallback? onWakeWordDetected,
    Function(String error)? onError,
  }) async {
    _isAmbientMode = true;
    _isAwake = false;
    _onAmbientCommandCallback = onCommandReceived;
    _onWakeWordDetectedCallback = onWakeWordDetected;
    _onAmbientErrorCallback = onError;

    await init();
    final available = await initSpeech();
    if (!available) {
      _isAmbientMode = false;
      ambientStateNotifier.value = JarvisAmbientState.idle;
      final msg = speechErrorNotifier.value ??
          'Hands-free voice requires microphone & speech recognition support.';
      onError?.call(msg);
      return false;
    }

    ambientStateNotifier.value = JarvisAmbientState.listeningForWake;
    await _listenAmbientCycle();
    return true;
  }

  /// Deactivates hands-free ambient mode
  Future<void> stopAmbientMode() async {
    _isAmbientMode = false;
    _isAwake = false;
    _ambientRestartTimer?.cancel();
    _wakeTimeoutTimer?.cancel();
    _onAmbientCommandCallback = null;
    _onWakeWordDetectedCallback = null;
    _onAmbientErrorCallback = null;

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
      _pulseVoiceLevel(0.2);
      ambientStateNotifier.value = _isAwake
          ? JarvisAmbientState.listeningForCommand
          : JarvisAmbientState.listeningForWake;

      await _speech.listen(
        onResult: (result) {
          final words = result.recognizedWords.trim();
          if (words.length > liveTranscriptNotifier.value.length) {
            _pulseVoiceLevel(0.75);
          }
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
        onSoundLevelChange: (level) {
          soundLevelNotifier.value = level;
          _pulseVoiceLevel(normalizeSoundLevel(level));
        },
        listenOptions: stt.SpeechListenOptions(
          partialResults: true,
          listenFor: const Duration(seconds: 25),
          pauseFor: const Duration(seconds: 3),
        ),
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
