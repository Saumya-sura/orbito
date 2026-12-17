import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/focus_alarm_service.dart';
import 'package:orbito/core/services/focus_soundscape_player.dart';
import 'package:orbito/core/services/home_widget_service.dart';
import 'package:orbito/core/services/os_reminder_service.dart';
import 'package:orbito/core/services/web_focus_bridge.dart';
import 'package:orbito/core/storage/local_storage_service.dart';
import 'package:orbito/features/focus/data/repositories/focus_repository.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/domain/services/focus_gamification_engine.dart';
import 'package:orbito/features/planner/data/repositories/planner_repository.dart';
import 'package:orbito/features/planner/domain/models/task_item.dart';

class FocusTimerSnapshot {
  final bool hasActiveSession;
  final bool isRunning;
  final bool isBreakPhase;
  final FocusMode mode;
  final FocusSubMode subMode;
  final String focusCategory;
  final String taskTitle;
  final String? connectedTaskId;
  final String? connectedNoteId;
  final int displaySeconds; // Remaining for countdown/break, Elapsed for openFlow
  final int totalPlannedSeconds;
  final int totalFocusedSecondsSoFar;
  final int currentRound;
  final int totalRounds;
  final int pomodoroFocusMinutes;
  final int pomodoroBreakMinutes;
  final bool isPreviewAlarmTest;

  const FocusTimerSnapshot({
    this.hasActiveSession = false,
    this.isRunning = false,
    this.isBreakPhase = false,
    this.mode = FocusMode.pomodoro,
    this.subMode = FocusSubMode.pomodoroCycle,
    this.focusCategory = 'Deep Work',
    this.taskTitle = 'Focused Work Session',
    this.connectedTaskId,
    this.connectedNoteId,
    this.displaySeconds = 25 * 60,
    this.totalPlannedSeconds = 25 * 60,
    this.totalFocusedSecondsSoFar = 0,
    this.currentRound = 1,
    this.totalRounds = 2,
    this.pomodoroFocusMinutes = 25,
    this.pomodoroBreakMinutes = 5,
    this.isPreviewAlarmTest = false,
  });

  double get progress {
    if (subMode == FocusSubMode.openFlowStopwatch && !isBreakPhase) {
      // Soft looping visual dial every 60 mins for stopwatch
      return (displaySeconds % 3600) / 3600.0;
    }
    if (totalPlannedSeconds <= 0) return 0.0;
    return (1.0 - (displaySeconds / totalPlannedSeconds)).clamp(0.0, 1.0);
  }

  FocusTimerSnapshot copyWith({
    bool? hasActiveSession,
    bool? isRunning,
    bool? isBreakPhase,
    FocusMode? mode,
    FocusSubMode? subMode,
    String? focusCategory,
    String? taskTitle,
    String? connectedTaskId,
    String? connectedNoteId,
    int? displaySeconds,
    int? totalPlannedSeconds,
    int? totalFocusedSecondsSoFar,
    int? currentRound,
    int? totalRounds,
    int? pomodoroFocusMinutes,
    int? pomodoroBreakMinutes,
    bool? isPreviewAlarmTest,
  }) {
    return FocusTimerSnapshot(
      hasActiveSession: hasActiveSession ?? this.hasActiveSession,
      isRunning: isRunning ?? this.isRunning,
      isBreakPhase: isBreakPhase ?? this.isBreakPhase,
      mode: mode ?? this.mode,
      subMode: subMode ?? this.subMode,
      focusCategory: focusCategory ?? this.focusCategory,
      taskTitle: taskTitle ?? this.taskTitle,
      connectedTaskId: connectedTaskId ?? this.connectedTaskId,
      connectedNoteId: connectedNoteId ?? this.connectedNoteId,
      displaySeconds: displaySeconds ?? this.displaySeconds,
      totalPlannedSeconds: totalPlannedSeconds ?? this.totalPlannedSeconds,
      totalFocusedSecondsSoFar:
          totalFocusedSecondsSoFar ?? this.totalFocusedSecondsSoFar,
      currentRound: currentRound ?? this.currentRound,
      totalRounds: totalRounds ?? this.totalRounds,
      pomodoroFocusMinutes: pomodoroFocusMinutes ?? this.pomodoroFocusMinutes,
      pomodoroBreakMinutes: pomodoroBreakMinutes ?? this.pomodoroBreakMinutes,
      isPreviewAlarmTest: isPreviewAlarmTest ?? this.isPreviewAlarmTest,
    );
  }
}

/// Global Focus Session Controller with wall-clock drift protection
class FocusSessionController extends ChangeNotifier {
  static final FocusSessionController _instance = FocusSessionController._internal();
  factory FocusSessionController() => _instance;
  FocusSessionController._internal() {
    FocusAlarmService.externalFocusControlHandler = handleExternalNotificationControl;
  }

  Future<void> handleExternalNotificationControl(String action) async {
    switch (action) {
      case 'pause':
        pause();
        break;
      case 'resume':
        resume();
        break;
      case 'add5':
        extendSessionMinutes(5);
        break;
      case 'complete':
        await completeSessionNow(triggerAlarm: false);
        break;
    }
  }

  String? _lastCompletedNoteId;
  String? get lastCompletedNoteId => _lastCompletedNoteId;

