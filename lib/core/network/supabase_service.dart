import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Manages Supabase Auth session & PostgREST client access (offline-first tolerant).
class SupabaseService {
  static const String defaultUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://wydxbaapophwruzsvvqm.supabase.co',
  );
  static const String defaultPublishableKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_TdEEAQlaTuxiDlMbCmFyog_Z-w0CxRU',
  );
  static const String defaultAnonKey = defaultPublishableKey;

  static const Map<String, List<String>> optionalColumnsByTable = {
    'focus_sessions': ['focus_quality'],
    'habits': [
      'priority',
      'status',
      'pomodoro_minutes',
      'attachments',
      'connected_note_ids',
      'stack_order',
    ],
    'tasks': [
      'attachments',
      'pomodoro_minutes',
      'stack_order',
    ],
    'goals': [
      'current_value',
      'target_value',
      'target_unit',
      'check_in_dates',
    ],
    'user_preferences': [
      'visual_theme',
      'daily_focus_quota_mins',
      'weekly_focus_quota_mins',
      'focus_rhyme_style',
      'custom_focus_rhyme',
      'auto_start_break_after_alarm',
      'onboarding_completed',
      'weekday_capacity_hours',
      'weekend_capacity_hours',
      'weekend_recharge_mode',
      'sync_conflict_strategy',
      'ui_density',
      'vacation_mode_enabled',
      'vacation_start_date',
      'vacation_end_date',
      'web_push_enabled',
      'active_focus_handoff',
    ],
    'vault_files': [
      'inline_b64',
    ],
  };

  /// Upserts [data] to [table], retrying without optional schema-extension columns if
  /// the remote PostgREST schema has not yet applied optional migrations (`PGRST204`).
  static Future<void> upsertWithOptionalColumnFallback(
    SupabaseClient client,
    String table,
    Map<String, dynamic> data,
  ) async {
    try {
      if (table == 'user_preferences') {
        await client.from(table).upsert(data, onConflict: 'user_id');
      } else {
        await client.from(table).upsert(data);
      }
    } catch (e) {
      final optCols = optionalColumnsByTable[table];
      final msg = e.toString();
      final missingOpt = optCols != null &&
          (msg.contains('PGRST204') ||
              optCols.any((c) => msg.contains(c) && data.containsKey(c)));
      if (!missingOpt) rethrow;
      final fallback = Map<String, dynamic>.from(data);
      for (final c in optCols) {
        fallback.remove(c);
      }
      if (table == 'user_preferences') {
        await client.from(table).upsert(fallback, onConflict: 'user_id');
      } else {
        await client.from(table).upsert(fallback);
      }
    }
  }

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  SupabaseClient? get client {
    if (!_isInitialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  User? get currentUser => client?.auth.currentUser;
  bool get isAuthenticated => currentUser != null;

  Stream<AuthState>? get authStateChanges => client?.auth.onAuthStateChange;

  Future<AuthResponse?> signInWithEmail(String email, String password) async {
    if (!isInitialized || client == null) return null;
    return await client!.auth.signInWithPassword(email: email, password: password);
  }

  Future<AuthResponse?> signUpWithEmail(
    String email,
    String password, {
    String? displayName,
  }) async {
    if (!isInitialized || client == null) return null;
    return await client!.auth.signUp(
      email: email,
      password: password,
      data: displayName != null && displayName.trim().isNotEmpty
          ? {'display_name': displayName.trim()}
          : null,
    );
  }

  Future<void> resetPassword(String email) async {
    if (!isInitialized || client == null) return;
    await client!.auth.resetPasswordForEmail(email.trim());
  }

  Future<AuthResponse?> signInAnonymously() async {
    if (!isInitialized || client == null) return null;
    return await client!.auth.signInAnonymously();
  }

  Future<void> signOut() async {
    if (!isInitialized || client == null) return;
    await client!.auth.signOut();
  }

  Future<void> init({String? url, String? anonKey, String? publishableKey}) async {
    final effectiveUrl = url ?? defaultUrl;
    final effectiveKey = publishableKey ?? anonKey ?? defaultPublishableKey;

    if (effectiveUrl.isEmpty || effectiveKey.isEmpty) {
      debugPrint('SupabaseService: Operating in Local-First mode.');
      _isInitialized = false;
      return;
    }

    try {
      await Supabase.initialize(
        url: effectiveUrl,
        publishableKey: effectiveKey,
        debug: kDebugMode,
      );
      _isInitialized = true;
      debugPrint('SupabaseService: Connected to Supabase.');
    } catch (e) {
      debugPrint('SupabaseService: Initialization error: $e. Operating offline.');
      _isInitialized = false;
    }
  }
}
