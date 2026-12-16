import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../goals/domain/models/goal.dart';
import '../../../habits/domain/models/habit.dart';
import '../../../planner/domain/models/task_item.dart';
import '../../domain/models/folder.dart';
import '../../domain/models/note.dart';
import '../../domain/services/note_formatting_helper.dart';

enum ConstellationNodeKind { folder, note, task, goal, habit }

class ConstellationNode {
  final String id;
  final String entityId;
  final String label;
  final String subtitle;
  final ConstellationNodeKind kind;
  final Color accent;
  final int connectionCount;
  final Note? note;
  final NoteFolder? folder;

  const ConstellationNode({
    required this.id,
    required this.entityId,
    required this.label,
    required this.subtitle,
    required this.kind,
    required this.accent,
    required this.connectionCount,
    this.note,
    this.folder,
  });
}

class ConstellationEdge {
  final String fromId;
  final String toId;
  final Color color;
  final bool isDashed;

  const ConstellationEdge({
    required this.fromId,
    required this.toId,
    required this.color,
    this.isDashed = false,
  });
}

/// Deterministic force-assisted orbital layout for the Second-Brain Constellation map.
({
  List<ConstellationNode> nodes,
  List<ConstellationEdge> edges,
  Map<String, Offset> positions,
}) buildKnowledgeConstellationLayout({
  required List<Note> notes,
  required List<NoteFolder> folders,
  required List<TaskItem> tasks,
  required List<Goal> goals,
  required List<Habit> habits,
  required Color primaryColor,
  Size canvasSize = const Size(980, 660),
}) {
  final taskById = {for (final t in tasks) t.id: t};
  final goalById = {for (final g in goals) g.id: g};
  final habitById = {for (final h in habits) h.id: h};
  final folderById = {for (final f in folders) f.id: f};

  final rawEdges = <ConstellationEdge>[];
  final edgeKeys = <String>{};
  final degree = <String, int>{};

  void addEdge(String a, String b, Color color, {bool isDashed = false}) {
    if (a == b) return;
    final key = a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
    if (!edgeKeys.add(key)) return;
    rawEdges.add(ConstellationEdge(fromId: a, toId: b, color: color, isDashed: isDashed));
    degree[a] = (degree[a] ?? 0) + 1;
    degree[b] = (degree[b] ?? 0) + 1;
  }

  final referencedTaskIds = <String>{};
  final referencedGoalIds = <String>{};
  final referencedHabitIds = <String>{};

  for (final note in notes) {
    final nId = 'note_${note.id}';
    if (note.folderId != null && folderById.containsKey(note.folderId)) {
      final f = folderById[note.folderId]!;
      addEdge(
        nId,
        'folder_${f.id}',
        NoteFormattingHelper.parseHexColor(f.colorHex, primaryColor),
        isDashed: true,
      );
    }

    final targetNoteIds = <String>{
      ...note.backlinkNoteIds,
      ...NoteFormattingHelper.resolveBacklinkIds(
        note.content,
        notes,
        excludeNoteId: note.id,
      ),
    };
    for (final targetId in targetNoteIds) {
      if (notes.any((n) => n.id == targetId)) {
        addEdge(nId, 'note_$targetId', const Color(0xFF4C9A9A));
      }
    }

    for (final tId in note.connectedTaskIds) {
      if (taskById.containsKey(tId)) {
        referencedTaskIds.add(tId);
        addEdge(nId, 'task_$tId', const Color(0xFF5FA8D3));
      }
    }
    for (final gId in note.connectedGoalIds) {
      if (goalById.containsKey(gId)) {
        referencedGoalIds.add(gId);
        addEdge(nId, 'goal_$gId', const Color(0xFFD4A253));
      }
    }
    for (final hId in note.connectedHabitIds) {
      if (habitById.containsKey(hId)) {
        referencedHabitIds.add(hId);
        addEdge(nId, 'habit_$hId', const Color(0xFF6B9E7B));
      }
    }
  }

  final nodes = <ConstellationNode>[
    for (final f in folders)
      ConstellationNode(
        id: 'folder_${f.id}',
        entityId: f.id,
        label: f.name,
        subtitle: 'Vault Folder',
        kind: ConstellationNodeKind.folder,
        accent: NoteFormattingHelper.parseHexColor(f.colorHex, primaryColor),
        connectionCount: degree['folder_${f.id}'] ?? 0,
        folder: f,
      ),
    for (final n in notes)
      ConstellationNode(
        id: 'note_${n.id}',
        entityId: n.id,
        label: n.title.isEmpty ? 'Untitled Note' : n.title,
        subtitle: NoteFormattingHelper.typeVisual(n.noteType, primaryColor).label,
        kind: ConstellationNodeKind.note,
        accent: NoteFormattingHelper.typeVisual(n.noteType, primaryColor).accent,
        connectionCount: degree['note_${n.id}'] ?? 0,
        note: n,
      ),
    for (final gId in referencedGoalIds)
      ConstellationNode(
        id: 'goal_$gId',
        entityId: gId,
        label: goalById[gId]!.title,
        subtitle: '${goalById[gId]!.timeframe.name.toUpperCase()} Goal',
        kind: ConstellationNodeKind.goal,
        accent: const Color(0xFFD4A253),
        connectionCount: degree['goal_$gId'] ?? 0,
      ),
    for (final hId in referencedHabitIds)
      ConstellationNode(
        id: 'habit_$hId',
        entityId: hId,
        label: habitById[hId]!.title,
        subtitle: 'Habit',
        kind: ConstellationNodeKind.habit,
        accent: const Color(0xFF6B9E7B),
        connectionCount: degree['habit_$hId'] ?? 0,
      ),
    for (final tId in referencedTaskIds)
      ConstellationNode(
        id: 'task_$tId',
        entityId: tId,
        label: taskById[tId]!.title,
        subtitle: 'Task',
        kind: ConstellationNodeKind.task,
        accent: const Color(0xFF5FA8D3),
        connectionCount: degree['task_$tId'] ?? 0,
      ),
  ];

  // Initial orbital coordinates before deterministic relaxation.
  final center = Offset(canvasSize.width / 2, canvasSize.height / 2);
  final positions = <String, Offset>{};
  for (int i = 0; i < nodes.length; i++) {
    final node = nodes[i];
    final angle = (2 * math.pi * i) / math.max(nodes.length, 1);
    final double radius;
    switch (node.kind) {
      case ConstellationNodeKind.folder:
        radius = 125;
      case ConstellationNodeKind.note:
        radius = 215 + ((i % 3) * 32);
      case ConstellationNodeKind.goal:
      case ConstellationNodeKind.habit:
      case ConstellationNodeKind.task:
        radius = 295;
    }
    positions[node.id] = Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle) * 0.78,
    );
  }

  // Deterministic force relaxation (repulsion + edge attraction + soft center pull).
  if (nodes.length > 1) {
    const double minX = 88;
    const double minY = 72;
    final double maxX = canvasSize.width - 88;
    final double maxY = canvasSize.height - 72;

    for (int step = 0; step < 26; step++) {
      final forces = {for (final n in nodes) n.id: Offset.zero};

      for (int i = 0; i < nodes.length; i++) {
        for (int j = i + 1; j < nodes.length; j++) {
          final a = nodes[i].id;
          final b = nodes[j].id;
          final delta = positions[a]! - positions[b]!;
          final distSq = delta.distanceSquared.clamp(16.0, 250000.0);
          final dist = math.sqrt(distSq);
          final repulse = (6800.0 / distSq).clamp(0.0, 24.0);
          final dir = dist > 0.1 ? delta / dist : const Offset(1, 0);
          forces[a] = forces[a]! + dir * repulse;
          forces[b] = forces[b]! - dir * repulse;
        }
      }

      for (final edge in rawEdges) {
        final pa = positions[edge.fromId];
        final pb = positions[edge.toId];
        if (pa == null || pb == null) continue;
        final delta = pb - pa;
        final dist = delta.distance;
        if (dist > 1.0) {
          final targetLen = edge.isDashed ? 115.0 : 145.0;
          final pull = (dist - targetLen) * 0.08;
          final dir = delta / dist;
          forces[edge.fromId] = forces[edge.fromId]! + dir * pull;
          forces[edge.toId] = forces[edge.toId]! - dir * pull;
        }
      }

      for (final n in nodes) {
        final cur = positions[n.id]!;
        final centerPull = (center - cur) * 0.03;
        final next = cur + forces[n.id]! * 0.42 + centerPull;
        positions[n.id] = Offset(
          next.dx.clamp(minX, maxX),
          next.dy.clamp(minY, maxY),
        );
      }
    }
  }

  return (nodes: nodes, edges: rawEdges, positions: positions);
}