  void setConnectedNoteId(String? noteId) {
    if (!_snapshot.hasActiveSession) return;
    _snapshot = FocusTimerSnapshot(
      hasActiveSession: _snapshot.hasActiveSession,
      isRunning: _snapshot.isRunning,
      isBreakPhase: _snapshot.isBreakPhase,
      mode: _snapshot.mode,
      subMode: _snapshot.subMode,
      focusCategory: _snapshot.focusCategory,
      taskTitle: _snapshot.taskTitle,
      connectedTaskId: _snapshot.connectedTaskId,
      connectedNoteId: noteId,
      displaySeconds: _snapshot.displaySeconds,
      totalPlannedSeconds: _snapshot.totalPlannedSeconds,
      totalFocusedSecondsSoFar: _snapshot.totalFocusedSecondsSoFar,
      currentRound: _snapshot.currentRound,
      totalRounds: _snapshot.totalRounds,
      pomodoroFocusMinutes: _snapshot.pomodoroFocusMinutes,
      pomodoroBreakMinutes: _snapshot.pomodoroBreakMinutes,
    );
    notifyListeners();
  }

  FocusTimerSnapshot _snapshot = const FocusTimerSnapshot();
  FocusTimerSnapshot get snapshot => _snapshot;

  static final String localDeviceId = const Uuid().v4();

  Timer? _tickTimer;
  DateTime? _phaseStartedAt;
  DateTime? _phaseTargetEndAt;
  DateTime? _pausedAt;
  DateTime? _sessionStartedAt;
  int _accumulatedFocusSeconds = 0;
  bool _enableAudioOnFinish = true;

  @override
  void notifyListeners() {
    _syncBrowserTabTitle();
    super.notifyListeners();
  }

