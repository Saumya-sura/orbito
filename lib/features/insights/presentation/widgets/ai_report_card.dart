import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../domain/models/ai_report.dart';

class AiReportCard extends StatelessWidget {
  final AiReport report;

  const AiReportCard({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Executive Summary Card
        CalmCard(
          padding: const EdgeInsets.all(18),
          backgroundColor: isDark
              ? CalmColors.darkSurfaceInset
              : CalmColors.lightPrimaryTint.withValues(alpha: 0.5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome, color: primaryColor, size: 18),
                  const SizedBox(width: 8),
                  const Text('Executive Synthesis', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Text(
                    '${report.periodStart} to ${report.periodEnd}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                report.rawSummary,
                style: const TextStyle(fontSize: 13, height: 1.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Section: What is Working
        if (report.whatIsWorking.isNotEmpty) ...[
          CalmCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 16),
                    SizedBox(width: 8),
                    Text('WHAT IS WORKING', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0, color: Colors.green)),
                  ],
                ),
                const SizedBox(height: 10),
                ...report.whatIsWorking.map((w) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                          Expanded(child: Text(w, style: const TextStyle(fontSize: 13, height: 1.4))),
                        ],
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Section: Friction Points
        if (report.frictionPoints.isNotEmpty) ...[
          CalmCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 16),
                    SizedBox(width: 8),
                    Text('FRICTION OBSERVED', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0, color: Colors.amber)),
                  ],
                ),
                const SizedBox(height: 10),
                ...report.frictionPoints.map((f) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                          Expanded(child: Text(f, style: const TextStyle(fontSize: 13, height: 1.4))),
                        ],
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Section: Adjustments for Next Week
        if (report.recommendedAdjustments.isNotEmpty) ...[
          CalmCard(
            padding: const EdgeInsets.all(16),
            borderColor: primaryColor.withValues(alpha: 0.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.tune, color: primaryColor, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'RECOMMENDED ADJUSTMENTS NEXT WEEK',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0, color: primaryColor),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...report.recommendedAdjustments.map((a) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.arrow_right, size: 16, color: primaryColor),
                          const SizedBox(width: 4),
                          Expanded(child: Text(a, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, height: 1.4))),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
