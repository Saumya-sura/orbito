import 'package:flutter/material.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/assistant/domain/services/executive_dossier_service.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/goals/domain/models/goal.dart';
import 'jarvis_focus_sprint_dialog.dart';

class PreTaskDossierSheet extends StatelessWidget {
  final TaskItem task;
  final List<Note> allNotes;
  final List<Goal> allGoals;

  const PreTaskDossierSheet({
    super.key,
    required this.task,
    required this.allNotes,
    required this.allGoals,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    final dossier = ExecutiveDossierService.compileDossier(
      task: task,
      allNotes: allNotes,
      allGoals: allGoals,
    );

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF121614) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: isDark ? const Color(0xFF253329) : const Color(0xFFE2E0D8)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF334438) : const Color(0xFFD6D4CC),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF8EAA97).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'EXECUTIVE DOSSIER',
                  style: TextStyle(
                    color: Color(0xFF8EAA97),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            dossier.taskTitle,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 14),

          // Spoken Audio Briefing Preview
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF19201C) : const Color(0xFFF3F5F3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? const Color(0xFF28382D) : const Color(0xFFE1E5E1),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.volume_up_outlined, size: 18, color: Color(0xFF8EAA97)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    dossier.spokenBriefing,
                    style: TextStyle(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3-Bullet Strategic Matrix
          _buildDossierCard(
            context: context,
            icon: Icons.checklist_rtl,
            title: 'Subtask & Progress Trajectory',
            content: dossier.progressBullet,
            color: Colors.teal,
            isDark: isDark,
          ),
          const SizedBox(height: 10),
          _buildDossierCard(
            context: context,
            icon: Icons.psychology_outlined,
            title: 'Second Brain Context',
            content: dossier.secondBrainBullet,
            color: Colors.indigo,
            isDark: isDark,
          ),
          const SizedBox(height: 10),
          _buildDossierCard(
            context: context,
            icon: Icons.track_changes_outlined,
            title: 'Strategic Goal Milestone Alignment',
            content: dossier.strategicAlignmentBullet,
            color: Colors.amber,
            isDark: isDark,
          ),
          const SizedBox(height: 20),

          // Action Launch Sprint
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: Text(
                'Initiate ${task.estimatedDurationMinutes > 0 ? task.estimatedDurationMinutes : 45}m Deep Focus',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: isDark ? Colors.black : Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (ctx) => JarvisFocusSprintDialog(
                    taskTitle: task.title,
                    sprintMinutes: task.estimatedDurationMinutes > 0 ? task.estimatedDurationMinutes : 45,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDossierCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String content,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161D19) : const Color(0xFFF9F9F7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF26332A) : const Color(0xFFEAE8E2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: isDark ? const Color(0xFF8EAA97) : const Color(0xFF3D5A45),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  content,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: isDark ? CalmColors.darkTextMain : CalmColors.lightTextMain,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
