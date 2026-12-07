import 'package:intl/intl.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../domain/models/focus_session.dart';
import '../../domain/services/focus_gamification_engine.dart';

class FocusRepository {
  final LocalStorageService _storage;
  final SupabaseService _supabase;

  FocusRepository({
    required LocalStorageService storage,
    required SupabaseService supabase,
  })  : _storage = storage,
        _supabase = supabase;

  String get _ownerKey => _supabase.currentUser?.id ?? 'guest';

  void _notifyChanged() {
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().notifyDataChanged();
    }
  }

  List<FocusSession> getAllSessions() {
    final sessions = _storage
        .getAllFocusSessions()
        .map((m) => FocusSession.fromMap(m))
        .toList();
    sessions.sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return sessions;
  }

  List<FocusSession> getSessionsForDate(String dateStr) {
    final sessions = _storage
        .getFocusSessionsForDate(dateStr)
        .map((m) => FocusSession.fromMap(m))
        .toList();
    sessions.sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return sessions;
  }

  FocusStatsSummary getStatsSummary({DateTime? referenceTime}) {
    return FocusAnalyticsEngine.summarize(
      sessions: getAllSessions(),
      referenceTime: referenceTime,
    );
  }

  int getTodaySessionCount({DateTime? referenceTime}) {
    final now = referenceTime ?? DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    return getSessionsForDate(todayStr).where((s) => s.isCompleted).length;
  }

  Future<void> saveSession(FocusSession session) async {
    final map = Map<String, dynamic>.from(session.toMap());
    await _storage.saveFocusSession(session.id, map);

    if (_supabase.isInitialized && _supabase.isAuthenticated && _supabase.currentUser != null) {
      try {
        map['user_id'] = _supabase.currentUser!.id;
        try {
          await _supabase.client!.from('focus_sessions').upsert(map);
        } catch (e) {
          if (map.containsKey('focus_quality') &&
              (e.toString().contains('focus_quality') ||
                  e.toString().contains('PGRST204'))) {
            final fallback = Map<String, dynamic>.from(map)
              ..remove('focus_quality');
            await _supabase.client!.from('focus_sessions').upsert(fallback);
          } else {
            rethrow;
          }
        }
      } catch (_) {
        await _storage.addToSyncQueue('focus_${session.id}', {
          'table': 'focus_sessions',
          'action': 'upsert',
          'owner_id': _ownerKey,
          'data': session.toMap(),
        });
      }
    } else {
      await _storage.addToSyncQueue('focus_${session.id}', {
        'table': 'focus_sessions',
        'action': 'upsert',
        'owner_id': _ownerKey,
        'data': session.toMap(),
      });
    }
    _notifyChanged();
  }

  Future<void> deleteSession(String sessionId) async {
    await _storage.deleteFocusSession(sessionId);

    if (_supabase.isInitialized && _supabase.isAuthenticated) {
      try {
        await _supabase.client!.from('focus_sessions').delete().eq('id', sessionId);
      } catch (_) {
        await _storage.addToSyncQueue('focus_del_$sessionId', {
          'table': 'focus_sessions',
          'action': 'delete',
          'owner_id': _ownerKey,
          'id': sessionId,
        });
      }
    } else {
      await _storage.addToSyncQueue('focus_del_$sessionId', {
        'table': 'focus_sessions',
        'action': 'delete',
        'owner_id': _ownerKey,
        'id': sessionId,
      });
    }
    _notifyChanged();
  }
}