  @visibleForTesting
  static String formatBrowserTabTitle(FocusTimerSnapshot snap) {
    if (!snap.hasActiveSession) {
      return 'Orbito — Personal Life OS';
    }
    final h = snap.displaySeconds ~/ 3600;
    final m = ((snap.displaySeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (snap.displaySeconds % 60).toString().padLeft(2, '0');
    final clock = h > 0 ? '$h:$m:$s' : '$m:$s';
    final prefix = !snap.isRunning
        ? '⏸'
        : (snap.isBreakPhase
            ? '☕'
            : (snap.subMode == FocusSubMode.openFlowStopwatch ? '🌊' : '🍅'));
    final label = snap.isBreakPhase ? 'Rest Break' : snap.taskTitle;
    return '$prefix $clock • $label — Orbito';
  }

  void _syncBrowserTabTitle() {
    if (!kIsWeb) return;
    WebFocusBridge.setTabTitle(formatBrowserTabTitle(_snapshot));
    if (_snapshot.hasActiveSession) {
      WebFocusBridge.updateFaviconOrbit(
        progress: _snapshot.progress,
        isFocusing: true,
        isPaused: !_snapshot.isRunning,
      );
    }
  }

  /// Launches a structured Pomodoro session (e.g., 25/5 or 50/10 across N rounds)
  void startPomodoro({
    required int focusMinutes,
    required int breakMinutes,
    required int rounds,
    required String category,
    required String taskTitle,
    String? connectedTaskId,
    String? connectedNoteId,
    bool enableAudioLoop = true,
  }) {
    _cancelTimer();
    if (enableAudioLoop) {
      FocusAlarmService().warmUpAudio();
    }
    if (kIsWeb && AppPreferencesController().webPushEnabled) {
      WebFocusBridge.requestNotificationPermission();
    }

    final plannedSecs = focusMinutes * 60;
    final now = DateTime.now();
    _sessionStartedAt = now;
    _phaseStartedAt = now;
    _phaseTargetEndAt = now.add(Duration(seconds: plannedSecs));
    _pausedAt = null;
    _accumulatedFocusSeconds = 0;
    _enableAudioOnFinish = enableAudioLoop;

    _snapshot = FocusTimerSnapshot(
      hasActiveSession: true,
      isRunning: true,
      isBreakPhase: false,
      mode: FocusMode.pomodoro,
      subMode: FocusSubMode.pomodoroCycle,
      focusCategory: category,
      taskTitle: taskTitle.trim().isEmpty ? 'Pomodoro Deep Sprint' : taskTitle.trim(),
      connectedTaskId: connectedTaskId,
      connectedNoteId: connectedNoteId,
      displaySeconds: plannedSecs,
      totalPlannedSeconds: plannedSecs,
      totalFocusedSecondsSoFar: 0,
      currentRound: 1,
      totalRounds: rounds.clamp(1, 8),
      pomodoroFocusMinutes: focusMinutes,
      pomodoroBreakMinutes: breakMinutes,
    );

    _startTicking();
    _persistActiveTimer();
    notifyListeners();
  }

  /// Adds extra minutes to an active countdown timer (and updates widget/alarm/notification).
  void extendSessionMinutes(int minutes) {
    if (!_snapshot.hasActiveSession || minutes <= 0) return;
    if (_snapshot.subMode == FocusSubMode.openFlowStopwatch && !_snapshot.isBreakPhase) {
      return;
    }
    final addSecs = minutes * 60;
    if (_phaseTargetEndAt != null) {
      _phaseTargetEndAt = _phaseTargetEndAt!.add(Duration(seconds: addSecs));
    }
    _snapshot = FocusTimerSnapshot(
      hasActiveSession: _snapshot.hasActiveSession,
      isRunning: _snapshot.isRunning,
      isBreakPhase: _snapshot.isBreakPhase,
      mode: _snapshot.mode,
      subMode: _snapshot.subMode,
      focusCategory: _snapshot.focusCategory,
      taskTitle: _snapshot.taskTitle,
      connectedTaskId: _snapshot.connectedTaskId,
      connectedNoteId: _snapshot.connectedNoteId,
      displaySeconds: _snapshot.displaySeconds + addSecs,
      totalPlannedSeconds: _snapshot.totalPlannedSeconds + addSecs,
      totalFocusedSecondsSoFar: _snapshot.totalFocusedSecondsSoFar,
      currentRound: _snapshot.currentRound,
      totalRounds: _snapshot.totalRounds,
      pomodoroFocusMinutes: _snapshot.pomodoroFocusMinutes,
      pomodoroBreakMinutes: _snapshot.pomodoroBreakMinutes,
    );
    _persistActiveTimer();
    notifyListeners();
  }

  /// Stamps focus quality (`locked_in` | `steady` | `distracted`) onto a completed session.
  Future<void> recordFocusQuality(FocusSession session, String quality) async {
    if (!session.isCompleted || !sl.isRegistered<FocusRepository>()) return;
    final updated = session.copyWith(focusQuality: quality);
    await sl<FocusRepository>().saveSession(updated);
    notifyListeners();
  }

  /// Launches an open-ended Count-Up Stopwatch session (#18) that logs exact elapsed minutes on completion.
  void startStopwatch({
    required String category,
    required String taskTitle,
    String? connectedTaskId,
    String? connectedNoteId,
    bool enableAudioLoop = true,
  }) {
    startCustomOwn(
      subMode: FocusSubMode.openFlowStopwatch,
      category: category,
      taskTitle: taskTitle,
      connectedTaskId: connectedTaskId,
      connectedNoteId: connectedNoteId,
      enableAudioLoop: enableAudioLoop,
    );
  }

  /// Launches "Focus On My Own": either a custom countdown or an open stopwatch flow
  void startCustomOwn({
    required FocusSubMode subMode,
    int customMinutes = 45,
    required String category,
    required String taskTitle,
    String? connectedTaskId,
    String? connectedNoteId,
    bool enableAudioLoop = true,
  }) {
    assert(subMode != FocusSubMode.pomodoroCycle);
    _cancelTimer();
    if (enableAudioLoop) {
      FocusAlarmService().warmUpAudio();
    }
    if (kIsWeb) {
      WebFocusBridge.requestNotificationPermission();
    }

    final now = DateTime.now();
    final isStopwatch = subMode == FocusSubMode.openFlowStopwatch;
    final plannedSecs = isStopwatch ? 0 : customMinutes * 60;

    _sessionStartedAt = now;
    _phaseStartedAt = now;
    _phaseTargetEndAt = isStopwatch ? null : now.add(Duration(seconds: plannedSecs));
    _pausedAt = null;
    _accumulatedFocusSeconds = 0;
    _enableAudioOnFinish = enableAudioLoop;

    _snapshot = FocusTimerSnapshot(
      hasActiveSession: true,
      isRunning: true,
      isBreakPhase: false,
      mode: FocusMode.customOwn,
      subMode: subMode,
      focusCategory: category,
      taskTitle: taskTitle.trim().isEmpty ? 'Solo Focus Session' : taskTitle.trim(),
      connectedTaskId: connectedTaskId,
      connectedNoteId: connectedNoteId,
      displaySeconds: isStopwatch ? 0 : plannedSecs,
      totalPlannedSeconds: plannedSecs,
      totalFocusedSecondsSoFar: 0,
      currentRound: 1,
      totalRounds: 1,
    );

    _startTicking();
    _persistActiveTimer();
    notifyListeners();
  }

  void pause() {
    if (!_snapshot.hasActiveSession || !_snapshot.isRunning) return;
    _updateClockState();
    _pausedAt = DateTime.now();
    _cancelTimer();
    _snapshot = FocusTimerSnapshot(
      hasActiveSession: _snapshot.hasActiveSession,
      isRunning: false,
      isBreakPhase: _snapshot.isBreakPhase,
      mode: _snapshot.mode,
      subMode: _snapshot.subMode,
      focusCategory: _snapshot.focusCategory,
      taskTitle: _snapshot.taskTitle,
      connectedTaskId: _snapshot.connectedTaskId,
      connectedNoteId: _snapshot.connectedNoteId,
      displaySeconds: _snapshot.displaySeconds,
      totalPlannedSeconds: _snapshot.totalPlannedSeconds,
      totalFocusedSecondsSoFar: _snapshot.totalFocusedSecondsSoFar,
      currentRound: _snapshot.currentRound,
      totalRounds: _snapshot.totalRounds,
      pomodoroFocusMinutes: _snapshot.pomodoroFocusMinutes,
      pomodoroBreakMinutes: _snapshot.pomodoroBreakMinutes,
    );
    _persistActiveTimer();
    OsReminderService.cancelFocusEndReminder();
    notifyListeners();
  }

  void resume() {
    if (!_snapshot.hasActiveSession || _snapshot.isRunning) return;
    final now = DateTime.now();
    if (_pausedAt != null) {
      final pausedDuration = now.difference(_pausedAt!);
      if (_phaseTargetEndAt != null) {
        _phaseTargetEndAt = _phaseTargetEndAt!.add(pausedDuration);
      }
      if (_phaseStartedAt != null) {
        _phaseStartedAt = _phaseStartedAt!.add(pausedDuration);
      }
    }
    _pausedAt = null;

    _snapshot = FocusTimerSnapshot(
      hasActiveSession: true,
      isRunning: true,
      isBreakPhase: _snapshot.isBreakPhase,
      mode: _snapshot.mode,
      subMode: _snapshot.subMode,
      focusCategory: _snapshot.focusCategory,
      taskTitle: _snapshot.taskTitle,
      connectedTaskId: _snapshot.connectedTaskId,
      connectedNoteId: _snapshot.connectedNoteId,
      displaySeconds: _snapshot.displaySeconds,
      totalPlannedSeconds: _snapshot.totalPlannedSeconds,
      totalFocusedSecondsSoFar: _snapshot.totalFocusedSecondsSoFar,
      currentRound: _snapshot.currentRound,
      totalRounds: _snapshot.totalRounds,
      pomodoroFocusMinutes: _snapshot.pomodoroFocusMinutes,
      pomodoroBreakMinutes: _snapshot.pomodoroBreakMinutes,
    );

    _startTicking();
    _persistActiveTimer();
    notifyListeners();
  }

  void startRestBreak() {
    if (_snapshot.mode != FocusMode.pomodoro) return;
    _cancelTimer();

    final breakSecs = _snapshot.pomodoroBreakMinutes * 60;
    final now = DateTime.now();
    _phaseStartedAt = now;
    _phaseTargetEndAt = now.add(Duration(seconds: breakSecs));
    _pausedAt = null;

    _snapshot = FocusTimerSnapshot(
      hasActiveSession: true,
      isRunning: true,
      isBreakPhase: true,
      mode: _snapshot.mode,
      subMode: _snapshot.subMode,
      focusCategory: _snapshot.focusCategory,
      taskTitle: _snapshot.taskTitle,
      connectedTaskId: _snapshot.connectedTaskId,
      connectedNoteId: _snapshot.connectedNoteId,
      displaySeconds: breakSecs,
      totalPlannedSeconds: breakSecs,
      totalFocusedSecondsSoFar: _accumulatedFocusSeconds,
      currentRound: _snapshot.currentRound,
      totalRounds: _snapshot.totalRounds,
      pomodoroFocusMinutes: _snapshot.pomodoroFocusMinutes,
      pomodoroBreakMinutes: _snapshot.pomodoroBreakMinutes,
    );

    _startTicking();
    _persistActiveTimer();
    notifyListeners();
  }

  void startNextPomodoroRound() {
    _cancelTimer();
    final nextRound = _snapshot.currentRound + 1;
    final focusSecs = _snapshot.pomodoroFocusMinutes * 60;
    final now = DateTime.now();
    _phaseStartedAt = now;
    _phaseTargetEndAt = now.add(Duration(seconds: focusSecs));
    _pausedAt = null;

    _snapshot = FocusTimerSnapshot(
      hasActiveSession: true,
      isRunning: true,
      isBreakPhase: false,
      mode: _snapshot.mode,
      subMode: _snapshot.subMode,
      focusCategory: _snapshot.focusCategory,
      taskTitle: _snapshot.taskTitle,
      connectedTaskId: _snapshot.connectedTaskId,
      connectedNoteId: _snapshot.connectedNoteId,
      displaySeconds: focusSecs,
      totalPlannedSeconds: focusSecs,
      totalFocusedSecondsSoFar: _accumulatedFocusSeconds,
      currentRound: nextRound,
      totalRounds: _snapshot.totalRounds,
      pomodoroFocusMinutes: _snapshot.pomodoroFocusMinutes,
      pomodoroBreakMinutes: _snapshot.pomodoroBreakMinutes,
    );

    _startTicking();
    _persistActiveTimer();
    notifyListeners();
  }

  /// Completes current session immediately (e.g. Open Flow stop & claim tag, or early finish)
  Future<FocusSession?> completeSessionNow({bool triggerAlarm = true}) async {
    if (!_snapshot.hasActiveSession) return null;
    _updateClockState();
    _cancelTimer();

    int phaseElapsed = 0;
    if (!_snapshot.isBreakPhase) {
      if (_snapshot.subMode == FocusSubMode.openFlowStopwatch) {
        phaseElapsed = _snapshot.displaySeconds;
      } else {
        phaseElapsed = (_snapshot.totalPlannedSeconds - _snapshot.displaySeconds).clamp(0, _snapshot.totalPlannedSeconds);
      }
    }

    final totalFocusedSecs = (_accumulatedFocusSeconds + phaseElapsed).clamp(5, 86400);
    return await _finalizeAndPersist(
      actualDurationSeconds: totalFocusedSecs,
      triggerAlarm: triggerAlarm,
      hasPendingBreak: false,
    );
  }

  void abandonSession() {
    _cancelTimer();
    _accumulatedFocusSeconds = 0;
    _phaseStartedAt = null;
    _phaseTargetEndAt = null;
    _pausedAt = null;
    _snapshot = const FocusTimerSnapshot();
    _clearPersistedTimer();
    OsReminderService.cancelFocusEndReminder();
    notifyListeners();
  }

  /// Triggers a live test preview of the persistent completion rhyme alarm!
  Future<void> triggerTestRhymeAlarm() async {
    FocusAlarmService().warmUpAudio();
    final now = DateTime.now();
    final prefs = AppPreferencesController();
    final previewTag = FocusAchievementTag.byId('pomodoro_striker');
    final rhyme = FocusGamificationEngine.buildCompletionRhyme(
      mode: FocusMode.pomodoro,
      tag: previewTag,
      focusedMinutes: 25,
      xpEarned: 82,
      rhymeStyle: prefs.rhymeStyle,
      customVerse: prefs.customFocusRhyme,
    );
    final demoSession = FocusSession(
      id: 'preview_${now.millisecondsSinceEpoch}',
      mode: FocusMode.pomodoro,
      subMode: FocusSubMode.pomodoroCycle,
      focusCategory: 'Deep Work',
      taskTitle: 'Alarm Rhyme Preview',
      plannedDurationSeconds: 1500,
      actualDurationSeconds: 1500,
      pomodoroRoundsCompleted: 1,
      achievedTagId: previewTag.id,
      achievedTagName: previewTag.name,
      xpEarned: 82,
      sessionDate: DateFormat('yyyy-MM-dd').format(now),
      startedAt: now.subtract(const Duration(minutes: 25)),
      completedAt: now,
      isCompleted: true,
    );

    await FocusAlarmService().triggerPersistentCompletionAlarm(
      session: demoSession,
      rhyme: rhyme,
      hasPendingBreak: false,
      enableAudioLoop: true,
    );
  }

  void _startTicking() {
    _cancelTimer();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      _updateClockState();
    });
  }

