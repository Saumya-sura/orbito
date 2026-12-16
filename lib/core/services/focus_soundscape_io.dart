import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Offline synthesized ambient soundscapes & multi-track mix coordinator (IO / Android).
class FocusSoundscapePlayer {
  static const MethodChannel _channel = MethodChannel('com.example.orbito/focus_alarm');
  static String _currentKind = 'off';
  static double _currentVolume = 0.45;
  static Map<String, double> _mixWeights = const {
    'soft_rain': 0.0,
    'brown_noise': 0.0,
    'fireplace': 0.0,
    'deep_pulse': 0.0,
  };

  static final ValueNotifier<String> activeSoundscapeNotifier =
      ValueNotifier<String>('off');
  static final ValueNotifier<Map<String, double>> mixWeightsNotifier =
      ValueNotifier<Map<String, double>>(_mixWeights);

  static String get currentKind => _currentKind;
  static double get currentVolume => _currentVolume;
  static Map<String, double> get currentMixWeights => Map.unmodifiable(_mixWeights);

  static Future<void> start(String kind, {double? volume}) async {
    if (kind == 'off') {
      await stop();
      return;
    }
    await startMix(
      {
        'soft_rain': kind == 'soft_rain' ? 0.85 : 0.0,
        'brown_noise': kind == 'brown_noise' ? 0.85 : 0.0,
        'fireplace': kind == 'fireplace' ? 0.85 : 0.0,
        'deep_pulse': kind == 'deep_pulse' ? 0.85 : 0.0,
      },
      volume: volume,
      label: kind,
    );
  }

  /// Blends multi-track ambient weights; Android native channel plays the dominant layer.
  static Future<void> startMix(
    Map<String, double> weights, {
    double? volume,
    String? label,
  }) async {
    final sanitized = <String, double>{
      'soft_rain': (weights['soft_rain'] ?? 0.0).clamp(0.0, 1.0),
      'brown_noise': (weights['brown_noise'] ?? 0.0).clamp(0.0, 1.0),
      'fireplace': (weights['fireplace'] ?? 0.0).clamp(0.0, 1.0),
      'deep_pulse': (weights['deep_pulse'] ?? 0.0).clamp(0.0, 1.0),
    };
    final activeLayers = sanitized.entries.where((e) => e.value > 0.02).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    _mixWeights = sanitized;
    mixWeightsNotifier.value = Map.unmodifiable(sanitized);

    if (activeLayers.isEmpty) {
      await stop();
      return;
    }

    if (volume != null) {
      _currentVolume = volume.clamp(0.05, 1.0);
    }
    final resolvedLabel = label ?? (activeLayers.length > 1 ? 'custom_mix' : activeLayers.first.key);
    _currentKind = resolvedLabel;
    activeSoundscapeNotifier.value = resolvedLabel;

    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final dominant = activeLayers.first;
    final nativeKind = dominant.key == 'fireplace' ? 'brown_noise' : dominant.key;
    try {
      await _channel.invokeMethod('startAmbientSound', {
        'kind': nativeKind,
        'volume': (_currentVolume * dominant.value).clamp(0.05, 1.0),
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

  static Future<void> stop({bool resetMix = true}) async {
    _currentKind = 'off';
    activeSoundscapeNotifier.value = 'off';
    if (resetMix) {
      _mixWeights = const {
        'soft_rain': 0.0,
        'brown_noise': 0.0,
        'fireplace': 0.0,
        'deep_pulse': 0.0,
      };
      mixWeightsNotifier.value = _mixWeights;
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('stopAmbientSound');
    } catch (_) {}
  }
}
