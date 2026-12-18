import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/orbito_ambient_canvas.dart';
import '../../../goals/data/repositories/goal_repository.dart';
import '../../../habits/data/repositories/habit_repository.dart';
import '../../../planner/data/repositories/planner_repository.dart';
import '../../../vault/data/repositories/vault_repository.dart';
import '../../../vault/presentation/widgets/vault_documents_view.dart';
import '../../data/repositories/note_repository.dart';
import '../../domain/models/folder.dart';
import '../../domain/models/note.dart';
import '../../domain/services/note_formatting_helper.dart';
import '../cubit/notes_cubit.dart';
import '../cubit/notes_state.dart';
import '../widgets/knowledge_constellation_view.dart';
import '../widgets/note_card.dart';
import '../widgets/note_editor_view.dart';

class KnowledgeBaseScreen extends StatelessWidget {
  final String? initialTab;

  const KnowledgeBaseScreen({super.key, this.initialTab});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NotesCubit(sl<NoteRepository>())..loadNotes(),
      child: _KnowledgeBaseView(initialTab: initialTab),
    );
  }
}

class _KnowledgeBaseView extends StatefulWidget {
  final String? initialTab;

  const _KnowledgeBaseView({this.initialTab});

  @override
  State<_KnowledgeBaseView> createState() => _KnowledgeBaseViewState();
}

class _KnowledgeBaseViewState extends State<_KnowledgeBaseView> {
  final _searchController = TextEditingController();
  bool _gridView = false;
  bool _mapView = false;
  late bool _vaultView;