  void _updateClockState() {
    if (!_snapshot.hasActiveSession || !_snapshot.isRunning) return;
    final now = DateTime.now();

    if (_snapshot.subMode == FocusSubMode.openFlowStopwatch && !_snapshot.isBreakPhase) {
      final elapsed = _phaseStartedAt != null
          ? now.difference(_phaseStartedAt!).inSeconds.clamp(0, 86400)
          : _snapshot.displaySeconds;
      if (elapsed != _snapshot.displaySeconds) {
        _snapshot = _snapshot.copyWith(
          hasActiveSession: true,
          isRunning: true,
          isBreakPhase: false,
          displaySeconds: elapsed,
          totalPlannedSeconds: 0,
          totalFocusedSecondsSoFar: _accumulatedFocusSeconds + elapsed,
          currentRound: 1,
          totalRounds: 1,
        );
        notifyListeners();
      }
      return;
    }

    if (_phaseTargetEndAt != null) {
      final remaining = _phaseTargetEndAt!.difference(now).inSeconds;
      if (remaining <= 0) {
        _onCountdownReachedZero();
      } else if (remaining != _snapshot.displaySeconds) {
        final phaseElapsed = _snapshot.totalPlannedSeconds - remaining;
        _snapshot = FocusTimerSnapshot(
          hasActiveSession: true,
          isRunning: true,
          isBreakPhase: _snapshot.isBreakPhase,
          mode: _snapshot.mode,
          subMode: _snapshot.subMode,
          focusCategory: _snapshot.focusCategory,
          taskTitle: _snapshot.taskTitle,
          connectedTaskId: _snapshot.connectedTaskId,
          connectedNoteId: _snapshot.connectedNoteId,
          displaySeconds: remaining,
          totalPlannedSeconds: _snapshot.totalPlannedSeconds,
          totalFocusedSecondsSoFar: _snapshot.isBreakPhase
              ? _accumulatedFocusSeconds
              : _accumulatedFocusSeconds + phaseElapsed,
          currentRound: _snapshot.currentRound,
          totalRounds: _snapshot.totalRounds,
          pomodoroFocusMinutes: _snapshot.pomodoroFocusMinutes,
          pomodoroBreakMinutes: _snapshot.pomodoroBreakMinutes,
        );
        notifyListeners();
      }
    }
  }

