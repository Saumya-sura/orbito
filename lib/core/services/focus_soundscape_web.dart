import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';

/// Offline Web Audio multi-track ambient soundscape engine supporting both presets
/// and simultaneous blended layers (`soft_rain`, `brown_noise`, `fireplace`, `deep_pulse`).
class FocusSoundscapePlayer {
  static JSObject? _audioCtx;
  static JSObject? _masterGain;
  static final List<JSObject> _activeNodes = [];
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

  static JSObject? _ensureContext() {
    if (_audioCtx != null) return _audioCtx;
    try {
      final ctor = globalContext.getProperty('AudioContext'.toJS) ??
          globalContext.getProperty('webkitAudioContext'.toJS);
      if (ctor != null && ctor.isA<JSFunction>()) {
        _audioCtx = (ctor as JSFunction).callAsConstructor<JSObject>();
        return _audioCtx;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> start(String kind, {double? volume}) async {
    if (kind == 'off') {
      await stop();
      return;
    }
    final nextWeights = <String, double>{
      'soft_rain': kind == 'soft_rain' ? 0.85 : 0.0,
      'brown_noise': kind == 'brown_noise' ? 0.85 : 0.0,
      'fireplace': kind == 'fireplace' ? 0.85 : 0.0,
      'deep_pulse': kind == 'deep_pulse' ? 0.85 : 0.0,
    };
    await startMix(nextWeights, volume: volume, label: kind);
  }

  /// Plays multiple blended ambient channels simultaneously on Web Audio.
  static Future<void> startMix(
    Map<String, double> weights, {
    double? volume,
    String? label,
  }) async {
    await stop(resetMix: false);
    final sanitized = <String, double>{
      'soft_rain': (weights['soft_rain'] ?? 0.0).clamp(0.0, 1.0),
      'brown_noise': (weights['brown_noise'] ?? 0.0).clamp(0.0, 1.0),
      'fireplace': (weights['fireplace'] ?? 0.0).clamp(0.0, 1.0),
      'deep_pulse': (weights['deep_pulse'] ?? 0.0).clamp(0.0, 1.0),
    };
    final activeLayers = sanitized.entries.where((e) => e.value > 0.02).toList();
    _mixWeights = sanitized;
    mixWeightsNotifier.value = Map.unmodifiable(sanitized);

    if (activeLayers.isEmpty) {
      await stop(resetMix: true);
      return;
    }

    if (volume != null) {
      _currentVolume = volume.clamp(0.05, 1.0);
    }
    final resolvedLabel = label ?? (activeLayers.length > 1 ? 'custom_mix' : activeLayers.first.key);
    _currentKind = resolvedLabel;
    activeSoundscapeNotifier.value = resolvedLabel;

    try {
      final ctx = _ensureContext();
      if (ctx == null) return;
      final state = ctx.getProperty('state'.toJS)?.toString();
      if (state == 'suspended') {
        ctx.callMethod('resume'.toJS);
      }

      final master = ctx.callMethod<JSObject>('createGain'.toJS);
      final dest = ctx.getProperty<JSObject>('destination'.toJS);
      master.getProperty<JSObject>('gain'.toJS).setProperty('value'.toJS, (_currentVolume * 0.45).toJS);
      master.callMethod('connect'.toJS, dest);
      _masterGain = master;

      for (final entry in activeLayers) {
        final layerGain = ctx.callMethod<JSObject>('createGain'.toJS);
        layerGain.getProperty<JSObject>('gain'.toJS).setProperty('value'.toJS, entry.value.toJS);
        layerGain.callMethod('connect'.toJS, master);

        if (entry.key == 'deep_pulse') {
          for (final freq in [110.0, 150.0, 220.0]) {
            final osc = ctx.callMethod<JSObject>('createOscillator'.toJS);
            final g = ctx.callMethod<JSObject>('createGain'.toJS);
            osc.setProperty('type'.toJS, 'sine'.toJS);
            osc.getProperty<JSObject>('frequency'.toJS).setProperty('value'.toJS, freq.toJS);
            g.getProperty<JSObject>('gain'.toJS).setProperty('value'.toJS, (0.18 / (freq / 110.0)).toJS);
            osc.callMethod('connect'.toJS, g);
            g.callMethod('connect'.toJS, layerGain);
            osc.callMethod('start'.toJS);
            _activeNodes.add(osc);
          }
          continue;
        }

        final sampleRate =
            (ctx.getProperty('sampleRate'.toJS) as JSNumber?)?.toDartDouble.toInt() ?? 44100;
        final length = sampleRate * 3;
        final buffer = ctx.callMethod<JSObject>('createBuffer'.toJS, 1.toJS, length.toJS, sampleRate.toJS);
        final data = Float32List(length);
        final rng = math.Random(entry.key.hashCode);
        double acc = 0.0;
        for (int i = 0; i < length; i++) {
          final white = rng.nextDouble() * 2.0 - 1.0;
          if (entry.key == 'brown_noise') {
            acc = (acc + 0.02 * white) / 1.02;
            data[i] = (acc * 3.0).clamp(-0.9, 0.9);
          } else if (entry.key == 'fireplace') {
            acc = acc * 0.94 + white * 0.06;
            final crackle = rng.nextInt(420) == 0 ? (rng.nextDouble() - 0.5) * 0.65 : 0.0;
            data[i] = ((acc * 1.8) + crackle).clamp(-0.9, 0.9);
          } else {
            acc = acc * 0.86 + white * 0.14;
            final droplet = rng.nextInt(180) == 0 ? (rng.nextDouble() - 0.5) * 0.35 : 0.0;
            data[i] = ((acc * 1.4) + droplet).clamp(-0.9, 0.9);
          }
        }
        buffer.callMethod('copyToChannel'.toJS, data.toJS, 0.toJS);

        final src = ctx.callMethod<JSObject>('createBufferSource'.toJS);
        src.setProperty('buffer'.toJS, buffer);
        src.setProperty('loop'.toJS, true.toJS);
        src.callMethod('connect'.toJS, layerGain);
        src.callMethod('start'.toJS);
        _activeNodes.add(src);
      }
    } catch (_) {}
  }

  static Future<void> setVolume(double volume) async {
    _currentVolume = volume.clamp(0.05, 1.0);
    try {
      final g = _masterGain;
      if (g != null) {
        g.getProperty<JSObject>('gain'.toJS).setProperty(
              'value'.toJS,
              (_currentVolume * 0.45).toJS,
            );
      }
    } catch (_) {}
  }

  static Future<void> stop({bool resetMix = true}) async {
    for (final node in _activeNodes) {
      try {
        node.callMethod('stop'.toJS);
        node.callMethod('disconnect'.toJS);
      } catch (_) {}
    }
    _activeNodes.clear();
    try {
      _masterGain?.callMethod('disconnect'.toJS);
    } catch (_) {}
    _masterGain = null;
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
  }
}
