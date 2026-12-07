import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Compact audio equalizer widget reacting cleanly to normalized voice level (`0..1`).
class VoiceModulationBars extends StatelessWidget {
  final double level;
  final double phase;
  final bool active;
  final Color color;
  final int barCount;
  final double maxHeight;
  final double barWidth;

  const VoiceModulationBars({
    super.key,
    required this.level,
    required this.phase,
    required this.active,
    required this.color,
    this.barCount = 9,
    this.maxHeight = 22,
    this.barWidth = 3,
  });

  @override
  Widget build(BuildContext context) {
    final center = (barCount - 1) / 2.0;
    final intensity = active ? level.clamp(0.12, 1.0) : 0.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(barCount, (index) {
        final distanceFactor =
            1.0 - ((index - center).abs() / (center == 0 ? 1 : center + 0.6));
        final harmonic = 0.55 +
            0.45 * math.sin((phase * math.pi * 2) + (index * 0.95)).abs();
        final barHeight = active
            ? (4.0 + (maxHeight - 4.0) * intensity * distanceFactor * harmonic)
                .clamp(4.0, maxHeight)
            : 4.0;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 85),
          margin: const EdgeInsets.symmetric(horizontal: 1.8),
          width: barWidth,
          height: barHeight,
          decoration: BoxDecoration(
            color: color.withValues(alpha: active ? 0.9 : 0.35),
            borderRadius: BorderRadius.circular(barWidth),
          ),
        );
      }),
    );
  }
}
