import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Shared speech-to-text dictation and text-to-speech playback service.
class VoiceSpeechService {
  static final VoiceSpeechService _instance = VoiceSpeechService._internal();
  factory VoiceSpeechService() => _instance;
  VoiceSpeechService._internal();

  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();

  bool _isTtsInitialized = false;
  bool _isSpeechInitialized = false;
  bool _isSpeaking = false;
  bool _isListening = false;
  VoidCallback? onDoneSpeaking;

  Function(String words)? _manualOnFinal;
  VoidCallback? _manualOnStop;
  Function(String error)? _manualOnError;
  String _lastRecognizedWords = '';
  bool _manualFinalDelivered = false;
  int _listenSessionSeq = 0;
  Timer? _modulationDecayTimer;
  int _modulationTick = 0;

  final ValueNotifier<double> soundLevelNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<double> voiceLevelNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<bool> speakingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String> liveTranscriptNotifier = ValueNotifier<String>('');
  final ValueNotifier<String?> speechErrorNotifier = ValueNotifier<String?>(null);

  bool get isSpeaking => _isSpeaking;
  bool get isListening => _isListening;

  Future<void> init() async {
    if (_isTtsInitialized) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);

      _tts.setStartHandler(() {
        _isSpeaking = true;
        speakingNotifier.value = true;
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
      });

      _tts.setErrorHandler((msg) {
        _isSpeaking = false;
        speakingNotifier.value = false;
        _stopModulationIfIdle();
        onDoneSpeaking?.call();
      });

      _isTtsInitialized = true;
    } catch (e) {
      debugPrint('VoiceSpeechService TTS init warning: $e');
    }
  }

  /// Normalizes platform microphone sound levels into a clean `0.0..1.0` range.
  static double normalizeSoundLevel(double rawLevel) {
    if (rawLevel <= 0) {
      return ((rawLevel + 2.0) / 12.0).clamp(0.0, 1.0);
    }
    if (rawLevel <= 12.0) {
      return (rawLevel / 10.0).clamp(0.0, 1.0);
    }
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
          final wave =
              0.42 + (0.28 * ((math.sin(_modulationTick * 0.75) + 1) / 2));
          voiceLevelNotifier.value =
              ((current * 0.45) + (wave * 0.55)).clamp(0.2, 0.95);
        } else {
          final floor =
              0.14 + (0.06 * ((math.sin(_modulationTick * 0.45) + 1) / 2));
          voiceLevelNotifier.value = (current * 0.78).clamp(floor, 1.0);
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

  /// Sets text-to-speech playback rate (0.3 to 0.9).
  Future<void> setSpeechRate(double rate) async {
    try {
      await init();
      await _tts.setSpeechRate(rate.clamp(0.3, 0.9));
    } catch (e) {
      debugPrint('VoiceSpeechService setSpeechRate warning: $e');
    }
  }

  /// Speaks plain text out loud through the device speaker.
  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await init();
      final cleanText = text
          .replaceAll(RegExp(r'[*#_`\[\]]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      await stopListening();

      _isSpeaking = true;
      speakingNotifier.value = true;
      _startModulationLoop();
      await _tts.speak(cleanText);
    } catch (e) {
      _isSpeaking = false;
      speakingNotifier.value = false;
      _stopModulationIfIdle();
      debugPrint('VoiceSpeechService speak warning: $e');
    }
  }

  /// Stops current speech output.
  Future<void> stop() async {
    try {
      await _tts.stop();
      _isSpeaking = false;
      speakingNotifier.value = false;
      _stopModulationIfIdle();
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

  /// Initializes the platform speech-to-text engine.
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

          final onErr = _manualOnError;
          final onStop = _manualOnStop;
          _clearManualCallbacks();
          onErr?.call(friendly);
          onStop?.call();
        },
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _isListening = false;
            _stopModulationIfIdle();
            final onFinal = _manualOnFinal;
            final onStop = _manualOnStop;
            final pendingWords = _lastRecognizedWords.trim();
            final shouldDeliverFinal =
                !_manualFinalDelivered &&
                pendingWords.isNotEmpty &&
                onFinal != null;
            _manualFinalDelivered = true;
            _clearManualCallbacks();
            if (shouldDeliverFinal) {
              onFinal(pendingWords);
            }
            onStop?.call();
          }
        },
      );
      if (!_isSpeechInitialized) {
        speechErrorNotifier.value ??=
            'Speech recognition unavailable or microphone permission denied on this device/browser.';
      }
      return _isSpeechInitialized;
    } catch (e) {
      debugPrint('VoiceSpeechService STT init warning: $e');
      speechErrorNotifier.value = formatSpeechError(e.toString());
      return false;
    }
  }

  void _clearManualCallbacks() {
    _manualOnFinal = null;
    _manualOnStop = null;
    _manualOnError = null;
  }

  /// Starts push-to-talk listening. Returns true if the microphone started listening.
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
      debugPrint('VoiceSpeechService listen warning: $e');
      return false;
    }
  }

  /// Stops active listening.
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
}
