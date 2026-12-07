import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Offline synthesized ambient soundscapes (Android AudioTrack via MethodChannel).
class FocusSoundscapePlayer {
  static const MethodChannel _channel = MethodChannel('com.example.orbito/focus_alarm');
  static String _currentKind = 'off';
  static double _currentVolume = 0.45;

  static final ValueNotifier<String> activeSoundscapeNotifier =
      ValueNotifier<String>('off');

  static String get currentKind => _currentKind;
  static double get currentVolume => _currentVolume;

  static Future<void> start(String kind, {double? volume}) async {
    _currentKind = kind;
    if (volume != null) {
      _currentVolume = volume.clamp(0.05, 1.0);
    }
    activeSoundscapeNotifier.value = kind;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('startAmbientSound', {
        'kind': kind,
        'volume': _currentVolume,
      });
    } catch (_) {}
  }

  static Future<void> setVolume(double volume) async {
    _currentVolume = volume.clamp(0.05, 1.0);
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('setAmbientVolume', {'volume': _currentVolume});
    } catch (_) {}
  }

  static Future<void> stop() async {
    _currentKind = 'off';
    activeSoundscapeNotifier.value = 'off';
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('stopAmbientSound');
    } catch (_) {}
  }
}
