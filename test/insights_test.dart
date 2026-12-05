import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/insights/domain/models/ai_report.dart';

void main() {
  group('Personal Insights and AI Report Tests', () {
    test('AiReport correctly parses structured observations, friction points, and recommendations', () {
      final report = AiReport(
        id: 'rep_1',
        periodStart: '2026-11-14',
        periodEnd: '2026-11-28',
        keyObservations: const ['Reading consistency is high on weekdays (92%)'],
        whatIsWorking: const ['Morning startup routine completed 12 of 14 days'],
        frictionPoints: const ['DSA practice postponed 4 times after 8:00 PM'],
        recommendedAdjustments: const [
          'Move DSA practice to 8:30 AM before work',
          'Reduce weekend habit load from 8 to 4 habits',
        ],
        rawSummary: 'Strong momentum on planned weekdays. Consolidate weekend targets.',
        createdAt: DateTime(2026, 11, 28),
      );

      final map = report.toMap();
      final reconstituted = AiReport.fromMap(map);

      expect(reconstituted.id, 'rep_1');
      expect(reconstituted.whatIsWorking.length, 1);
      expect(reconstituted.frictionPoints.length, 1);
      expect(reconstituted.recommendedAdjustments.length, 2);
      expect(reconstituted.rawSummary, contains('Strong momentum'));
    });
  });
}
