import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../focus/domain/models/focus_session.dart';

/// 24-Hour Radial "Peak Focus Heat Clock" plotting verified Focus sessions by hour of day (`00-23`).
class PeakFocusHeatClock extends StatelessWidget {
  final List<FocusSession> sessions;

  const PeakFocusHeatClock({
    super.key,
    required this.sessions,
  });

  static ({Map<int, int> hourlyMinutes, int? peakHour, int peakMinutes}) computeHourlyFocusMap(
    List<FocusSession> sessions,
  ) {
    final map = <int, int>{for (int h = 0; h < 24; h++) h: 0};
    for (final s in sessions) {
      if (!s.isCompleted) continue;
      final h = s.startedAt.hour.clamp(0, 23);
      map[h] = (map[h] ?? 0) + (s.actualDurationSeconds ~/ 60);
    }
    int? peakH;
    int peakM = 0;
    map.forEach((h, m) {
      if (m > peakM) {
        peakM = m;
        peakH = h;
      }
    });
    return (hourlyMinutes: map, peakHour: peakH, peakMinutes: peakM);
  }

  static String _fmtHour(int h) {
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12 $period';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final data = computeHourlyFocusMap(sessions);

    return CalmCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 16, color: primaryColor),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  '24-HOUR PEAK FOCUS HEAT CLOCK',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0),
                ),
              ),
              if (data.peakHour != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Peak: ${_fmtHour(data.peakHour!)} (${data.peakMinutes}m)',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: primaryColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: SizedBox(
              width: 170,
              height: 170,
              child: CustomPaint(
                painter: _HeatClockPainter(
                  hourlyMinutes: data.hourlyMinutes,
                  peakMinutes: math.max(data.peakMinutes, 1),
                  primaryColor: primaryColor,
                  isDark: isDark,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        data.peakHour != null ? _fmtHour(data.peakHour!) : '--',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: primaryColor,
                        ),
                      ),
                      const Text(
                        'Peak Hour',
                        style: TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              '12 AM (Top) • 6 AM (Right) • 12 PM (Bottom) • 6 PM (Left)',
              style: TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeatClockPainter extends CustomPainter {
  final Map<int, int> hourlyMinutes;
  final int peakMinutes;
  final Color primaryColor;
  final bool isDark;

  const _HeatClockPainter({
    required this.hourlyMinutes,
    required this.peakMinutes,
    required this.primaryColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = math.min(size.width, size.height) / 2 - 4;
    final innerR = outerR * 0.54;
    const sweep = (2 * math.pi) / 24;

    for (int h = 0; h < 24; h++) {
      final mins = hourlyMinutes[h] ?? 0;
      final intensity = mins <= 0 ? 0.0 : (mins / peakMinutes).clamp(0.18, 1.0);
      final startAngle = -math.pi / 2 + h * sweep + 0.03;
      final arcSweep = sweep - 0.06;

      final color = intensity <= 0
          ? (isDark ? Colors.white10 : Colors.black12)
          : primaryColor.withValues(alpha: 0.25 + intensity * 0.75);

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = outerR - innerR
        ..strokeCap = StrokeCap.butt
        ..color = color;

      final midR = (outerR + innerR) / 2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: midR),
        startAngle,
        arcSweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeatClockPainter oldDelegate) {
    return oldDelegate.hourlyMinutes != hourlyMinutes ||
        oldDelegate.peakMinutes != peakMinutes ||
        oldDelegate.primaryColor != primaryColor;
  }
}
