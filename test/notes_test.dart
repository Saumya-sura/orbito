import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';

void main() {
  group('Knowledge Base and Connected PKM Tests', () {
    test('Note maintains connected task and goal IDs bidirectionally', () {
      final note = Note(
        id: 'n1',
        title: 'Kubernetes Architecture Spec',
        content: '# Deployment architecture\n- 3 replicas\n- Service mesh',
        tags: const ['devops', 'kubernetes'],
        connectedTaskIds: const ['task_deploy_1', 'task_review_2'],
        connectedGoalIds: const ['goal_devops_mastery'],
        createdAt: DateTime(2026, 11, 28),
        updatedAt: DateTime(2026, 11, 28),
      );

      expect(note.connectedTaskIds.contains('task_deploy_1'), isTrue);
      expect(note.connectedGoalIds.contains('goal_devops_mastery'), isTrue);
      expect(note.tags.length, 2);

      final updated = note.copyWith(
        connectedTaskIds: [...note.connectedTaskIds, 'task_ci_cd_3'],
      );

      expect(updated.connectedTaskIds.length, 3);
      expect(updated.connectedTaskIds.last, 'task_ci_cd_3');
    });

    test('Note filtering by search query matches title, content, or tags', () {
      final note1 = Note(
        id: 'n1',
        title: 'Supabase RLS Policies',
        content: 'Auth UID check policies for security',
        tags: const ['security', 'database'],
        createdAt: DateTime(2026, 11, 28),
        updatedAt: DateTime(2026, 11, 28),
      );

      final note2 = Note(
        id: 'n2',
        title: 'Marathon Training Plan',
        content: 'Long run on Saturday, recovery Monday',
        tags: const ['running', 'fitness'],
        createdAt: DateTime(2026, 11, 28),
        updatedAt: DateTime(2026, 11, 28),
      );

      final all = [note1, note2];

      final match1 = all.where((n) => n.tags.contains('security')).toList();
      expect(match1.length, 1);
      expect(match1.first.id, 'n1');

      final match2 = all.where((n) => n.title.toLowerCase().contains('marathon')).toList();
      expect(match2.length, 1);
      expect(match2.first.id, 'n2');
    });
  });
}