  Future<void> _onCountdownReachedZero() async {
    _cancelTimer();

    if (_snapshot.isBreakPhase) {
      // Rest break completed -> cue alarm to resume next Pomodoro round
      final now = DateTime.now();
      final breakCompleteSession = FocusSession(
        id: 'break_${now.millisecondsSinceEpoch}',
        mode: FocusMode.pomodoro,
        subMode: FocusSubMode.pomodoroCycle,
        focusCategory: _snapshot.focusCategory,
        taskTitle: 'Rest Break Concluded • Ready for Round ${_snapshot.currentRound + 1}',
        plannedDurationSeconds: _snapshot.totalPlannedSeconds,
        actualDurationSeconds: _snapshot.totalPlannedSeconds,
        pomodoroRoundsCompleted: _snapshot.currentRound,
        achievedTagId: 'pomodoro_striker',
        achievedTagName: 'Break Refreshed',
        xpEarned: 0,
        sessionDate: DateFormat('yyyy-MM-dd').format(now),
        startedAt: _phaseStartedAt ?? now,
        completedAt: now,
        isCompleted: false, // Break is not counted as work focus minutes
      );
      startNextPomodoroRound();
      pause();
      if (kIsWeb) {
        WebFocusBridge.showNotification(
          title: 'Orbito Break Complete',
          body: 'Rest finished. Ready for Pomodoro Round ${_snapshot.currentRound}!',
        );
      }
      await FocusAlarmService().triggerPersistentCompletionAlarm(
        session: breakCompleteSession,
        rhyme: 'Rest is done, your mind is bright! Time to spark the next round right. Tap to stop this gentle bell, and begin the next focus spell.',
        hasPendingBreak: false,
        enableAudioLoop: _enableAudioOnFinish,
      );
      return;
    }

    _accumulatedFocusSeconds += _snapshot.totalPlannedSeconds;

    final morePomodoroRoundsLeft =
        _snapshot.mode == FocusMode.pomodoro && _snapshot.currentRound < _snapshot.totalRounds;

    if (morePomodoroRoundsLeft) {
      // Log this finished Pomodoro round so Progress gets credit immediately, OR offer Break!
      // Logging every finished focus block immediately preserves earned credit even if interrupted during break.
      await _finalizeAndPersist(
        actualDurationSeconds: _snapshot.totalPlannedSeconds,
        triggerAlarm: true,
        hasPendingBreak: true,
        keepPomodoroContext: true,
      );
    } else {
      await _finalizeAndPersist(
        actualDurationSeconds: _snapshot.totalPlannedSeconds,
        triggerAlarm: true,
        hasPendingBreak: false,
      );
    }
  }