enum _ConstellationFilter { all, notesAndLinks, folders, goalsAndHabits }

/// Interactive cosmic Second-Brain Constellation map visualizing Notes, Folders, Goals,
/// Habits, and Tasks as a pan/zoom/draggable orbital graph.
class KnowledgeConstellationView extends StatefulWidget {
  final List<Note> notes;
  final List<NoteFolder> folders;
  final List<TaskItem> tasks;
  final List<Goal> goals;
  final List<Habit> habits;
  final void Function(Note note) onOpenNote;
  final void Function(String? folderId)? onFilterFolder;

  const KnowledgeConstellationView({
    super.key,
    required this.notes,
    required this.folders,
    required this.tasks,
    required this.goals,
    required this.habits,
    required this.onOpenNote,
    this.onFilterFolder,
  });

  @override
  State<KnowledgeConstellationView> createState() => _KnowledgeConstellationViewState();
}

class _KnowledgeConstellationViewState extends State<KnowledgeConstellationView> {
  static const Size _canvasSize = Size(980, 660);
  final TransformationController _transformCtrl = TransformationController();
  _ConstellationFilter _filter = _ConstellationFilter.all;
  String? _selectedNodeId;
  bool _hasCenteredViewport = false;
  Size _lastViewportSize = const Size(328, 420);
  late List<ConstellationNode> _nodes;
  late List<ConstellationEdge> _edges;
  late Map<String, Offset> _positions;

