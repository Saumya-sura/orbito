import 'package:uuid/uuid.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/core/network/supabase_service.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/habits/data/repositories/habit_repository.dart';
import 'package:orbito/features/habits/domain/models/habit_completion.dart';
import 'package:orbito/features/goals/data/repositories/goal_repository.dart';
import 'package:orbito/features/knowledge_base/data/repositories/note_repository.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';
import 'package:orbito/features/knowledge_base/domain/models/note.dart';
import 'package:orbito/features/assistant/domain/models/smart_reminder.dart';
import 'package:orbito/features/assistant/domain/models/weekly_focus_contract.dart';
import 'package:orbito/features/assistant/domain/services/assistant_intelligence_engine.dart';
import 'package:orbito/features/assistant/domain/services/natural_language_parser.dart';

class AssistantRepository {
  final LocalStorageService _storage;
  final SupabaseService _supabase;
  final PlannerRepository _plannerRepo;
  final HabitRepository _habitRepo;
  final GoalRepository _goalRepo;
  final NoteRepository _noteRepo;

  SupabaseService get supabase => _supabase;

  AssistantRepository({
    required LocalStorageService storage,
    required SupabaseService supabase,
    required PlannerRepository plannerRepo,
    required HabitRepository habitRepo,
    required GoalRepository goalRepo,
    required NoteRepository noteRepo,
  })  : _storage = storage,
        _supabase = supabase,
        _plannerRepo = plannerRepo,
        _habitRepo = habitRepo,
        _goalRepo = goalRepo,
        _noteRepo = noteRepo;

  // --- Smart Multi-Stage Reminders ---
  Future<SmartReminder> createSmartLinkReminder({
    required String title,
    String? urlLink,
    required String targetDate,
    String targetTime = '09:00',
    List<int> leadDaysIntervals = const [5, 1, 0],
  }) async {
    final reminderId = const Uuid().v4();
    final taskId = const Uuid().v4();
    final noteId = const Uuid().v4();

    // 1. Create Connected Task
    final task = TaskItem(
      id: taskId,
      title: title,
      description: 'Smart Reminder for $targetDate ($targetTime).\nURL: ${urlLink ?? "None"}\nLead alerts: ${leadDaysIntervals.join(", ")} days before.',
      plannedDate: targetDate,
      dueTime: targetTime,
      urlLink: urlLink,
      createdAt: DateTime.now(),
    );
    await _plannerRepo.saveTask(task);

    // 2. Create Connected Note if URL is present
    if (urlLink != null && urlLink.isNotEmpty) {
      final note = Note(
        id: noteId,
        title: 'Reminder Workspace: $title',
        content: '# $title\n\n- **Target Deadline:** $targetDate at $targetTime\n- **Link:** $urlLink\n\n## Action Items\n- [ ] Review requirement\n- [ ] Submit before final date',
        connectedTaskIds: [taskId],
        tags: const ['reminder', 'smart_link'],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await _noteRepo.saveNote(note);
    }

    // 3. Save Reminder
    final reminder = SmartReminder(
      id: reminderId,
      title: title,
      urlLink: urlLink,
      targetDate: targetDate,
      targetTime: targetTime,
      leadDaysIntervals: leadDaysIntervals,
      taskId: taskId,
      noteId: urlLink != null ? noteId : null,
      createdAt: DateTime.now(),
    );

    await _storage.setPreference('reminder_$reminderId', reminder.toMap());
    return reminder;
  }

  // --- Natural Language Quick Capture ---
  Future<TaskItem> createFromNaturalLanguage(
    String input, {
    DateTime? defaultPlannedDate,
  }) async {
    final intent = NaturalLanguageParser.parse(
      input,
      defaultPlannedDate: defaultPlannedDate,
    );
    final taskId = const Uuid().v4();
    final d = intent.plannedDate;
    final dateStr =
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    // Link goal if title matched
    String? matchedGoalId;
    if (intent.targetGoalTitle != null) {
      final goals = _goalRepo.getAllGoals();
      for (final g in goals) {
        if (g.title.toLowerCase().contains(intent.targetGoalTitle!.toLowerCase())) {
          matchedGoalId = g.id;
          break;
        }
      }
    }

    final task = TaskItem(
      id: taskId,
      title: intent.title,
      plannedDate: dateStr,
      dueTime: intent.dueTime,
      priority: intent.priority,
      urlLink: intent.urlLink,
      connectedGoalId: matchedGoalId,
      createdAt: DateTime.now(),
    );

    await _plannerRepo.saveTask(task);
    return task;
  }

  // --- Workload Evaluation ---
  WorkloadRealityEvaluation evaluateTodayWorkload(String dateStr) {
    final tasks = _plannerRepo.getTasksForDate(dateStr);
    return AssistantIntelligenceEngine.evaluateMorningWorkload(todayTasks: tasks);
  }

  // --- Stale Read-Later Items ---
  List<StaleReadLaterItem> getStaleReadLaterItems() {
    final notes = _noteRepo.getAllNotes();
    return AssistantIntelligenceEngine.findStaleReadLaterItems(notes: notes);
  }

  // --- Habit Friction Diagnostics ---
  List<HabitFrictionDiagnostic> getHabitFrictionDiagnostics() {
    final habits = _habitRepo.getHabits();
    final completions = _storage
        .getAllCompletions()
        .map((c) => HabitCompletion.fromMap(c))
        .where((c) => c.habitId.isNotEmpty && c.completionDate.isNotEmpty)
        .toList();
    return AssistantIntelligenceEngine.diagnoseHabitFriction(
      habits: habits,
      completions: completions,
    );
  }

  // --- Weekly Focus Contract ---
  WeeklyFocusContract getWeeklyFocusContract() {
    final goals = _goalRepo.getAllGoals();
    final tasks = _plannerRepo.getAllTasks().where((t) => !t.isCompleted).toList();
    return AssistantIntelligenceEngine.draftWeeklyFocusContract(
      activeGoals: goals,
      pendingTasks: tasks,
    );
  }
}
