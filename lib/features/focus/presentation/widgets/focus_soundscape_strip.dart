import 'package:flutter/material.dart';
import 'package:orbito/core/services/focus_soundscape_player.dart';
import 'package:orbito/features/assistant/presentation/widgets/voice_modulation_bars.dart';

/// Compact ambient soundscape switcher & Multi-Track Layer Mixer (`Rain`, `Brown Noise`,
/// `Fireplace`, `40Hz Pulse`) with live equalizer bars and master volume control.
class FocusSoundscapeStrip extends StatefulWidget {
  final Color accentColor;

  const FocusSoundscapeStrip({
    super.key,
    this.accentColor = const Color(0xFF8EAA97),
  });

  @override
  State<FocusSoundscapeStrip> createState() => _FocusSoundscapeStripState();
}

class _FocusSoundscapeStripState extends State<FocusSoundscapeStrip>
    with SingleTickerProviderStateMixin {
  late AnimationController _waveCtrl;
  double _volume = FocusSoundscapePlayer.currentVolume;
  bool _showMixer = false;

  static const _options = [
    (id: 'off', label: 'Off', icon: Icons.volume_off_outlined),
    (id: 'soft_rain', label: 'Rain', icon: Icons.water_drop_outlined),
    (id: 'brown_noise', label: 'Brown Noise', icon: Icons.graphic_eq),
    (id: 'fireplace', label: 'Fireplace', icon: Icons.local_fire_department_outlined),
    (id: 'deep_pulse', label: 'Deep Pulse', icon: Icons.waves),
  ];

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: FocusSoundscapePlayer.activeSoundscapeNotifier,
      builder: (context, activeId, _) {
        final isPlaying = activeId != 'off';
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isPlaying
                  ? widget.accentColor.withValues(alpha: 0.45)
                  : Colors.white12,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.headphones_outlined,
                    size: 14,
                    color: isPlaying ? widget.accentColor : Colors.white54,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      activeId == 'custom_mix'
                          ? 'MULTI-TRACK MIX ACTIVE'
                          : (isPlaying ? 'AMBIENT SOUNDSCAPE ACTIVE' : 'AMBIENT SOUNDSCAPE'),
                      style: TextStyle(
                        color: isPlaying ? widget.accentColor : Colors.white60,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ),
                  if (isPlaying)
                    AnimatedBuilder(
                      animation: _waveCtrl,
                      builder: (_, _) => VoiceModulationBars(
                        level: _volume.clamp(0.35, 0.95),
                        phase: _waveCtrl.value,
                        active: true,
                        color: widget.accentColor,
                        barCount: 7,
                        maxHeight: 14,
                        barWidth: 2.4,
                      ),
                    ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => setState(() => _showMixer = !_showMixer),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: _showMixer
                            ? widget.accentColor.withValues(alpha: 0.22)
                            : Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.tune_rounded, size: 12, color: widget.accentColor),
                          const SizedBox(width: 4),
                          Text(
                            _showMixer ? 'Hide Mixer' : 'Mix',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: widget.accentColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _options.map((opt) {
                  final selected = activeId == opt.id;
                  return InkWell(
                    onTap: () {
                      if (opt.id == 'off') {
                        FocusSoundscapePlayer.stop();
                      } else {
                        FocusSoundscapePlayer.start(opt.id, volume: _volume);
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: selected
                            ? widget.accentColor.withValues(alpha: 0.22)
                            : Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected ? widget.accentColor : Colors.white12,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            opt.icon,
                            size: 13,
                            color: selected ? widget.accentColor : Colors.white70,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            opt.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? widget.accentColor : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (_showMixer)
                ValueListenableBuilder<Map<String, double>>(
                  valueListenable: FocusSoundscapePlayer.mixWeightsNotifier,
                  builder: (_, weights, _) => Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      children: [
                        for (final layer in _options.where((o) => o.id != 'off'))
                          Row(
                            children: [
                              Icon(layer.icon, size: 13, color: Colors.white60),
                              const SizedBox(width: 6),
                              SizedBox(
                                width: 72,
                                child: Text(
                                  layer.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                              ),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 2.5,
                                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
                                  ),
                                  child: Slider(
                                    value: weights[layer.id] ?? 0.0,
                                    min: 0.0,
                                    max: 1.0,
                                    activeColor: widget.accentColor,
                                    inactiveColor: Colors.white12,
                                    onChanged: (val) {
                                      final updated = Map<String, double>.from(weights);
                                      updated[layer.id] = val;
                                      FocusSoundscapePlayer.startMix(
                                        updated,
                                        volume: _volume,
                                      );
                                    },
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 32,
                                child: Text(
                                  '${((weights[layer.id] ?? 0.0) * 100).round()}%',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(color: Colors.white54, fontSize: 10),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              if (isPlaying) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.volume_down, size: 14, color: Colors.white54),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                        ),
                        child: Slider(
                          value: _volume,
                          min: 0.1,
                          max: 1.0,
                          activeColor: widget.accentColor,
                          inactiveColor: Colors.white12,
                          onChanged: (v) {
                            setState(() => _volume = v);
                            FocusSoundscapePlayer.setVolume(v);
                          },
                        ),
                      ),
                    ),
                    const Icon(Icons.volume_up, size: 14, color: Colors.white54),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