  @override
  void initState() {
    super.initState();
    _rebuildGraph(preservePositions: false);
  }

  @override
  void didUpdateWidget(covariant KnowledgeConstellationView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notes != widget.notes ||
        oldWidget.folders != widget.folders ||
        oldWidget.tasks != widget.tasks ||
        oldWidget.goals != widget.goals ||
        oldWidget.habits != widget.habits) {
      _rebuildGraph(preservePositions: true);
    }
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  void _centerViewportOnGraph(Size viewportSize) {
    final sx = (viewportSize.width - 36) / (_canvasSize.width * 0.72);
    final sy = (viewportSize.height - 36) / (_canvasSize.height * 0.72);
    final scale = math.min(sx, sy).clamp(0.48, 1.0);
    final dx = viewportSize.width / 2 - (_canvasSize.width / 2) * scale;
    final dy = viewportSize.height / 2 - (_canvasSize.height / 2) * scale;
    _transformCtrl.value = Matrix4(
      scale,
      0,
      0,
      0,
      0,
      scale,
      0,
      0,
      0,
      0,
      1,
      0,
      dx,
      dy,
      0,
      1,
    );
  }

  void _rebuildGraph({required bool preservePositions}) {
    final prevPositions = preservePositions ? Map<String, Offset>.from(_positions) : <String, Offset>{};
    final layout = buildKnowledgeConstellationLayout(
      notes: widget.notes,
      folders: widget.folders,
      tasks: widget.tasks,
      goals: widget.goals,
      habits: widget.habits,
      primaryColor: CalmColors.darkPrimary,
      canvasSize: _canvasSize,
    );
    _nodes = layout.nodes;
    _edges = layout.edges;
    _positions = {
      for (final entry in layout.positions.entries)
        entry.key: prevPositions[entry.key] ?? entry.value,
    };
    if (_selectedNodeId != null && !_nodes.any((n) => n.id == _selectedNodeId)) {
      _selectedNodeId = null;
    }
  }

