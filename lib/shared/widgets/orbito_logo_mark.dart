import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/color_palette.dart';

/// Signature **Logo B — Spatial Glass Portal (Dark App Icon)** brand emblem for Orbito.
///
/// Renders a dark frosted squircle badge (`26%` radius with subtle radial midnight gradient
/// and specular glass rim) framing two interlocking optical glass rings, matching Option 3
/// (Vision Spatial Glass) by default and harmonizing automatically across Themes 3–12.
class OrbitoLogoMark extends StatelessWidget {
  final double size;
  final bool showBadge;
  final bool useActiveTheme;

  const OrbitoLogoMark({
    super.key,
    this.size = 36,
    this.showBadge = true,
    this.useActiveTheme = true,
  });

  @override
  Widget build(BuildContext context) {
    final spec = context.orbitoTheme;
    final darkPalette = useActiveTheme
        ? OrbitoThemePalettes.forTheme(spec.visualTheme).dark
        : OrbitoThemePalettes.forTheme(OrbitoVisualTheme.spatial).dark;

    if (!showBadge) {
      return SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _SpatialGlassPortalPainter(
            primary: darkPalette.primary,
            secondary: darkPalette.secondary,
            specularText: darkPalette.textMain,
          ),
        ),
      );
    }

    final radius = size * 0.26;
    final markSize = size * 0.72;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: RadialGradient(
          center: const Alignment(-0.50, -0.60), // 25%, 20%
          radius: 1.05,
          colors: [
            darkPalette.surface,
            darkPalette.bg,
          ],
        ),
        border: Border.all(
          color: darkPalette.border,
          width: math.max(0.9, size * 0.03),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: size * 0.28,
            offset: Offset(0, size * 0.08),
          ),
          BoxShadow(
            color: darkPalette.primary.withValues(alpha: 0.14),
            blurRadius: size * 0.22,
          ),
        ],
      ),
      child: Center(
        child: SizedBox.square(
          dimension: markSize,
          child: CustomPaint(
            painter: _SpatialGlassPortalPainter(
              primary: darkPalette.primary,
              secondary: darkPalette.secondary,
              specularText: darkPalette.textMain,
            ),
          ),
        ),
      ),
    );
  }
}

class _SpatialGlassPortalPainter extends CustomPainter {
  final Color primary;
  final Color secondary;
  final Color specularText;

  const _SpatialGlassPortalPainter({
    required this.primary,
    required this.secondary,
    required this.specularText,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0;

    // Circle 1: lower-left frosted lens ring (cx=43, cy=54, r=24)
    final backCenter = Offset(43 * s, 54 * s);
    final backRadius = 24 * s;
    final backRect = Rect.fromCircle(center: backCenter, radius: backRadius);

    final backFillPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          secondary.withValues(alpha: 0.85 * 0.28),
          primary.withValues(alpha: 0.18 * 0.28),
        ],
      ).createShader(backRect);
    canvas.drawCircle(backCenter, backRadius, backFillPaint);

    final backStrokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.25, 4.0 * s)
      ..color = secondary.withValues(alpha: 0.70);
    canvas.drawCircle(backCenter, backRadius, backStrokePaint);

    // Circle 2: upper-right frosted lens ring (cx=56, cy=44, r=25)
    final frontCenter = Offset(56 * s, 44 * s);
    final frontRadius = 25 * s;
    final frontRect = Rect.fromCircle(center: frontCenter, radius: frontRadius);

    final frontFillPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          primary.withValues(alpha: 0.95 * 0.24),
          secondary.withValues(alpha: 0.35 * 0.24),
        ],
      ).createShader(frontRect);
    canvas.drawCircle(frontCenter, frontRadius, frontFillPaint);

    final frontStrokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, 5.5 * s)
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          primary.withValues(alpha: 0.95),
          secondary.withValues(alpha: 0.35),
        ],
      ).createShader(frontRect);
    canvas.drawCircle(frontCenter, frontRadius, frontStrokePaint);

    // Core portal dot (cx=56, cy=44, r=9.5)
    final corePaint = Paint()
      ..style = PaintingStyle.fill
      ..color = primary;
    canvas.drawCircle(frontCenter, 9.5 * s, corePaint);

    // Inner specular highlight ring (cx=56, cy=44, r=15)
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.9, 1.8 * s)
      ..color = specularText.withValues(alpha: 0.32);
    canvas.drawCircle(frontCenter, 15.0 * s, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _SpatialGlassPortalPainter oldDelegate) {
    return oldDelegate.primary != primary ||
        oldDelegate.secondary != secondary ||
        oldDelegate.specularText != specularText;
  }
}
