import 'package:flutter/material.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/assistant/domain/models/weekly_focus_contract.dart';

class WeeklyFocusContractDialog extends StatelessWidget {
  final WeeklyFocusContract contract;
  final VoidCallback onApprove;

  const WeeklyFocusContractDialog({
    super.key,
    required this.contract,
    required this.onApprove,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      title: Row(
        children: [
          Icon(Icons.workspace_premium_outlined, color: primaryColor, size: 22),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Sunday Focus Contract',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Week of ${contract.weekStartDate} to ${contract.weekEndDate}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
            ),
            const SizedBox(height: 10),
            Text(
              contract.strategicRationale,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            const Text('3 STRATEGIC ANCHORS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
            const SizedBox(height: 8),
            ...contract.strategicOutcomes.asMap().entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 10,
                      backgroundColor: primaryColor,
                      child: Text('${entry.key + 1}', style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(entry.value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                  ],
                ),
              );
            }),
          ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Review Later')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
          onPressed: () {
            onApprove();
            Navigator.pop(context);
          },
          child: const Text('Approve & Lock In Focus'),
        ),
      ],
    );
  }
}
