import 'dart:math' as math;
import 'package:flutter/material.dart';

class FocusReactorDial extends StatefulWidget {
  final double progress;
  final String formattedTime;
  final String phaseLabel;
  final String subLabel;
  final bool isRunning;
  final bool isBreak;
  final bool isOpenFlow;
  final Color accentColor;

  const FocusReactorDial({
    super.key,
    required this.progress,
    required this.formattedTime,
    required this.phaseLabel,
    required this.subLabel,
    required this.isRunning,
    this.isBreak = false,
    this.isOpenFlow = false,
    this.accentColor = const Color(0xFF8EAA97),
  });

  @override
  State<FocusReactorDial> createState() => _FocusReactorDialState();
}

class _FocusReactorDialState extends State<FocusReactorDial>
    with SingleTickerProviderStateMixin {
  late AnimationController _breatheController;

  @override
  void initState() {
    super.initState();
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _breatheController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _breatheController,
      builder: (context, _) {
        final pulse = widget.isRunning ? _breatheController.value : 0.2;
        return SizedBox(
          width: 248,
          height: 248,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Ambient outer aura glow
              Container(
                width: 224 + (pulse * 14),
                height: 224 + (pulse * 14),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: widget.accentColor.withValues(alpha: 0.10 + (pulse * 0.14)),
                      blurRadius: 34,
                      spreadRadius: 4,
                    ),
                  ],
                ),
              ),
              // Custom painted chronograph dial
              SizedBox(
                width: 228,
                height: 228,
                child: CustomPaint(
                  painter: _FocusReactorPainter(
                    progress: widget.progress,
                    accentColor: widget.accentColor,
                    isRunning: widget.isRunning,
                    pulse: pulse,
                  ),
                ),
              ),
              // Center typography readout
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: widget.accentColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: widget.accentColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        widget.phaseLabel,
                        style: TextStyle(
                          color: widget.accentColor,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.formattedTime,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 44,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1.2,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.subLabel,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FocusReactorPainter extends CustomPainter {
  final double progress;
  final Color accentColor;
  final bool isRunning;
  final double pulse;

  _FocusReactorPainter({
    required this.progress,
    required this.accentColor,
    required this.isRunning,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 12;

    // 1. Dark Sanctuary interior circle
    final bgPaint = Paint()
      ..color = const Color(0xFF101512)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius - 6, bgPaint);

    // 2. Chronograph 60-tick markers
    const tickCount = 60;
    for (int i = 0; i < tickCount; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i / tickCount);
      final isMajor = i % 5 == 0;
      final innerR = radius - (isMajor ? 14 : 9);
      final outerR = radius - 3;

      final tickFraction = i / tickCount;
      final isLit = tickFraction <= progress;

      final tickPaint = Paint()
        ..color = isLit
            ? accentColor.withValues(alpha: isMajor ? 0.95 : 0.65)
            : Colors.white.withValues(alpha: isMajor ? 0.16 : 0.07)
        ..strokeWidth = isMajor ? 2.0 : 1.1
        ..strokeCap = StrokeCap.round;

      final p1 = Offset(center.dx + innerR * math.cos(angle), center.dy + innerR * math.sin(angle));
      final p2 = Offset(center.dx + outerR * math.cos(angle), center.dy + outerR * math.sin(angle));
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 3. Base track ring
    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0;
    canvas.drawCircle(center, radius, trackPaint);

    // 4. Sweeping progress arc
    if (progress > 0) {
      final arcPaint = Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round;
      final sweep = (progress.clamp(0.0, 1.0)) * 2 * math.pi;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweep,
        false,
        arcPaint,
      );

      // Glowing tip dot
      final tipAngle = -math.pi / 2 + sweep;
      final tipPos = Offset(
        center.dx + radius * math.cos(tipAngle),
        center.dy + radius * math.sin(tipAngle),
      );
      final tipGlow = Paint()
        ..color = Colors.white
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, isRunning ? 5 + (pulse * 4) : 3);
      canvas.drawCircle(tipPos, 5.5, tipGlow);
      canvas.drawCircle(tipPos, 3.5, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _FocusReactorPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.isRunning != isRunning ||
        oldDelegate.pulse != pulse;
  }
}
