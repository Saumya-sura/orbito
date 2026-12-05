import 'dart:js_interop';
import 'dart:js_interop_unsafe';

class FocusChimePlayer {
  static JSObject? _audioCtx;

  static JSObject? _getAudioContext() {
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

  /// Must be called on a user gesture (like tapping Start Focus) so browser allows future chime playback
  static void unlockAudio() {
    try {
      final ctx = _getAudioContext();
      if (ctx == null) return;
      final state = ctx.getProperty('state'.toJS);
      if (state?.toString() == 'suspended') {
        ctx.callMethod('resume'.toJS);
      }
    } catch (_) {}
  }

  /// Plays a resonant Quiet Luxury 4-note ascending chime arpeggio via Web Audio API
  static void playChimeSequence() {
    try {
      final ctx = _getAudioContext();
      if (ctx == null) return;

      unlockAudio();

      final currentTimeAny = ctx.getProperty('currentTime'.toJS);
      final baseTime = (currentTimeAny as JSNumber?)?.toDartDouble ?? 0.0;

      // C5 (523.25), E5 (659.25), G5 (783.99), B5 (987.77), C6 (1046.50)
      const notes = [523.25, 659.25, 783.99, 987.77, 1046.50];
      for (int i = 0; i < notes.length; i++) {
        _scheduleTone(
          ctx: ctx,
          freq: notes[i],
          startTime: baseTime + (i * 0.16),
          duration: 0.75,
          peakGain: 0.14,
        );
      }
    } catch (_) {}
  }

  static void _scheduleTone({
    required JSObject ctx,
    required double freq,
    required double startTime,
    required double duration,
    required double peakGain,
  }) {
    final osc = ctx.callMethod<JSObject>('createOscillator'.toJS);
    final gain = ctx.callMethod<JSObject>('createGain'.toJS);
    final dest = ctx.getProperty<JSObject>('destination'.toJS);

    osc.setProperty('type'.toJS, 'sine'.toJS);
    final freqParam = osc.getProperty<JSObject>('frequency'.toJS);
    freqParam.callMethod('setValueAtTime'.toJS, freq.toJS, startTime.toJS);

    final gainParam = gain.getProperty<JSObject>('gain'.toJS);
    gainParam.callMethod('setValueAtTime'.toJS, 0.0001.toJS, startTime.toJS);
    gainParam.callMethod(
      'exponentialRampToValueAtTime'.toJS,
      peakGain.toJS,
      (startTime + 0.03).toJS,
    );
    gainParam.callMethod(
      'exponentialRampToValueAtTime'.toJS,
      0.0001.toJS,
      (startTime + duration).toJS,
    );

    osc.callMethod('connect'.toJS, gain);
    gain.callMethod('connect'.toJS, dest);

    osc.callMethod('start'.toJS, startTime.toJS);
    osc.callMethod('stop'.toJS, (startTime + duration + 0.02).toJS);
  }

  static void stopChime() {
    // Individual tones naturally fade; repeating loop stops immediately in FocusAlarmService
  }
}