  Future<FocusSession> _finalizeAndPersist({
    required int actualDurationSeconds,
    required bool triggerAlarm,
    required bool hasPendingBreak,
    bool keepPomodoroContext = false,
  }) async {
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);

    int priorToday = 0;
    int dayStreak = 0;
    FocusRepository? repo;
    if (sl.isRegistered<FocusRepository>()) {
      repo = sl<FocusRepository>();
      priorToday = repo.getTodaySessionCount(referenceTime: now);
      dayStreak = repo.getStatsSummary(referenceTime: now).currentDayStreak;
    }

    final prefs = AppPreferencesController();
    final eval = FocusGamificationEngine.evaluateSession(
      mode: _snapshot.mode,
      durationSeconds: actualDurationSeconds,
      pomodoroRounds: _snapshot.currentRound,
      completedAt: now,
      priorSessionsToday: priorToday,
      currentDayStreak: dayStreak,
      rhymeStyle: prefs.rhymeStyle,
      customVerse: prefs.customFocusRhyme,
    );

    final session = FocusSession(
      id: const Uuid().v4(),
      mode: _snapshot.mode,
      subMode: _snapshot.subMode,
      focusCategory: _snapshot.focusCategory,
      taskTitle: _snapshot.taskTitle,
      connectedTaskId: _snapshot.connectedTaskId,
      plannedDurationSeconds: _snapshot.totalPlannedSeconds,
      actualDurationSeconds: actualDurationSeconds,
      pomodoroRoundsCompleted: _snapshot.mode == FocusMode.pomodoro ? _snapshot.currentRound : 1,
      achievedTagId: eval.primaryTag.id,
      achievedTagName: eval.primaryTag.name,
      xpEarned: eval.xpEarned,
      sessionDate: todayStr,
      startedAt: _sessionStartedAt ?? now.subtract(Duration(seconds: actualDurationSeconds)),
      completedAt: now,
      isCompleted: true,
    );

    if (repo != null) {
      await repo.saveSession(session);
      await _creditTaskLoggedDuration(
        taskId: session.connectedTaskId,
        durationSeconds: actualDurationSeconds,
      );
      await HomeWidgetService.syncAllWidgets();
    }

    _lastCompletedNoteId = _snapshot.connectedNoteId;

    if (keepPomodoroContext) {
      // Keep Pomodoro metadata ready so user can start break from alarm dismissal
      _snapshot = FocusTimerSnapshot(
        hasActiveSession: false,
        isRunning: false,
        isBreakPhase: false,
        mode: _snapshot.mode,
        subMode: _snapshot.subMode,
        focusCategory: _snapshot.focusCategory,
        taskTitle: _snapshot.taskTitle,
        connectedTaskId: _snapshot.connectedTaskId,
        connectedNoteId: _snapshot.connectedNoteId,
        displaySeconds: _snapshot.pomodoroBreakMinutes * 60,
        totalPlannedSeconds: _snapshot.pomodoroBreakMinutes * 60,
        totalFocusedSecondsSoFar: _accumulatedFocusSeconds,
        currentRound: _snapshot.currentRound,
        totalRounds: _snapshot.totalRounds,
        pomodoroFocusMinutes: _snapshot.pomodoroFocusMinutes,
        pomodoroBreakMinutes: _snapshot.pomodoroBreakMinutes,
      );
    } else {
      _accumulatedFocusSeconds = 0;
      _snapshot = const FocusTimerSnapshot();
    }

    _clearPersistedTimer();
    OsReminderService.cancelFocusEndReminder();
    notifyListeners();

    if (triggerAlarm) {
      if (kIsWeb && AppPreferencesController().webPushEnabled) {
        WebFocusBridge.showNotification(
          title: 'Focus Complete • ${eval.primaryTag.name}',
          body: 'Earned +${eval.xpEarned} XP on "${session.taskTitle}".',
          tag: 'orbito_focus_${session.id}',
        );
      }
      await FocusAlarmService().triggerPersistentCompletionAlarm(
        session: session,
        rhyme: eval.completionRhyme,
        hasPendingBreak: hasPendingBreak,
        enableAudioLoop: _enableAudioOnFinish,
      );
    }

