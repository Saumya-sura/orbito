import 'package:flutter/material.dart';
import 'package:orbito/shared/widgets/calm_card.dart';
import 'package:orbito/features/assistant/domain/services/assistant_intelligence_engine.dart';

class WorkloadRealityBanner extends StatelessWidget {
  final WorkloadRealityEvaluation evaluation;
  final VoidCallback onTriage;

  const WorkloadRealityBanner({
    super.key,
    required this.evaluation,
    required this.onTriage,
  });

  @override
  Widget build(BuildContext context) {
    if (!evaluation.isOverloaded) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: CalmCard(
        padding: const EdgeInsets.all(16),
        borderColor: Colors.amber.withValues(alpha: 0.5),
        backgroundColor: Colors.amber.withValues(alpha: 0.08),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.shield_outlined, color: Colors.amber, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'WORKLOAD REALITY CHECK',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8, color: Colors.amber),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    evaluation.recommendation,
                    style: const TextStyle(fontSize: 12, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: onTriage,
                    icon: const Icon(Icons.arrow_forward, size: 14, color: Colors.amber),
                    label: const Text('Triage Tasks to Tomorrow', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amber)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
