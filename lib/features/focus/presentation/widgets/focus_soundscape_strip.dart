import 'package:flutter/material.dart';
import 'package:orbito/core/services/focus_soundscape_player.dart';
import 'package:orbito/features/assistant/presentation/widgets/voice_modulation_bars.dart';

/// Compact ambient soundscape switcher (`Off` • `Soft Rain` • `Brown Noise` • `Deep Pulse`)
/// with live equalizer indicator and volume slider.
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

  static const _options = [
    (id: 'off', label: 'Off', icon: Icons.volume_off_outlined),
    (id: 'soft_rain', label: 'Rain', icon: Icons.water_drop_outlined),
    (id: 'brown_noise', label: 'Brown Noise', icon: Icons.graphic_eq),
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
                      isPlaying ? 'AMBIENT SOUNDSCAPE ACTIVE' : 'AMBIENT SOUNDSCAPE',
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
                              fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                              color: selected ? widget.accentColor : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (isPlaying) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.volume_down, size: 15, color: Colors.white54),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2.5,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                        ),
                        child: Slider(
                          value: _volume,
                          min: 0.1,
                          max: 1.0,
                          activeColor: widget.accentColor,
                          onChanged: (val) {
                            setState(() => _volume = val);
                            FocusSoundscapePlayer.setVolume(val);
                          },
                        ),
                      ),
                    ),
                    Text(
                      '${(_volume * 100).round()}%',
                      style: const TextStyle(color: Colors.white60, fontSize: 10.5),
                    ),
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