    return session;
  }

  /// Restores any interrupted running or paused Focus session across app restarts
  Future<void> restoreFromStorage() async {
    if (!sl.isRegistered<LocalStorageService>()) return;
    final raw = sl<LocalStorageService>().getPreference('focus_active_timer');
    if (raw is! Map) return;

    try {
      final data = Map<String, dynamic>.from(raw);
      if (data['hasActiveSession'] != true) return;

      final isRunning = data['isRunning'] == true;
      final isBreak = data['isBreakPhase'] == true;
      final mode = FocusMode.fromString(data['mode']?.toString());
      final subMode = FocusSubMode.fromString(data['subMode']?.toString());
      final plannedSecs = (data['totalPlannedSeconds'] as num?)?.toInt() ?? 1500;
      int displaySecs = (data['displaySeconds'] as num?)?.toInt() ?? plannedSecs;
      _accumulatedFocusSeconds = (data['accumulatedFocusSeconds'] as num?)?.toInt() ?? 0;
      _enableAudioOnFinish = data['enableAudioOnFinish'] != false;

      _sessionStartedAt = _dtFromMs(data['sessionStartedAtMs']);
      _phaseStartedAt = _dtFromMs(data['phaseStartedAtMs']);
      _phaseTargetEndAt = _dtFromMs(data['phaseTargetEndAtMs']);
      _pausedAt = _dtFromMs(data['pausedAtMs']);

      _snapshot = FocusTimerSnapshot(
        hasActiveSession: true,
        isRunning: isRunning,
        isBreakPhase: isBreak,
        mode: mode,
        subMode: subMode,
        focusCategory: data['focusCategory']?.toString() ?? 'Deep Work',
        taskTitle: data['taskTitle']?.toString() ?? 'Focused Session',
        connectedTaskId: data['connectedTaskId']?.toString(),
        displaySeconds: displaySecs,
        totalPlannedSeconds: plannedSecs,
        totalFocusedSecondsSoFar: _accumulatedFocusSeconds,
        currentRound: (data['currentRound'] as num?)?.toInt() ?? 1,
        totalRounds: (data['totalRounds'] as num?)?.toInt() ?? 1,
        pomodoroFocusMinutes: (data['pomodoroFocusMinutes'] as num?)?.toInt() ?? 25,
        pomodoroBreakMinutes: (data['pomodoroBreakMinutes'] as num?)?.toInt() ?? 5,
      );

      if (isRunning) {
        if (subMode == FocusSubMode.openFlowStopwatch && !isBreak && _phaseStartedAt != null) {
          _updateClockState();
          _startTicking();
        } else if (_phaseTargetEndAt != null) {
          final remaining = _phaseTargetEndAt!.difference(DateTime.now()).inSeconds;
          if (remaining <= 0) {
            await _onCountdownReachedZero();
          } else {
            _updateClockState();
            _startTicking();
          }
        }
      }
      notifyListeners();
    } catch (_) {
      await _clearPersistedTimer();
    }
  }

  Future<void> _persistActiveTimer() async {
    if (!sl.isRegistered<LocalStorageService>()) return;
    if (!_snapshot.hasActiveSession) return;

    final payload = {
      'hasActiveSession': _snapshot.hasActiveSession,
      'isRunning': _snapshot.isRunning,
      'isBreakPhase': _snapshot.isBreakPhase,
      'mode': _snapshot.mode.name,
      'subMode': _snapshot.subMode.name,
      'focusCategory': _snapshot.focusCategory,
      'taskTitle': _snapshot.taskTitle,
      'connectedTaskId': _snapshot.connectedTaskId,
      'displaySeconds': _snapshot.displaySeconds,
      'totalPlannedSeconds': _snapshot.totalPlannedSeconds,
      'accumulatedFocusSeconds': _accumulatedFocusSeconds,
      'currentRound': _snapshot.currentRound,
      'totalRounds': _snapshot.totalRounds,
      'pomodoroFocusMinutes': _snapshot.pomodoroFocusMinutes,
      'pomodoroBreakMinutes': _snapshot.pomodoroBreakMinutes,
      'enableAudioOnFinish': _enableAudioOnFinish,
      'sessionStartedAtMs': _sessionStartedAt?.millisecondsSinceEpoch,
      'phaseStartedAtMs': _phaseStartedAt?.millisecondsSinceEpoch,
      'phaseTargetEndAtMs': _phaseTargetEndAt?.millisecondsSinceEpoch,
      'pausedAtMs': _pausedAt?.millisecondsSinceEpoch,
      'deviceId': localDeviceId,
      'sourcePlatform': kIsWeb ? 'Web' : defaultTargetPlatform.name,
      'updatedAtIso': DateTime.now().toIso8601String(),
    };

    await sl<LocalStorageService>().setPreference('focus_active_timer', payload);
    AppPreferencesController().setActiveFocusHandoff(payload);

    if (_snapshot.isRunning && _phaseTargetEndAt != null) {
      await OsReminderService.scheduleFocusEndReminder(
        targetEnd: _phaseTargetEndAt!,
        taskTitle: _snapshot.isBreakPhase ? 'Rest Break' : _snapshot.taskTitle,
        isBreak: _snapshot.isBreakPhase,
      );
    }

    final isCountdown =
        _snapshot.subMode != FocusSubMode.openFlowStopwatch || _snapshot.isBreakPhase;
    final modeLabel = _snapshot.isBreakPhase
        ? 'Rest Break'
        : (_snapshot.subMode == FocusSubMode.openFlowStopwatch
            ? 'Stopwatch'
            : (_snapshot.mode == FocusMode.pomodoro
                ? 'Pomodoro R${_snapshot.currentRound}/${_snapshot.totalRounds}'
                : 'Custom Timer'));

    await OsReminderService.updateRunningFocusNotification(
      title: _snapshot.isBreakPhase ? 'Rest Break • ${_snapshot.taskTitle}' : _snapshot.taskTitle,
      isRunning: _snapshot.isRunning,
      isCountdown: isCountdown,
      targetEpochMs: _phaseTargetEndAt?.millisecondsSinceEpoch ?? 0,
      remainingSecs: _snapshot.displaySeconds,
      phaseStartEpochMs: _phaseStartedAt?.millisecondsSinceEpoch ?? 0,
      modeLabel: modeLabel,
    );

    await HomeWidgetService.updateFocusTimerState(
      hasActiveSession: _snapshot.hasActiveSession,
      isRunning: _snapshot.isRunning,
      isCountdown: isCountdown,
      remainingSeconds: _snapshot.displaySeconds,
      phaseTargetEpochMs: _phaseTargetEndAt?.millisecondsSinceEpoch,
      phaseStartEpochMs: _phaseStartedAt?.millisecondsSinceEpoch,
      taskTitle: _snapshot.isBreakPhase ? 'Rest Break' : _snapshot.taskTitle,
    );
  }

  /// Adds logged focus minutes onto the connected Planner task so Task Cards & Worklog stay accurate.
  Future<void> _creditTaskLoggedDuration({
    required String? taskId,
    required int durationSeconds,
  }) async {
    if (taskId == null || taskId.isEmpty || durationSeconds < 30) return;
    if (!sl.isRegistered<LocalStorageService>()) return;
    try {
      final raw = sl<LocalStorageService>().getTask(taskId);
      if (raw == null) return;
      final task = TaskItem.fromMap(raw);
      final addedMins = (durationSeconds / 60).round().clamp(1, 1440);
      final updated = task.copyWith(
        actualDurationMinutes: (task.actualDurationMinutes ?? 0) + addedMins,
      );
      if (sl.isRegistered<PlannerRepository>()) {
        await sl<PlannerRepository>().saveTask(updated);
      } else {
        await sl<LocalStorageService>().saveTask(updated.id, updated.toMap());
      }
    } catch (_) {}
  }

  /// #39 Checks whether another device has an active Focus timer awaiting handoff.
  Map<String, dynamic>? get pendingRemoteHandoff {
    final handoff = AppPreferencesController().activeFocusHandoff;
    if (handoff == null || handoff['hasActiveSession'] != true) return null;
    if (handoff['deviceId']?.toString() == localDeviceId) return null;
    if (_snapshot.hasActiveSession) return null;
    final updatedAt = DateTime.tryParse(handoff['updatedAtIso']?.toString() ?? '');
    if (updatedAt != null && DateTime.now().difference(updatedAt).inHours >= 8) {
      return null;
    }
    return handoff;
  }

  /// #39 Adopts a running/paused timer from another synced device right where it left off.
  Future<bool> adoptRemoteHandoff(Map<String, dynamic> data) async {
    try {
      _cancelTimer();
      final isRunning = data['isRunning'] == true;
      final isBreak = data['isBreakPhase'] == true;
      final mode = FocusMode.fromString(data['mode']?.toString());
      final subMode = FocusSubMode.fromString(data['subMode']?.toString());
      final plannedSecs = (data['totalPlannedSeconds'] as num?)?.toInt() ?? 1500;
      final displaySecs = (data['displaySeconds'] as num?)?.toInt() ?? plannedSecs;

      _accumulatedFocusSeconds =
          (data['accumulatedFocusSeconds'] as num?)?.toInt() ?? 0;
      _enableAudioOnFinish = data['enableAudioOnFinish'] != false;
      _sessionStartedAt = _dtFromMs(data['sessionStartedAtMs']);
      _phaseStartedAt = _dtFromMs(data['phaseStartedAtMs']);
      _phaseTargetEndAt = _dtFromMs(data['phaseTargetEndAtMs']);
      _pausedAt = _dtFromMs(data['pausedAtMs']);

      _snapshot = FocusTimerSnapshot(
        hasActiveSession: true,
        isRunning: isRunning,
        isBreakPhase: isBreak,
        mode: mode,
        subMode: subMode,
        focusCategory: data['focusCategory']?.toString() ?? 'Deep Work',
        taskTitle: data['taskTitle']?.toString() ?? 'Handoff Focus Session',
        connectedTaskId: data['connectedTaskId']?.toString(),
        displaySeconds: displaySecs,
        totalPlannedSeconds: plannedSecs,
        totalFocusedSecondsSoFar: _accumulatedFocusSeconds,
        currentRound: (data['currentRound'] as num?)?.toInt() ?? 1,
        totalRounds: (data['totalRounds'] as num?)?.toInt() ?? 1,
        pomodoroFocusMinutes: (data['pomodoroFocusMinutes'] as num?)?.toInt() ?? 25,
        pomodoroBreakMinutes: (data['pomodoroBreakMinutes'] as num?)?.toInt() ?? 5,
      );

      if (isRunning) {
        if (subMode == FocusSubMode.openFlowStopwatch &&
            !isBreak &&
            _phaseStartedAt != null) {
          _updateClockState();
          _startTicking();
        } else if (_phaseTargetEndAt != null) {
          final remaining = _phaseTargetEndAt!.difference(DateTime.now()).inSeconds;
          if (remaining <= 0) {
            await _onCountdownReachedZero();
            return true;
          }
          _updateClockState();
          _startTicking();
        }
      }
      await _persistActiveTimer();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _clearPersistedTimer() async {
    if (sl.isRegistered<LocalStorageService>()) {
      await sl<LocalStorageService>().removePreference('focus_active_timer');
    }
    AppPreferencesController().setActiveFocusHandoff(null);
    await FocusSoundscapePlayer.stop();
    await OsReminderService.cancelRunningFocusNotification();
    await HomeWidgetService.updateFocusTimerState(
      hasActiveSession: false,
      isRunning: false,
      isCountdown: true,
      remainingSeconds: 0,
    );
  }

  static DateTime? _dtFromMs(dynamic raw) {
    if (raw is num) {
      return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    }
    return null;
  }

  void _cancelTimer() {
    _tickTimer?.cancel();
    _tickTimer = null;
  }

  @override
  void dispose() {
    _cancelTimer();
    super.dispose();
  }
}
