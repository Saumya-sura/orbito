import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';

/// Offline Web Audio synthesized ambient soundscapes (Brown Noise, Soft Rain, Deep Pulse).
class FocusSoundscapePlayer {
  static JSObject? _audioCtx;
  static JSObject? _masterGain;
  static final List<JSObject> _activeNodes = [];
  static String _currentKind = 'off';
  static double _currentVolume = 0.45;

  static final ValueNotifier<String> activeSoundscapeNotifier =
      ValueNotifier<String>('off');

  static String get currentKind => _currentKind;
  static double get currentVolume => _currentVolume;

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
    await stop();
    if (kind == 'off') return;
    _currentKind = kind;
    if (volume != null) {
      _currentVolume = volume.clamp(0.05, 1.0);
    }
    activeSoundscapeNotifier.value = kind;

    try {
      final ctx = _ensureContext();
      if (ctx == null) return;
      final state = ctx.getProperty('state'.toJS)?.toString();
      if (state == 'suspended') {
        ctx.callMethod('resume'.toJS);
      }

      final gain = ctx.callMethod<JSObject>('createGain'.toJS);
      final dest = ctx.getProperty<JSObject>('destination'.toJS);
      final gainParam = gain.getProperty<JSObject>('gain'.toJS);
      gainParam.setProperty('value'.toJS, (_currentVolume * 0.45).toJS);
      gain.callMethod('connect'.toJS, dest);
      _masterGain = gain;

      if (kind == 'deep_pulse') {
        for (final freq in [110.0, 164.81, 220.0]) {
          final osc = ctx.callMethod<JSObject>('createOscillator'.toJS);
          final g = ctx.callMethod<JSObject>('createGain'.toJS);
          osc.setProperty('type'.toJS, 'sine'.toJS);
          osc.getProperty<JSObject>('frequency'.toJS).setProperty('value'.toJS, freq.toJS);
          g.getProperty<JSObject>('gain'.toJS).setProperty('value'.toJS, (0.22 / (freq / 110.0)).toJS);
          osc.callMethod('connect'.toJS, g);
          g.callMethod('connect'.toJS, gain);
          osc.callMethod('start'.toJS);
          _activeNodes.add(osc);
        }
        return;
      }

      // 3-second seamless noise buffer for brown_noise or soft_rain
      final sampleRate =
          (ctx.getProperty('sampleRate'.toJS) as JSNumber?)?.toDartDouble.toInt() ?? 44100;
      final length = sampleRate * 3;
      final buffer = ctx.callMethod<JSObject>(
        'createBuffer'.toJS,
        1.toJS,
        length.toJS,
        sampleRate.toJS,
      );
      final data = Float32List(length);
      final rng = math.Random(19);
      double acc = 0.0;
      for (int i = 0; i < length; i++) {
        final white = rng.nextDouble() * 2.0 - 1.0;
        if (kind == 'brown_noise') {
          acc = (acc + 0.02 * white) / 1.02;
          data[i] = (acc * 3.0).clamp(-0.9, 0.9);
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
      src.callMethod('connect'.toJS, gain);
      src.callMethod('start'.toJS);
      _activeNodes.add(src);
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

  static Future<void> stop() async {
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
  }
}
