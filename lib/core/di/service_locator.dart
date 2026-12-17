import 'package:get_it/get_it.dart';
import '../storage/local_storage_service.dart';
import '../network/supabase_service.dart';
import '../sync/sync_manager.dart';
import '../services/app_preferences_controller.dart';
import '../services/focus_session_controller.dart';
import '../../features/habits/data/repositories/habit_repository.dart';
import '../../features/planner/data/repositories/planner_repository.dart';
import '../../features/goals/data/repositories/goal_repository.dart';
import '../../features/knowledge_base/data/repositories/note_repository.dart';
import '../../features/insights/data/repositories/insights_repository.dart';
import '../../features/assistant/data/repositories/assistant_repository.dart';
import '../../features/focus/data/repositories/focus_repository.dart';
import '../../features/vault/data/repositories/vault_repository.dart';

final sl = GetIt.instance;

Future<void> initServiceLocator() async {
  // Local Storage (Hive)
  final localStorageService = LocalStorageService();
  await localStorageService.init();
  sl.registerSingleton<LocalStorageService>(localStorageService);
  AppPreferencesController().loadFromStorage();

  // Supabase Backend Service
  final supabaseService = SupabaseService();
  await supabaseService.init(
    url: SupabaseService.defaultUrl,
    publishableKey: SupabaseService.defaultPublishableKey,
  );
  sl.registerSingleton<SupabaseService>(supabaseService);

  // Sync Manager (with strict multi-account isolation & Realtime sync)
  final syncManager = SyncManager(
    storage: localStorageService,
    supabase: supabaseService,
  );
  sl.registerSingleton<SyncManager>(syncManager);
  AppPreferencesController().onCloudPreferencesChanged = () {
    syncManager.pushPreferencesToCloud();
  };

  if (supabaseService.isInitialized) {
    await syncManager.ensureAccountIsolation(supabaseService.currentUser?.id);
    if (supabaseService.isAuthenticated) {
      // Kick off non-blocking background pull + live Realtime subscription
      syncManager.synchronize();
    }
    supabaseService.authStateChanges?.listen((authState) async {
      final uid = authState.session?.user.id;
      await syncManager.ensureAccountIsolation(uid);
      if (uid != null && uid.isNotEmpty) {
        await syncManager.synchronize();
      }
    });
  }

  // Repositories
  sl.registerLazySingleton<HabitRepository>(
    () => HabitRepository(
      storage: sl<LocalStorageService>(),
      supabase: sl<SupabaseService>(),
    ),
  );

  sl.registerLazySingleton<PlannerRepository>(
    () => PlannerRepository(
      storage: sl<LocalStorageService>(),
      supabase: sl<SupabaseService>(),
    ),
  );

  sl.registerLazySingleton<GoalRepository>(
    () => GoalRepository(
      storage: sl<LocalStorageService>(),
      supabase: sl<SupabaseService>(),
    ),
  );

  sl.registerLazySingleton<NoteRepository>(
    () => NoteRepository(
      storage: sl<LocalStorageService>(),
      supabase: sl<SupabaseService>(),
    ),
  );

  sl.registerLazySingleton<FocusRepository>(
    () => FocusRepository(
      storage: sl<LocalStorageService>(),
      supabase: sl<SupabaseService>(),
    ),
  );

  sl.registerLazySingleton<InsightsRepository>(
    () => InsightsRepository(
      storage: sl<LocalStorageService>(),
      supabase: sl<SupabaseService>(),
      habitRepo: sl<HabitRepository>(),
      plannerRepo: sl<PlannerRepository>(),
    ),
  );

  sl.registerLazySingleton<AssistantRepository>(
    () => AssistantRepository(
      storage: sl<LocalStorageService>(),
      supabase: sl<SupabaseService>(),
      plannerRepo: sl<PlannerRepository>(),
      habitRepo: sl<HabitRepository>(),
      goalRepo: sl<GoalRepository>(),
      noteRepo: sl<NoteRepository>(),
    ),
  );

  sl.registerLazySingleton<VaultRepository>(
    () => VaultRepository(
      sl<LocalStorageService>(),
      sl<SupabaseService>(),
    ),
  );

  // Restore active Focus timer state seamlessly across cold starts
  await FocusSessionController().restoreFromStorage();
}
