import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';
import '../../data/repositories/note_repository.dart';
import '../../domain/models/note.dart';
import '../cubit/notes_cubit.dart';
import '../cubit/notes_state.dart';
import '../widgets/note_card.dart';
import '../widgets/note_editor_view.dart';

class KnowledgeBaseScreen extends StatelessWidget {
  const KnowledgeBaseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NotesCubit(sl<NoteRepository>())..loadNotes(),
      child: const _KnowledgeBaseView(),
    );
  }
}

class _KnowledgeBaseView extends StatefulWidget {
  const _KnowledgeBaseView();

  @override
  State<_KnowledgeBaseView> createState() => _KnowledgeBaseViewState();
}

class _KnowledgeBaseViewState extends State<_KnowledgeBaseView> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.addListener(_onRemoteSync);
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

  Future<void> _createNewNote(BuildContext context) async {
    final newNote = Note(
      id: const Uuid().v4(),
      title: 'New Note',
      content: '',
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Knowledge Base'),
        actions: [
          if (MediaQuery.sizeOf(context).width < 800) ...[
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

            return ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.sizeOf(context).width < 800 ? 96 : 32,
              ),
              children: [
                // Search Bar
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search notes, research, connected ideas...',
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
                const SizedBox(height: 14),

                // Tag Chips
                if (tags.isNotEmpty) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: tags.map((t) {
                        final isSelected = state.selectedTag == t;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text('#$t'),
                            selected: isSelected,
                            onSelected: (_) => context.read<NotesCubit>().filterByTag(t),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Pinned Notes Section
                if (pinned.isNotEmpty && state.searchQuery.isEmpty) ...[
                  const Row(
                    children: [
                      Icon(Icons.push_pin_outlined, size: 14, color: Colors.grey),
                      SizedBox(width: 6),
                      Text('PINNED NOTES', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: Colors.grey)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...pinned.map((n) => NoteCard(
                        note: n,
                        onTap: () => _openNoteEditor(context, n),
                        onTogglePin: () => context.read<NotesCubit>().togglePin(n),
                        onDelete: () => context.read<NotesCubit>().deleteNote(n.id),
                      )),
                  const SizedBox(height: 16),
                ],

                // All Notes
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('ALL NOTES', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: Colors.grey)),
                    Text('${notes.length} ${notes.length == 1 ? 'note' : 'notes'}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
                const SizedBox(height: 8),

                if (notes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.auto_stories_outlined, size: 40, color: Colors.grey.withOpacity(0.5)),
                          const SizedBox(height: 12),
                          const Text('Your second brain is ready. Capture your first note!', style: TextStyle(color: Colors.grey)),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            onPressed: () => _createNewNote(context),
                            style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Create Note'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...notes.map((n) => NoteCard(
                        note: n,
                        onTap: () => _openNoteEditor(context, n),
                        onTogglePin: () => context.read<NotesCubit>().togglePin(n),
                        onDelete: () => context.read<NotesCubit>().deleteNote(n.id),
                      )),
              ],
            );
          }

          return const SizedBox();
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _createNewNote(context),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        child: const Icon(Icons.edit),
      ),
    );
  }
}
