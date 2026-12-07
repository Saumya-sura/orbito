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
  final double size;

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
    this.size = 248,
  });

  @override
  State<FocusReactorDial> createState() => _FocusReactorDialState();
}

class _FocusReactorDialState extends State<FocusReactorDial>
    with TickerProviderStateMixin {
  late AnimationController _breatheController;
  late AnimationController _orbitController;

  @override
  void initState() {
    super.initState();
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
  }

  @override
  void dispose() {
    _breatheController.dispose();
    _orbitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveAccent = widget.isBreak
        ? const Color(0xFFD4A253)
        : (widget.isOpenFlow ? const Color(0xFF7CA5B8) : widget.accentColor);
    final dialScale = widget.size / 248.0;

    return AnimatedBuilder(
      animation: Listenable.merge([_breatheController, _orbitController]),
      builder: (context, _) {
        final pulse = widget.isRunning ? _breatheController.value : 0.2;
        final orbitPhase = widget.isRunning ? _orbitController.value : 0.0;
        final haloSize = (224 * dialScale) + (pulse * 14 * dialScale);
        final canvasSize = 228 * dialScale;

        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Ambient outer aura glow
              Container(
                width: haloSize,
                height: haloSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: effectiveAccent.withValues(alpha: 0.12 + (pulse * 0.16)),
                      blurRadius: 36 * dialScale,
                      spreadRadius: 4 * dialScale,
                    ),
                  ],
                ),
              ),
              // Custom painted chronograph dial with orbiting satellite
              SizedBox(
                width: canvasSize,
                height: canvasSize,
                child: CustomPaint(
                  painter: _FocusReactorPainter(
                    progress: widget.progress,
                    accentColor: effectiveAccent,
                    secondaryColor: widget.isBreak
                        ? const Color(0xFFE69D45)
                        : const Color(0xFFB5D1BE),
                    isRunning: widget.isRunning,
                    pulse: pulse,
                    orbitPhase: orbitPhase,
                  ),
                ),
              ),
              // Center typography readout
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 24 * dialScale),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: effectiveAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: effectiveAccent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        widget.phaseLabel,
                        style: TextStyle(
                          color: effectiveAccent,
                          fontSize: (9 * dialScale).clamp(8.5, 11.5),
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    SizedBox(height: 10 * dialScale),
                    Text(
                      widget.formattedTime,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: (44 * dialScale).clamp(38.0, 56.0),
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1.2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    SizedBox(height: 6 * dialScale),
                    Text(
                      widget.subLabel,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: (11 * dialScale).clamp(10.5, 13.5),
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
  final Color secondaryColor;
  final bool isRunning;
  final double pulse;
  final double orbitPhase;

  _FocusReactorPainter({
    required this.progress,
    required this.accentColor,
    required this.secondaryColor,
    required this.isRunning,
    required this.pulse,
    required this.orbitPhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 14;

    // 1. Dark Sanctuary interior circle
    final bgPaint = Paint()
      ..color = const Color(0xFF101512)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius - 6, bgPaint);

    // 2. Subtle outer orbital ring + orbiting satellite marker when active
    final orbitRadius = radius + 8;
    canvas.drawCircle(
      center,
      orbitRadius,
      Paint()
        ..color = accentColor.withValues(alpha: isRunning ? 0.18 : 0.07)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    if (isRunning) {
      final satAngle = -math.pi / 2 + (orbitPhase * 2 * math.pi);
      final satPos = Offset(
        center.dx + orbitRadius * math.cos(satAngle),
        center.dy + orbitRadius * math.sin(satAngle),
      );
      canvas.drawCircle(
        satPos,
        2.5,
        Paint()..color = accentColor.withValues(alpha: 0.85),
      );
    }

    // 3. Chronograph 60-tick markers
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
            : Colors.white.withValues(alpha: isMajor ? 0.18 : 0.08)
        ..strokeWidth = isMajor ? 2.0 : 1.1
        ..strokeCap = StrokeCap.round;

      final p1 = Offset(center.dx + innerR * math.cos(angle), center.dy + innerR * math.sin(angle));
      final p2 = Offset(center.dx + outerR * math.cos(angle), center.dy + outerR * math.sin(angle));
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 4. Base track ring
    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0;
    canvas.drawCircle(center, radius, trackPaint);

    // 5. Gradient sweeping progress arc
    if (progress > 0) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      final arcPaint = Paint()
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: 1.5 * math.pi,
          colors: [secondaryColor, accentColor],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round;
      final sweep = (progress.clamp(0.0, 1.0)) * 2 * math.pi;
      canvas.drawArc(
        rect,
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
        oldDelegate.pulse != pulse ||
        oldDelegate.orbitPhase != orbitPhase;
  }
}
