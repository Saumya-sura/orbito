import 'package:flutter/material.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/assistant/domain/services/next_best_action_engine.dart';

class NextBestActionCard extends StatelessWidget {
  final NextBestActionRecommendation recommendation;
  final VoidCallback onStartSprint;
  final VoidCallback onOpenDossier;

  const NextBestActionCard({
    super.key,
    required this.recommendation,
    required this.onStartSprint,
    required this.onOpenDossier,
  });

  @override
  Widget build(BuildContext context) {
    final spec = context.orbitoTheme;
    final p = spec.palette;
    final accent = p.primary;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(p.glowStart, p.usesGlass ? p.glassSurface : p.surface),
            Color.alphaBlend(p.glowEnd, p.surface),
          ],
        ),
        borderRadius: BorderRadius.circular(p.cardRadius),
        border: Border.all(
          color: accent.withValues(alpha: spec.isDark ? 0.38 : 0.32),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Reactor dot + Impact Badge + Duration
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: accent, blurRadius: 6, spreadRadius: 1),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    recommendation.impactBadge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accent,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.9,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.timer_outlined, size: 13, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    '${recommendation.targetSprintMinutes}m sprint',
                    style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Title
          Text(
            recommendation.headline,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),

          // Action Rationale
          Text(
            recommendation.rationale,
            style: TextStyle(
              fontSize: 12,
              color: p.textMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),

          // Buttons Row
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Start Focus Sprint', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: p.onPrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: onStartSprint,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.article_outlined, size: 14),
                  label: const Text('Dossier', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.textMain,
                    side: BorderSide(color: p.border),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: onOpenDossier,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