  bool _isNodeVisible(ConstellationNode n) {
    switch (_filter) {
      case _ConstellationFilter.all:
        return true;
      case _ConstellationFilter.notesAndLinks:
        return n.kind == ConstellationNodeKind.note;
      case _ConstellationFilter.folders:
        return n.kind == ConstellationNodeKind.folder || n.kind == ConstellationNodeKind.note;
      case _ConstellationFilter.goalsAndHabits:
        return n.kind == ConstellationNodeKind.goal ||
            n.kind == ConstellationNodeKind.habit ||
            n.kind == ConstellationNodeKind.task ||
            n.kind == ConstellationNodeKind.note;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final visibleNodes = _nodes.where(_isNodeVisible).toList();
    final visibleIds = {for (final n in visibleNodes) n.id};
    final visibleEdges = _edges
        .where((e) => visibleIds.contains(e.fromId) && visibleIds.contains(e.toId))
        .toList();

    ConstellationNode? selectedNode;
    if (_selectedNodeId != null) {
      for (final n in _nodes) {
        if (n.id == _selectedNodeId) {
          selectedNode = n;
          break;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filter + Re-center controls
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip('All (${_nodes.length})', _ConstellationFilter.all, primaryColor),
                    _filterChip('Notes & Wiki-Links', _ConstellationFilter.notesAndLinks, primaryColor),
                    _filterChip('Folders', _ConstellationFilter.folders, primaryColor),
                    _filterChip('Goals & Habits', _ConstellationFilter.goalsAndHabits, primaryColor),
                  ],
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.center_focus_strong_rounded, size: 19),
              tooltip: 'Reset Constellation Zoom',
              onPressed: () {
                _centerViewportOnGraph(_lastViewportSize);
                setState(() => _rebuildGraph(preservePositions: false));
              },
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Cosmic Constellation Canvas
        Container(
          height: MediaQuery.sizeOf(context).width >= 800 ? 500 : 420,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.center,
              radius: 1.05,
              colors: isDark
                  ? const [Color(0xFF141E22), Color(0xFF0A0F12)]
                  : const [Color(0xFF1B272B), Color(0xFF10171A)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: primaryColor.withValues(alpha: 0.3)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final viewport = Size(
                constraints.maxWidth.isFinite ? constraints.maxWidth : 328,
                constraints.maxHeight.isFinite ? constraints.maxHeight : 420,
              );
              _lastViewportSize = viewport;
              if (!_hasCenteredViewport) {
                _hasCenteredViewport = true;
                _centerViewportOnGraph(viewport);
              }
              return Stack(
                children: [
              if (visibleNodes.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Create notes, folders, or [[wiki-links]] to light up your Second-Brain Constellation.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                  ),
                )
              else
                InteractiveViewer(
                  transformationController: _transformCtrl,
                  constrained: false,
                  boundaryMargin: const EdgeInsets.all(140),
                  minScale: 0.45,
                  maxScale: 2.4,
                  child: SizedBox(
                    width: _canvasSize.width,
                    height: _canvasSize.height,
                    child: Stack(
                      children: [
                        CustomPaint(
                          size: _canvasSize,
                          painter: _ConstellationPainter(
                            edges: visibleEdges,
                            positions: _positions,
                            selectedNodeId: _selectedNodeId,
                          ),
                        ),
                        ...visibleNodes.map((node) {
                          final pos = _positions[node.id] ?? const Offset(480, 320);
                          final isSelected = node.id == _selectedNodeId;
                          return Positioned(
                            left: pos.dx - 54,
                            top: pos.dy - 26,
                            child: GestureDetector(
                              onTap: () {
                                if (isSelected && node.note != null) {
                                  widget.onOpenNote(node.note!);
                                  return;
                                }
                                setState(() => _selectedNodeId = node.id);
                              },
                              onPanUpdate: (details) {
                                setState(() {
                                  final cur = _positions[node.id] ?? pos;
                                  _positions[node.id] = Offset(
                                    (cur.dx + details.delta.dx).clamp(60, _canvasSize.width - 60),
                                    (cur.dy + details.delta.dy).clamp(50, _canvasSize.height - 50),
                                  );
                                });
                              },
                              child: _ConstellationNodeChip(
                                node: node,
                                selected: isSelected,
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

              // Compact Legend Overlay (Top-Right)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _LegendDot(color: Color(0xFF4C9A9A), label: 'Notes'),
                      SizedBox(width: 8),
                      _LegendDot(color: Color(0xFF9C8CE0), label: 'Folders'),
                      SizedBox(width: 8),
                      _LegendDot(color: Color(0xFFD4A253), label: 'Goals'),
                      SizedBox(width: 8),
                      _LegendDot(color: Color(0xFF6B9E7B), label: 'Habits'),
                    ],
                  ),
                ),
              ),

              // Node Inspector Bar (Bottom)
              if (selectedNode != null)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131B1F).withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: selectedNode.accent.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: selectedNode.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                selectedNode.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${selectedNode.subtitle} • ${selectedNode.connectionCount} links (drag nodes to arrange)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white60, fontSize: 10.5),
                              ),
                            ],
                          ),
                        ),
                        if (selectedNode.note != null)
                          TextButton(
                            onPressed: () => widget.onOpenNote(selectedNode!.note!),
                            child: const Text('Open Note'),
                          )
                        else if (selectedNode.folder != null && widget.onFilterFolder != null)
                          TextButton(
                            onPressed: () => widget.onFilterFolder!(selectedNode!.folder!.id),
                            child: const Text('Filter Folder'),
                          ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 16, color: Colors.white54),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _selectedNodeId = null),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
            },
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, _ConstellationFilter value, Color primaryColor) {
    final selected = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 11)),
        selected: selected,
        visualDensity: VisualDensity.compact,
        selectedColor: primaryColor.withValues(alpha: 0.18),
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }
}