  @override
  void initState() {
    super.initState();
    _vaultView = widget.initialTab?.toLowerCase() == 'vault';
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.addListener(_onRemoteSync);
    }
  }

  @override
  void didUpdateWidget(covariant _KnowledgeBaseView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab &&
        widget.initialTab?.toLowerCase() == 'vault' &&
        !_vaultView) {
      setState(() {
        _vaultView = true;
        _mapView = false;
      });
    }
  }

  void _onRemoteSync() {
    if (mounted) {
      context.read<NotesCubit>().loadNotes();
    }
  }

  @override
  void dispose() {
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.removeListener(_onRemoteSync);
    }
    _searchController.dispose();
    super.dispose();
  }

  void _openNoteEditor(BuildContext context, Note note) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => NoteEditorView(
          note: note,
          onSave: (updated) {
            context.read<NotesCubit>().saveNote(updated);
          },
        ),
      ),
    );
  }

  Future<void> _showCreateFolderDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    String selectedHex = '#3D5A45';
    const colors = [
      '#3D5A45',
      '#D4A253',
      '#4C9A9A',
      '#9C8CE0',
    ];
    final cubit = context.read<NotesCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('New Vault Folder', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'e.g. Projects, Reading, Specs'),
              ),
              const SizedBox(height: 14),
              const Text('Folder Color', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey)),
              const SizedBox(height: 8),
              Row(
                children: colors.map((hex) {
                  final c = NoteFormattingHelper.parseHexColor(hex, CalmColors.lightPrimary);
                  final isSel = selectedHex == hex;
                  return GestureDetector(
                    onTap: () => setDlgState(() => selectedHex = hex),
                    child: Container(
                      width: 28,
                      height: 28,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSel ? Colors.white : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Create')),
          ],
        ),
      ),
    );
    final name = nameCtrl.text.trim();
    nameCtrl.dispose();
    if (confirmed == true && name.isNotEmpty) {
      await cubit.saveFolder(
        NoteFolder(
          id: const Uuid().v4(),
          name: name,
          colorHex: selectedHex,
          createdAt: DateTime.now(),
        ),
      );
    }
  }

  Future<void> _createNewNote(
    BuildContext context, {
    String title = 'New Note',
    String content = '',
    NoteType type = NoteType.standard,
    List<String> tags = const [],
    String? folderId,
  }) async {
    final curState = context.read<NotesCubit>().state;
    final activeFolder =
        folderId ?? (curState is NotesLoaded ? curState.selectedFolderId : null);
    final newNote = Note(
      id: const Uuid().v4(),
      title: title,
      content: content,
      noteType: type,
      folderId: activeFolder,
      tags: tags,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await context.read<NotesCubit>().saveNote(newNote);
    if (!context.mounted) return;
    _openNoteEditor(context, newNote);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final mutedColor = isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted;
    final screenWidth = MediaQuery.sizeOf(context).width;

    return Scaffold(
      backgroundColor: context.orbitoScaffoldBg,
      appBar: AppBar(
        title: const Text('Knowledge Base'),
        actions: [
          IconButton(
            icon: Icon(_mapView ? Icons.view_list_rounded : Icons.hub_rounded),
            tooltip: _mapView ? 'Notes Feed' : 'Second-Brain Constellation',
            onPressed: () => setState(() => _mapView = !_mapView),
          ),
          if (!_mapView)
            IconButton(
              icon: Icon(_gridView ? Icons.view_agenda_outlined : Icons.grid_view_rounded),
              tooltip: _gridView ? 'List View' : 'Grid View',
              onPressed: () => setState(() => _gridView = !_gridView),
            ),
          if (screenWidth < 800) ...[
            IconButton(
              icon: const Icon(Icons.center_focus_strong_outlined),
              tooltip: 'Focus Centre',
              onPressed: () => context.go('/focus'),
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: 'Settings & Sync',
              onPressed: () => context.go('/settings'),
            ),
          ],
          IconButton(
            icon: const Icon(Icons.note_add_outlined),
            tooltip: 'New Note',
            onPressed: () => _createNewNote(context),
          ),
        ],
      ),
      body: BlocBuilder<NotesCubit, NotesState>(
        builder: (context, state) {
          if (state is NotesLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is NotesError) {
            return Center(child: Text('Error: ${state.message}'));
          }

          if (state is NotesLoaded) {
            final notes = state.filteredNotes;
            final pinned = state.pinnedNotes;
            final tags = state.allTags;
            final folderById = {for (final f in state.folders) f.id: f};
            final linkedCount = state.notes
                .where(
                  (n) =>
                      n.connectedTaskIds.isNotEmpty ||
                      n.connectedGoalIds.isNotEmpty ||
                      n.connectedHabitIds.isNotEmpty ||
                      n.backlinkNoteIds.isNotEmpty,
                )
                .length;

            return ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                screenWidth < 800 ? 96 : 32,
              ),
              children: [
                // Spatial Second Brain Telemetry Hero Card
                CalmCard(
                  elevatedGlow: true,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: primaryColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(Icons.auto_stories_rounded, size: 18, color: primaryColor),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'SECOND BRAIN VAULT',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.1,
                                    color: primaryColor,
                                  ),
                                ),
                                const Text(
                                  'Structured Markdown notes linked to tasks & goals',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _statChip('${state.notes.length}', 'Notes', primaryColor, isDark),
                          _statChip('${state.folders.length}', 'Folders', const Color(0xFF6B9E7B), isDark),
                          _statChip('${pinned.length}', 'Pinned', const Color(0xFFD4A253), isDark),
                          _statChip('$linkedCount', 'Linked', const Color(0xFF4C9A9A), isDark),
                          _statChip('${tags.length}', 'Tags', const Color(0xFF9C8CE0), isDark),
                          _statChip(
                            '${sl.isRegistered<VaultRepository>() ? sl<VaultRepository>().getDocuments().length : 0}',
                            'Files',
                            const Color(0xFF38BDF8),
                            isDark,
                          ),
                          ActionChip(
                            avatar: Icon(
                              _mapView ? Icons.view_list_rounded : Icons.hub_rounded,
                              size: 14,
                              color: primaryColor,
                            ),
                            label: Text(
                              _mapView ? 'Notes View' : 'Constellation Map',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() {
                              _mapView = !_mapView;
                              _vaultView = false;
                            }),
                          ),
                          ActionChip(
                            avatar: Icon(
                              _vaultView ? Icons.notes_rounded : Icons.folder_shared_outlined,
                              size: 14,
                              color: const Color(0xFF38BDF8),
                            ),
                            label: Text(
                              _vaultView ? 'Back to Notes' : 'Docs & PDF Vault',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() {
                              _vaultView = !_vaultView;
                              _mapView = false;
                            }),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (_vaultView) ...[
                  const VaultDocumentsView(),
                ] else if (_mapView) ...[
                  KnowledgeConstellationView(
                    notes: state.notes,
                    folders: state.folders,
                    tasks: sl.isRegistered<PlannerRepository>()
                        ? sl<PlannerRepository>().getAllTasks()
                        : const [],
                    goals: sl.isRegistered<GoalRepository>()
                        ? sl<GoalRepository>().getAllGoals()
                        : const [],
                    habits: sl.isRegistered<HabitRepository>()
                        ? sl<HabitRepository>().getHabits()
                        : const [],
                    onOpenNote: (n) => _openNoteEditor(context, n),
                    onFilterFolder: (folderId) {
                      setState(() => _mapView = false);
                      context.read<NotesCubit>().filterByFolder(folderId);
                    },
                  ),
                ] else ...[
                // Search Bar
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search notes, tags, research, linked ideas...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              context.read<NotesCubit>().searchNotes('');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    isDense: true,
                  ),
                  onChanged: (q) => context.read<NotesCubit>().searchNotes(q),
                ),
                const SizedBox(height: 12),

                // Vault Folders Bar
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          avatar: const Icon(Icons.folder_copy_outlined, size: 13),
                          label: const Text('All Folders', style: TextStyle(fontSize: 11)),
                          selected: state.selectedFolderId == null,
                          visualDensity: VisualDensity.compact,
                          selectedColor: primaryColor.withValues(alpha: 0.18),
                          onSelected: (_) => context.read<NotesCubit>().filterByFolder(null),
                        ),
                      ),
                      ...state.folders.map((folder) {
                        final fColor = NoteFormattingHelper.parseHexColor(folder.colorHex, primaryColor);
                        final selected = state.selectedFolderId == folder.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: InputChip(
                            avatar: Icon(Icons.folder_rounded, size: 14, color: fColor),
                            label: Text(folder.name, style: const TextStyle(fontSize: 11)),
                            selected: selected,
                            visualDensity: VisualDensity.compact,
                            selectedColor: fColor.withValues(alpha: 0.18),
                            onSelected: (_) => context.read<NotesCubit>().filterByFolder(folder.id),
                            onDeleted: () => context.read<NotesCubit>().deleteFolder(folder.id),
                            deleteIcon: const Icon(Icons.close, size: 12),
                          ),
                        );
                      }),
                      ActionChip(
                        avatar: Icon(Icons.create_new_folder_outlined, size: 14, color: primaryColor),
                        label: const Text('+ Folder', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _showCreateFolderDialog(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Quick-Start Templates Strip
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: NoteFormattingHelper.noteTemplates.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (ctx, i) {
                      final tpl = NoteFormattingHelper.noteTemplates[i];
                      final vis = NoteFormattingHelper.typeVisual(tpl.type, primaryColor);
                      return ActionChip(
                        avatar: Icon(vis.icon, size: 14, color: vis.accent),
                        label: Text(
                          '+ ${tpl.label}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _createNewNote(
                          context,
                          title: tpl.title,
                          content: tpl.body,
                          type: tpl.type,
                          tags: tpl.tags,
                          folderId: state.selectedFolderId,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),

                // Note Type Filters
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: const Text('All Types', style: TextStyle(fontSize: 11)),
                          selected: state.selectedType == null,
                          visualDensity: VisualDensity.compact,
                          selectedColor: primaryColor.withValues(alpha: 0.18),
                          onSelected: (_) => context.read<NotesCubit>().filterByType(null),
                        ),
                      ),
                      ...NoteType.values.map((t) {
                        final vis = NoteFormattingHelper.typeVisual(t, primaryColor);
                        final selected = state.selectedType == t;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            avatar: Icon(vis.icon, size: 13, color: vis.accent),
                            label: Text(vis.label, style: const TextStyle(fontSize: 11)),
                            selected: selected,
                            visualDensity: VisualDensity.compact,
                            selectedColor: vis.accent.withValues(alpha: 0.18),
                            onSelected: (_) => context.read<NotesCubit>().filterByType(t),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Tag Chips
                if (tags.isNotEmpty) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: tags.map((t) {
                        final isSelected = state.selectedTag == t;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(
                            label: Text('#$t', style: const TextStyle(fontSize: 11)),
                            visualDensity: VisualDensity.compact,
                            selected: isSelected,
                            onSelected: (_) => context.read<NotesCubit>().filterByTag(t),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Pinned Notes Section
                if (pinned.isNotEmpty &&
                    state.searchQuery.isEmpty &&
                    state.selectedType == null &&
                    state.selectedFolderId == null &&
                    state.selectedTag == null) ...[
                  Row(
                    children: [
                      Icon(Icons.push_pin_rounded, size: 14, color: primaryColor),
                      const SizedBox(width: 6),
                      Text(
                        'PINNED NOTES',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...pinned.map(
                    (n) => NoteCard(
                      note: n,
                      folder: folderById[n.folderId],
                      onTap: () => _openNoteEditor(context, n),
                      onTogglePin: () => context.read<NotesCubit>().togglePin(n),
                      onDelete: () => context.read<NotesCubit>().deleteNote(n.id),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // All / Filtered Notes Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      state.selectedType == null ? 'ALL NOTES' : '${state.selectedType!.displayName.toUpperCase()}S',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: mutedColor,
                      ),
                    ),
                    Text(
                      '${notes.length} ${notes.length == 1 ? 'note' : 'notes'}',
                      style: TextStyle(fontSize: 11, color: mutedColor),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                if (notes.isEmpty)
                  CalmCard(
                    padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
                    child: Column(
                      children: [
                        Icon(
                          Icons.auto_stories_outlined,
                          size: 40,
                          color: primaryColor.withValues(alpha: 0.6),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Your second brain is ready. Pick a template above or start fresh!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => _createNewNote(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Create Note'),
                        ),
                      ],
                    ),
                  )
                else if (_gridView)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 680 ? 3 : 2;
                      const spacing = 10.0;
                      final cardWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: notes
                            .map(
                              (n) => SizedBox(
                                width: cardWidth,
                                child: NoteCard(
                                  note: n,
                                  folder: folderById[n.folderId],
                                  compactGrid: true,
                                  onTap: () => _openNoteEditor(context, n),
                                  onTogglePin: () => context.read<NotesCubit>().togglePin(n),
                                  onDelete: () => context.read<NotesCubit>().deleteNote(n.id),
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  )
                else
                  ...notes.map(
                    (n) => NoteCard(
                      note: n,
                      folder: folderById[n.folderId],
                      onTap: () => _openNoteEditor(context, n),
                      onTogglePin: () => context.read<NotesCubit>().togglePin(n),
                      onDelete: () => context.read<NotesCubit>().deleteNote(n.id),
                    ),
                  ),
                ],
              ],
            );
          }

          return const SizedBox();
        },
      ),
      floatingActionButton: _vaultView
          ? null
          : FloatingActionButton(
              onPressed: () => _createNewNote(context),
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              child: const Icon(Icons.edit),
            ),
    );
  }

  Widget _statChip(String value, String label, Color accent, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF17201B) : Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: accent),
          ),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