class _ConstellationNodeChip extends StatelessWidget {
  final ConstellationNode node;
  final bool selected;

  const _ConstellationNodeChip({
    required this.node,
    required this.selected,
  });

  IconData _icon() {
    switch (node.kind) {
      case ConstellationNodeKind.folder:
        return Icons.folder_rounded;
      case ConstellationNodeKind.note:
        return Icons.auto_stories_rounded;
      case ConstellationNodeKind.goal:
        return Icons.flag_rounded;
      case ConstellationNodeKind.habit:
        return Icons.repeat_rounded;
      case ConstellationNodeKind.task:
        return Icons.check_circle_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 132),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: selected
            ? node.accent.withValues(alpha: 0.34)
            : const Color(0xFF141E22).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? Colors.white : node.accent.withValues(alpha: 0.72),
          width: selected ? 1.8 : 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: node.accent.withValues(alpha: selected ? 0.45 : 0.2),
            blurRadius: selected ? 14 : 7,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon(), size: 13, color: node.accent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              node.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _ConstellationPainter extends CustomPainter {
  final List<ConstellationEdge> edges;
  final Map<String, Offset> positions;
  final String? selectedNodeId;

  const _ConstellationPainter({
    required this.edges,
    required this.positions,
    required this.selectedNodeId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Subtle cosmic orbital rings
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.06);
    for (final r in [125.0, 225.0, 325.0]) {
      canvas.drawCircle(center, r, ringPaint);
    }

    // Subtle starfield dust
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.14);
    for (int i = 0; i < 42; i++) {
      final x = ((i * 197 + 43) % size.width.toInt()).toDouble();
      final y = ((i * 131 + 29) % size.height.toInt()).toDouble();
      canvas.drawCircle(Offset(x, y), i.isEven ? 1.1 : 0.7, starPaint);
    }

    // Edges between connected nodes
    for (final edge in edges) {
      final p1 = positions[edge.fromId];
      final p2 = positions[edge.toId];
      if (p1 == null || p2 == null) continue;

      final highlighted =
          selectedNodeId != null && (edge.fromId == selectedNodeId || edge.toId == selectedNodeId);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlighted ? 2.1 : 1.1
        ..color = edge.color.withValues(alpha: highlighted ? 0.9 : (edge.isDashed ? 0.28 : 0.48));

      final mid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
      final control = Offset(mid.dx + (p1.dy - p2.dy) * 0.08, mid.dy + (p2.dx - p1.dx) * 0.08);
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..quadraticBezierTo(control.dx, control.dy, p2.dx, p2.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ConstellationPainter oldDelegate) {
    return oldDelegate.edges != edges ||
        oldDelegate.positions != positions ||
        oldDelegate.selectedNodeId != selectedNodeId;
  }
}
