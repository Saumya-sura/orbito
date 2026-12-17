import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/services/focus_alarm_service.dart';
import '../../../../core/services/focus_session_controller.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/orbito_ambient_canvas.dart';
import '../../../knowledge_base/data/repositories/note_repository.dart';
import '../../../knowledge_base/domain/models/note.dart';
import '../../../planner/data/repositories/planner_repository.dart';
import '../../../planner/domain/models/task_item.dart';
import '../../data/repositories/focus_repository.dart';
import '../../domain/models/focus_session.dart';
import '../../domain/services/focus_gamification_engine.dart';
import '../widgets/focus_note_scratchpad_sheet.dart';
import '../widgets/focus_reactor_dial.dart';
import '../widgets/focus_soundscape_strip.dart';
import '../widgets/focus_task_period_summary_card.dart';
import '../widgets/focus_zen_overlay.dart';

class FocusCentreScreen extends StatefulWidget {
  final String? initialMode;
  final String? initialTaskId;
  final String? initialTitle;
  final int? initialMinutes;

  const FocusCentreScreen({
    super.key,
    this.initialMode,
    this.initialTaskId,
    this.initialTitle,
    this.initialMinutes,
  });

  @override
  State<FocusCentreScreen> createState() => _FocusCentreScreenState();
}

class _FocusCentreScreenState extends State<FocusCentreScreen> {
  final FocusSessionController _controller = FocusSessionController();
  final FocusAlarmService _alarm = FocusAlarmService();
  final AppPreferencesController _prefs = AppPreferencesController();
  late FocusRepository _focusRepo;
  late PlannerRepository _plannerRepo;

  // Configuration state (used when idle)
  FocusMode _selectedMode = FocusMode.pomodoro;
  FocusSubMode _customSubMode = FocusSubMode.customCountdown;
  int _pomodoroFocusMins = 25;
  int _pomodoroBreakMins = 5;
  int _pomodoroRounds = 2;
  int _customMinutes = 45;
  String _selectedCategory = 'Deep Work';
  String? _selectedTaskId;
  String? _selectedNoteId;
  final TextEditingController _intentionController = TextEditingController();

  // Telemetry view period ('today', 'week', 'month')
  String _statsPeriod = 'today';

  List<FocusSession> _allSessions = [];
  List<TaskItem> _allTasks = [];
  List<TaskItem> _todayPendingTasks = [];
  List<Note> _allNotes = [];
  late FocusStatsSummary _summary;
  bool _lastActiveSession = false;

  @override
  void initState() {
    super.initState();
    _focusRepo = sl<FocusRepository>();
    _plannerRepo = sl<PlannerRepository>();
    _lastActiveSession = _controller.snapshot.hasActiveSession;

    if (widget.initialMode == 'customOwn') {
      _selectedMode = FocusMode.customOwn;
    } else if (widget.initialMode == 'stopwatch') {
      _selectedMode = FocusMode.customOwn;
      _customSubMode = FocusSubMode.openFlowStopwatch;
    } else if (widget.initialMode == 'pomodoro') {
      _selectedMode = FocusMode.pomodoro;
    }
    if (widget.initialTitle != null && widget.initialTitle!.trim().isNotEmpty) {
      _intentionController.text = widget.initialTitle!.trim();
    }
    if (widget.initialTaskId != null && widget.initialTaskId!.trim().isNotEmpty) {
      _selectedTaskId = widget.initialTaskId!.trim();
    }
    if (widget.initialMinutes != null) {
      final mins = widget.initialMinutes!.clamp(5, 180);
      _pomodoroFocusMins = mins;
      _customMinutes = mins;
    }

    _controller.addListener(_onTimerTick);
    _alarm.isRingingNotifier.addListener(_onStateUpdated);
    _prefs.addListener(_onStateUpdated);
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.addListener(_onStateUpdated);
    }
    _reloadData();
  }

  @override
  void didUpdateWidget(covariant FocusCentreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialMode != oldWidget.initialMode ||
        widget.initialTitle != oldWidget.initialTitle ||
        widget.initialTaskId != oldWidget.initialTaskId ||
        widget.initialMinutes != oldWidget.initialMinutes) {
      setState(() {
        if (widget.initialMode == 'customOwn') {
          _selectedMode = FocusMode.customOwn;
        } else if (widget.initialMode == 'stopwatch') {
          _selectedMode = FocusMode.customOwn;
          _customSubMode = FocusSubMode.openFlowStopwatch;
        } else if (widget.initialMode == 'pomodoro') {
          _selectedMode = FocusMode.pomodoro;
        }
        if (widget.initialTitle != null && widget.initialTitle!.trim().isNotEmpty) {
          _intentionController.text = widget.initialTitle!.trim();
        }
        if (widget.initialTaskId != null && widget.initialTaskId!.trim().isNotEmpty) {
          _selectedTaskId = widget.initialTaskId!.trim();
        }
        if (widget.initialMinutes != null) {
          final mins = widget.initialMinutes!.clamp(5, 180);
          _pomodoroFocusMins = mins;
          _customMinutes = mins;
        }
      });
    }
  }

  void _onTimerTick() {
    if (!mounted) return;
    final activeNow = _controller.snapshot.hasActiveSession;
    if (activeNow != _lastActiveSession) {
      _lastActiveSession = activeNow;
      _reloadData();
    } else {
      // Avoid expensive Hive reloads on every 1-second timer tick
      setState(() {});
    }
  }

  void _onStateUpdated() {
    if (!mounted) return;
    _reloadData();
  }

  void _reloadData() {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final sessions = _focusRepo.getAllSessions();
    final allTasks = _plannerRepo.getAllTasks();
    final tasks = _plannerRepo
        .getTasksForDate(todayStr)
        .where((t) => !t.isCompleted)
        .toList();
    final summary = FocusAnalyticsEngine.summarize(sessions: sessions);
    final notes = sl.isRegistered<NoteRepository>()
        ? sl<NoteRepository>().getAllNotes()
        : const <Note>[];

    setState(() {
      _allSessions = sessions;
      _allTasks = allTasks;
      _todayPendingTasks = tasks;
      _allNotes = notes;
      _summary = summary;
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onTimerTick);
    _alarm.isRingingNotifier.removeListener(_onStateUpdated);
    _prefs.removeListener(_onStateUpdated);
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.removeListener(_onStateUpdated);
    }
    _intentionController.dispose();
    super.dispose();
  }

  void _startSelectedSession() {
    final taskTitle = _intentionController.text.trim().isNotEmpty
        ? _intentionController.text.trim()
        : (_selectedTaskId != null
            ? _todayPendingTasks
                .firstWhere(
                  (t) => t.id == _selectedTaskId,
                  orElse: () => TaskItem(
                    id: '',
                    title: '$_selectedCategory Session',
                    plannedDate: '',
                    createdAt: DateTime.now(),
                  ),
                )
                .title
            : '$_selectedCategory Focus');

    if (_selectedMode == FocusMode.pomodoro) {
      _controller.startPomodoro(
        focusMinutes: _pomodoroFocusMins,
        breakMinutes: _pomodoroBreakMins,
        rounds: _pomodoroRounds,
        category: _selectedCategory,
        taskTitle: taskTitle,
        connectedTaskId: _selectedTaskId,
        connectedNoteId: _selectedNoteId,
      );
    } else {
      _controller.startCustomOwn(
        subMode: _customSubMode,
        customMinutes: _customMinutes,
        category: _selectedCategory,
        taskTitle: taskTitle,
        connectedTaskId: _selectedTaskId,
        connectedNoteId: _selectedNoteId,
      );
    }
  }

  String _formatClock(int totalSecs) {
    final h = totalSecs ~/ 3600;
    final m = ((totalSecs % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSecs % 60).toString().padLeft(2, '0');
    if (h > 0) return '$h:$m:$s';
    return '$m:$s';
  }

  IconData _iconForTagName(String iconName) {
    switch (iconName) {
      case 'diamond':
        return Icons.diamond_outlined;
      case 'workspace_premium':
        return Icons.workspace_premium;
      case 'bolt':
        return Icons.bolt;
      case 'wb_twilight':
        return Icons.wb_twilight;
      case 'nights_stay':
        return Icons.nights_stay_outlined;
      case 'shield':
        return Icons.shield_outlined;
      case 'timer':
        return Icons.timer_outlined;
      case 'local_fire_department':
        return Icons.local_fire_department_outlined;
      default:
        return Icons.auto_awesome;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final isDesktop = MediaQuery.of(context).size.width >= 800;

    final snap = _controller.snapshot;
    final isSessionActive = snap.hasActiveSession;

    // Preview projected reward tag if user starts now
    final projectedSecs = _selectedMode == FocusMode.pomodoro
        ? _pomodoroFocusMins * 60
        : (_customSubMode == FocusSubMode.openFlowStopwatch ? 45 * 60 : _customMinutes * 60);
    final projectedEval = FocusGamificationEngine.evaluateSession(
      mode: isSessionActive ? snap.mode : _selectedMode,
      durationSeconds: isSessionActive ? snap.totalPlannedSeconds : projectedSecs,
      pomodoroRounds: isSessionActive ? snap.totalRounds : _pomodoroRounds,
      completedAt: DateTime.now(),
      priorSessionsToday: _summary.today.sessionCount,
      currentDayStreak: _summary.currentDayStreak,
      rhymeStyle: _prefs.rhymeStyle,
      customVerse: _prefs.customFocusRhyme,
    );
    final comboInfo = FocusGamificationEngine.computeComboMultiplier(
      priorSessionsToday: _summary.today.sessionCount,
      currentDayStreak: _summary.currentDayStreak,
    );

    final activeDisplaySecs = isSessionActive
        ? snap.displaySeconds
        : (_selectedMode == FocusMode.pomodoro
            ? _pomodoroFocusMins * 60
            : (_customSubMode == FocusSubMode.openFlowStopwatch ? 0 : _customMinutes * 60));

    final phaseLabel = isSessionActive
        ? (snap.isBreakPhase
            ? 'RESTORATIVE BREAK'
            : (snap.mode == FocusMode.pomodoro
                ? 'POMODORO • ROUND ${snap.currentRound}/${snap.totalRounds}'
                : (snap.subMode == FocusSubMode.openFlowStopwatch
                    ? 'SOLO FLOW • STOPWATCH'
                    : 'FOCUS ON MY OWN')))
        : (_selectedMode == FocusMode.pomodoro
            ? 'POMODORO ENGINE'
            : (_customSubMode == FocusSubMode.openFlowStopwatch
                ? 'OPEN FLOW STOPWATCH'
                : 'CUSTOM SELF-PACED'));

    final subLabel = isSessionActive
        ? (snap.isRunning ? '${snap.focusCategory} • ${snap.taskTitle}' : 'PAUSED')
        : 'Targeting ${projectedEval.primaryTag.name} (+${projectedEval.xpEarned} XP)';

    final activeDark = OrbitoThemePalettes.activePreset.dark;
    final dialAccent = isSessionActive && snap.isBreakPhase
        ? activeDark.secondary
        : (isSessionActive ? const Color(0xFFD4A253) : activeDark.primary);

    return Scaffold(
      backgroundColor: context.orbitoScaffoldBg,
      appBar: AppBar(
        leading: isDesktop
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back to Home',
                onPressed: () => context.go('/'),
              ),
        title: const Text('Focus Centre'),
        actions: [
          IconButton(
            icon: const Icon(Icons.music_note_outlined),
            tooltip: 'Rhyme & Alarm Studio',
            onPressed: _showRhymeStudioSheet,
          ),
          IconButton(
            icon: const Icon(Icons.notifications_active_outlined),
            tooltip: 'Test Completion Rhyme Alarm',
            onPressed: () => _controller.triggerTestRhymeAlarm(),
          ),
          if (MediaQuery.sizeOf(context).width < 800)
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: 'Settings & Sync',
              onPressed: () => context.go('/settings'),
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.sizeOf(context).width < 800 ? 64 : 32,
        ),
        children: [
          // #39 Cross-Device Active Focus Session Handoff Banner
          if (_controller.pendingRemoteHandoff != null) ...[
            Builder(
              builder: (_) {
                final h = _controller.pendingRemoteHandoff!;
                final title = h['taskTitle']?.toString() ?? 'Focus Session';
                final plat = h['sourcePlatform']?.toString() ?? 'Other Device';
                final secs = (h['displaySeconds'] as num?)?.toInt() ?? 0;
                final mm = (secs ~/ 60).toString().padLeft(2, '0');
                final ss = (secs % 60).toString().padLeft(2, '0');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: CalmCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    borderColor: const Color(0xFF38BDF8).withValues(alpha: 0.45),
                    child: Row(
                      children: [
                        const Icon(Icons.phonelink_rounded, size: 20, color: Color(0xFF38BDF8)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Active Session on $plat ($mm:$ss)',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => _controller.adoptRemoteHandoff(h),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF38BDF8),
                            foregroundColor: Colors.black,
                          ),
                          child: const Text('Resume Here', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],

          // 1. Gamified Mastery Passport Card
          _buildGamificationPassport(isDark, primaryColor),
          const SizedBox(height: 16),

          // 2. Hero Sanctuary Reactor Card (Timer + Mode Switcher + Config + Controls)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(activeDark.glowStart, activeDark.surface),
                  Color.alphaBlend(activeDark.glowEnd, activeDark.surfaceInset),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: activeDark.primary.withValues(alpha: 0.35),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.12),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                // Dual Mode Switcher ("Pomodoro" vs "Focus On My Own")
                if (!isSessionActive) ...[
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0E0C),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ModeTabButton(
                            title: 'Pomodoro',
                            subtitle: 'Cycles & Breaks',
                            icon: Icons.timelapse,
                            selected: _selectedMode == FocusMode.pomodoro,
                            onTap: () => setState(() => _selectedMode = FocusMode.pomodoro),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _ModeTabButton(
                            title: 'Focus On My Own',
                            subtitle: 'Custom / Open Flow',
                            icon: Icons.self_improvement,
                            selected: _selectedMode == FocusMode.customOwn,
                            onTap: () => setState(() => _selectedMode = FocusMode.customOwn),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Radial Reactor Chronograph + Zen/StandBy toggle
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: dialAccent,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.fullscreen, size: 17),
                      label: const Text(
                        'Zen / StandBy',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          PageRouteBuilder<void>(
                            pageBuilder: (_, _, _) => const FocusZenOverlay(),
                            transitionsBuilder: (_, anim, _, child) =>
                                FadeTransition(opacity: anim, child: child),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                RepaintBoundary(
                  child: FocusReactorDial(
                    progress: isSessionActive ? snap.progress : 0.0,
                    formattedTime: _formatClock(activeDisplaySecs),
                    phaseLabel: phaseLabel,
                    subLabel: subLabel,
                    isRunning: isSessionActive && snap.isRunning,
                    isBreak: snap.isBreakPhase,
                    isOpenFlow: snap.subMode == FocusSubMode.openFlowStopwatch,
                    accentColor: dialAccent,
                  ),
                ),
                const SizedBox(height: 12),

                // Ambient Soundscape Selector & Waveform Bar (#3 + D)
                FocusSoundscapeStrip(accentColor: dialAccent),
                const SizedBox(height: 12),

                // Projected Tag & Persistent Rhyme Indicator
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.workspace_premium,
                        size: 14,
                        color: Color(projectedEval.primaryTag.accentColorHex),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Achieves "${projectedEval.primaryTag.name}" (+${projectedEval.xpEarned} XP • ${comboInfo.multiplier.toStringAsFixed(2)}×) • ${_prefs.rhymeStyle.label}',
                          style: const TextStyle(color: Color(0xFFC8D5CD), fontSize: 11),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Mode-Specific Config Controls (when idle)
                if (!isSessionActive) ...[
                  if (_selectedMode == FocusMode.pomodoro)
                    _buildPomodoroConfigurator()
                  else
                    _buildCustomOwnConfigurator(),
                  const SizedBox(height: 16),

                  // Category Intent Chips + Intention / Task Link
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'FOCUS CATEGORY & INTENTION',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: FocusCategory.presets.map((cat) {
                      final isSelected = _selectedCategory == cat;
                      return ChoiceChip(
                        label: Text(
                          cat,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? activeDark.onPrimary : activeDark.textMain,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: activeDark.primary,
                        backgroundColor: activeDark.surfaceInset,
                        side: BorderSide(
                          color: isSelected
                              ? activeDark.primary
                              : Colors.white.withValues(alpha: 0.12),
                        ),
                        onSelected: (_) => setState(() => _selectedCategory = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  if (_todayPendingTasks.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      initialValue: _selectedTaskId,
                      isExpanded: true,
                      dropdownColor: activeDark.surface,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'Link Today\'s Task (Optional)',
                        labelStyle: TextStyle(color: Colors.grey[400], fontSize: 12),
                        filled: true,
                        fillColor: activeDark.surfaceInset,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('None (Custom Focus Intention)'),
                        ),
                        ..._todayPendingTasks.map(
                          (t) => DropdownMenuItem<String?>(
                            value: t.id,
                            child: Text(
                              t.actualDurationMinutes != null && t.actualDurationMinutes! > 0
                                  ? '${t.title} (${t.actualDurationMinutes}m logged)'
                                  : t.title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (val) => setState(() => _selectedTaskId = val),
                    ),
                    const SizedBox(height: 10),
                  ],

                  if (_allNotes.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      initialValue: _selectedNoteId,
                      isExpanded: true,
                      dropdownColor: activeDark.surface,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'Attach Knowledge Base Note (Optional)',
                        labelStyle: TextStyle(color: Colors.grey[400], fontSize: 12),
                        filled: true,
                        fillColor: activeDark.surfaceInset,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Auto-create "Focus Scratchpad & Debrief"'),
                        ),
                        ..._allNotes.map(
                          (n) => DropdownMenuItem<String?>(
                            value: n.id,
                            child: Text(n.title, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                      onChanged: (val) => setState(() => _selectedNoteId = val),
                    ),
                    const SizedBox(height: 10),
                  ],

                  TextField(
                    controller: _intentionController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Session intention (e.g. Architecture deep dive)...',
                      hintStyle: TextStyle(color: Colors.grey[500], fontSize: 12),
                      filled: true,
                      fillColor: activeDark.surfaceInset,
                      prefixIcon: Icon(Icons.edit_note, color: activeDark.primary, size: 20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Initiate Action
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _startSelectedSession,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: activeDark.primary,
                        foregroundColor: activeDark.onPrimary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 22),
                      label: Text(
                        _selectedMode == FocusMode.pomodoro
                            ? 'Initiate Pomodoro ($_pomodoroFocusMins min)'
                            : (_customSubMode == FocusSubMode.openFlowStopwatch
                                ? 'Start Open-Ended Stopwatch (00:00 →)'
                                : 'Start Solo Focus ($_customMinutes min)'),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  if (_selectedMode != FocusMode.customOwn ||
                      _customSubMode != FocusSubMode.openFlowStopwatch) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFD4A253),
                      ),
                      onPressed: () {
                        setState(() {
                          _selectedMode = FocusMode.customOwn;
                          _customSubMode = FocusSubMode.openFlowStopwatch;
                        });
                        _startSelectedSession();
                      },
                      icon: const Icon(Icons.timer_rounded, size: 17),
                      label: const Text(
                        'Or Start Ad-Hoc Count-Up Stopwatch Now',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ] else ...[
                  // Active Running / Paused Session Controls
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white24),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        ),
                        onPressed: () {
                          if (snap.isRunning) {
                            _controller.pause();
                          } else {
                            _controller.resume();
                          }
                        },
                        icon: Icon(snap.isRunning ? Icons.pause : Icons.play_arrow, size: 18),
                        label: Text(snap.isRunning ? 'Pause' : 'Resume'),
                      ),
                      if (snap.subMode != FocusSubMode.openFlowStopwatch ||
                          snap.isBreakPhase)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: dialAccent,
                            side: BorderSide(color: dialAccent.withValues(alpha: 0.45)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          onPressed: () => _controller.extendSessionMinutes(5),
                          child: const Text('+5m'),
                        ),
                      if (snap.isBreakPhase)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF7CA5B8),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          ),
                          onPressed: () => _controller.startNextPomodoroRound(),
                          icon: const Icon(Icons.skip_next, size: 18),
                          label: const Text('Start Next Round'),
                        )
                      else
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: activeDark.primary,
                            foregroundColor: activeDark.onPrimary,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          ),
                          onPressed: () async {
                            await _controller.completeSessionNow(triggerAlarm: true);
                          },
                          icon: const Icon(Icons.workspace_premium, size: 18),
                          label: const Text('Complete & Claim Tag'),
                        ),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFFD0DDD3)),
                        onPressed: () => FocusNoteScratchpadSheet.show(context),
                        icon: const Icon(Icons.edit_note_rounded, size: 18),
                        label: const Text('Note Scratchpad'),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: Colors.redAccent.shade100),
                        onPressed: () => _controller.abandonSession(),
                        icon: const Icon(Icons.close, size: 16),
                        label: const Text('Cancel'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 3. End-of-Day / Week / Month Focus Analytics
          _buildPeriodAnalyticsCard(isDark, primaryColor),
          const SizedBox(height: 18),

          // 3a. Focus & Task Weekly/Monthly Summary + Calendar Heatmap
          FocusTaskPeriodSummaryCard(
            sessions: _allSessions,
            tasks: _allTasks,
          ),
          const SizedBox(height: 18),

          // 3b. Daily & Weekly Quotas + Weekly Boss Quests
          _buildQuotasAndQuestsCard(isDark, primaryColor),
          const SizedBox(height: 18),

          // 4. Gamified Earned Achievement Tags Cabinet
          _buildTagsCabinetCard(isDark, primaryColor),
          const SizedBox(height: 18),

          // 5. Recent Focus Sessions Feed
          _buildRecentSessionsCard(isDark, primaryColor),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildGamificationPassport(bool isDark, Color primaryColor) {
    final rank = _summary.rankProfile;
    final totalTagsCount = _summary.tagUnlockCounts.values.fold<int>(0, (a, b) => a + b);
    final combo = FocusGamificationEngine.computeComboMultiplier(
      priorSessionsToday: _summary.today.sessionCount,
      currentDayStreak: _summary.currentDayStreak,
    );

    return CalmCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryColor, OrbitoThemePalettes.activePreset.dark.secondary],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.military_tech, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'LEVEL ${rank.level} • ${rank.rankTitle.toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: primaryColor,
                          ),
                        ),
                        if (combo.multiplier > 1.0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4A253).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFD4A253).withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              '⚡ ${combo.label}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFD4A253),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rank.nextRankTitle != null
                          ? '${rank.totalXp} XP • ${rank.xpRemainingForNext} XP to ${rank.nextRankTitle}'
                          : '${rank.totalXp} XP • Peak Mastery Achieved',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: rank.progressToNextLevel,
              minHeight: 7,
              backgroundColor: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFD4A253)),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _PassportStatPill(
                icon: Icons.local_fire_department,
                color: Colors.orange,
                label: '${_summary.currentDayStreak}d Streak',
              ),
              const SizedBox(width: 8),
              _PassportStatPill(
                icon: Icons.today,
                color: primaryColor,
                label: 'Today ${_summary.today.formattedDuration}',
              ),
              const SizedBox(width: 8),
              _PassportStatPill(
                icon: Icons.workspace_premium,
                color: const Color(0xFFD4A253),
                label: '$totalTagsCount Tags',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPomodoroConfigurator() {
    final presets = [
      (label: 'Classic 25/5', focus: 25, rest: 5),
      (label: 'Deep 50/10', focus: 50, rest: 10),
      (label: 'Ultra 90/20', focus: 90, rest: 20),
      (label: '1m Quick', focus: 1, rest: 1),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'POMODORO CADENCE',
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: presets.map((p) {
            final selected = _pomodoroFocusMins == p.focus && _pomodoroBreakMins == p.rest;
            return ChoiceChip(
              label: Text(
                p.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: selected ? const Color(0xFF0C100D) : const Color(0xFFD0DDD3),
                ),
              ),
              selected: selected,
              selectedColor: const Color(0xFFD4A253),
              backgroundColor: const Color(0xFF1A221D),
              onSelected: (_) {
                setState(() {
                  _pomodoroFocusMins = p.focus;
                  _pomodoroBreakMins = p.rest;
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Cycles: $_pomodoroRounds rounds (${_pomodoroFocusMins}m + ${_pomodoroBreakMins}m break)',
                style: const TextStyle(color: Color(0xFFC8D5CD), fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: _pomodoroRounds > 1
                      ? () => setState(() => _pomodoroRounds--)
                      : null,
                  icon: Icon(Icons.remove_circle_outline, color: OrbitoThemePalettes.activePreset.dark.primary),
                ),
                Text(
                  '$_pomodoroRounds',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: _pomodoroRounds < 6
                      ? () => setState(() => _pomodoroRounds++)
                      : null,
                  icon: Icon(Icons.add_circle_outline, color: OrbitoThemePalettes.activePreset.dark.primary),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCustomOwnConfigurator() {
    const quickMins = [1, 15, 30, 45, 60, 90, 120];
    final isStopwatch = _customSubMode == FocusSubMode.openFlowStopwatch;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _customSubMode = FocusSubMode.customCountdown),
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  decoration: BoxDecoration(
                    color: !isStopwatch
                        ? OrbitoThemePalettes.activePreset.dark.primary
                        : OrbitoThemePalettes.activePreset.dark.surfaceInset,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: !isStopwatch
                          ? OrbitoThemePalettes.activePreset.dark.primary
                          : Colors.white12,
                    ),
                  ),
                  child: Text(
                    'Custom Timer',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: !isStopwatch
                          ? OrbitoThemePalettes.activePreset.dark.onPrimary
                          : OrbitoThemePalettes.activePreset.dark.textMain,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _customSubMode = FocusSubMode.openFlowStopwatch),
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  decoration: BoxDecoration(
                    color: isStopwatch ? const Color(0xFFD4A253) : const Color(0xFF1A221D),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isStopwatch ? const Color(0xFFD4A253) : Colors.white12,
                    ),
                  ),
                  child: Text(
                    'Open Flow (Count Up)',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isStopwatch ? const Color(0xFF0C100D) : const Color(0xFFD0DDD3),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (!isStopwatch) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Self-Paced Duration',
                  style: TextStyle(color: Color(0xFFC8D5CD), fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$_customMinutes min',
                style: TextStyle(
                  color: OrbitoThemePalettes.activePreset.dark.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Slider(
            value: _customMinutes.toDouble(),
            min: 1,
            max: 180,
            divisions: 179,
            activeColor: OrbitoThemePalettes.activePreset.dark.primary,
            inactiveColor: Colors.white12,
            onChanged: (v) => setState(() => _customMinutes = v.round()),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: quickMins.map((m) {
              final selected = _customMinutes == m;
              final dPal = OrbitoThemePalettes.activePreset.dark;
              return ActionChip(
                backgroundColor: selected ? dPal.primary : dPal.surfaceInset,
                label: Text(
                  '${m}m',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: selected ? dPal.onPrimary : dPal.textMain,
                  ),
                ),
                onPressed: () => setState(() => _customMinutes = m),
              );
            }).toList(),
          ),
        ] else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: const Text(
              'Open-Ended Stopwatch counts upward from 00:00 without a fixed countdown limit (with live lockscreen pill on Android). Tap "Complete & Claim Tag" anytime to log exact elapsed minutes onto your linked task & Worklog.',
              style: TextStyle(color: Color(0xFFC8D5CD), fontSize: 12, height: 1.4),
            ),
          ),
      ],
    );
  }

  Widget _buildPeriodAnalyticsCard(bool isDark, Color primaryColor) {
    final bucket = _statsPeriod == 'today'
        ? _summary.today
        : (_statsPeriod == 'week' ? _summary.thisWeek : _summary.thisMonth);

    final periodTitle = _statsPeriod == 'today'
        ? 'TODAY\'S FOCUS'
        : (_statsPeriod == 'week' ? 'THIS WEEK\'S FOCUS' : 'THIS MONTH\'S FOCUS');

    final labels = {1: 'M', 2: 'T', 3: 'W', 4: 'T', 5: 'F', 6: 'S', 7: 'S'};
    int maxDayMins = 60;
    _summary.weekdayMinutes.forEach((_, v) {
      if (v > maxDayMins) maxDayMins = v;
    });

    return CalmCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'FOCUS TELEMETRY (DAY • WEEK • MONTH)',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Period switcher pills
          Row(
            children: [
              _PeriodChip(
                label: 'Today (${_summary.today.formattedDuration})',
                selected: _statsPeriod == 'today',
                primaryColor: primaryColor,
                onTap: () => setState(() => _statsPeriod = 'today'),
              ),
              const SizedBox(width: 8),
              _PeriodChip(
                label: 'Week (${_summary.thisWeek.formattedDuration})',
                selected: _statsPeriod == 'week',
                primaryColor: primaryColor,
                onTap: () => setState(() => _statsPeriod = 'week'),
              ),
              const SizedBox(width: 8),
              _PeriodChip(
                label: 'Month (${_summary.thisMonth.formattedDuration})',
                selected: _statsPeriod == 'month',
                primaryColor: primaryColor,
                onTap: () => setState(() => _statsPeriod = 'month'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Highlight Box
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        periodTitle,
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bucket.formattedDuration,
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: primaryColor),
                      ),
                      Text(
                        '${bucket.sessionCount} sessions • +${bucket.totalXp} XP earned',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Pomodoro: ${bucket.pomodoroCount}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    Text('On My Own: ${bucket.customOwnCount}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    Text('Tags: ${bucket.earnedTags.length}', style: const TextStyle(fontSize: 11, color: Color(0xFFD4A253), fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),

          if (bucket.earnedTags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: bucket.earnedTags.map((tagName) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '★ $tagName',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: primaryColor),
                  ),
                );
              }).toList(),
            ),
          ],

          const SizedBox(height: 18),
          const Text(
            'WEEKLY FOCUS DISTRIBUTION (MINUTES)',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.0),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 120,
            child: RepaintBoundary(
              child: BarChart(
                BarChartData(
                maxY: maxDayMins.toDouble(),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                    getTooltipItem: (group, _, rod, _) {
                      return BarTooltipItem(
                        '${labels[group.x]}: ${rod.toY.toInt()}m',
                        TextStyle(fontWeight: FontWeight.bold, color: primaryColor),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (val, _) => Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(labels[val.toInt()] ?? '', style: const TextStyle(fontSize: 11)),
                      ),
                    ),
                  ),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(7, (idx) {
                  final day = idx + 1;
                  final mins = (_summary.weekdayMinutes[day] ?? 0).toDouble();
                  return BarChartGroupData(
                    x: day,
                    barRods: [
                      BarChartRodData(
                        toY: mins,
                        color: mins > 0 ? primaryColor : Colors.transparent,
                        width: 18,
                        borderRadius: BorderRadius.circular(5),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: maxDayMins.toDouble(),
                          color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                        ),
                      ),
                    ],
                  );
                }),
              ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTagsCabinetCard(bool isDark, Color primaryColor) {
    return CalmCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'ACHIEVEMENT TAG CABINET',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_summary.tagUnlockCounts.length}/${FocusAchievementTag.catalog.length} Discovered',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primaryColor),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: FocusAchievementTag.catalog.map((tag) {
              final count = _summary.tagUnlockCounts[tag.id] ?? 0;
              final isUnlocked = count > 0;
              final tagColor = Color(tag.accentColorHex);

              return Container(
                width: 155,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isUnlocked
                      ? tagColor.withValues(alpha: isDark ? 0.14 : 0.10)
                      : (isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isUnlocked
                        ? tagColor.withValues(alpha: 0.5)
                        : Colors.grey.withValues(alpha: 0.18),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(
                          _iconForTagName(tag.iconName),
                          size: 18,
                          color: isUnlocked ? tagColor : Colors.grey,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isUnlocked
                                ? tagColor.withValues(alpha: 0.22)
                                : Colors.grey.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isUnlocked ? '×$count' : tag.rarity,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: isUnlocked ? tagColor : Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tag.name,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isUnlocked ? null : Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tag.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10, color: Colors.grey, height: 1.3),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentSessionsCard(bool isDark, Color primaryColor) {
    final recent = _allSessions.take(8).toList();

    return CalmCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RECENT FOCUS SESSIONS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0),
          ),
          const SizedBox(height: 10),
          if (recent.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'Complete a Pomodoro or Focus On My Own block to unlock your first Achievement Tag & XP.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            )
          else
            ...recent.map((s) {
              final tag = FocusAchievementTag.byId(s.achievedTagId);
              final tagColor = Color(tag.accentColorHex);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: tagColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(_iconForTagName(tag.iconName), color: tagColor, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.taskTitle,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${s.mode.displayName} • ${s.focusCategory} • ${DateFormat('MMM d, h:mm a').format(s.completedAt)}',
                              style: const TextStyle(fontSize: 10, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${s.focusedMinutes}m',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: primaryColor),
                          ),
                          Text(
                            '★ ${s.achievedTagName}',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: tagColor),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildQuotasAndQuestsCard(bool isDark, Color primaryColor) {
    final dailyGoal = _prefs.dailyFocusQuotaMinutes.clamp(15, 720);
    final weeklyGoal = _prefs.weeklyFocusQuotaMinutes.clamp(60, 4200);
    final dailyFraction = (_summary.today.totalMinutes / dailyGoal).clamp(0.0, 1.0);
    final weeklyFraction = (_summary.thisWeek.totalMinutes / weeklyGoal).clamp(0.0, 1.0);

    final quests = FocusGamificationEngine.computeWeeklyBossQuests(
      sessions: _allSessions,
      weeklyQuotaMinutes: weeklyGoal,
    );

    return CalmCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.track_changes, size: 20, color: primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Focus Quotas & Weekly Boss Quests',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton.icon(
                onPressed: _showQuotaEditorDialog,
                icon: const Icon(Icons.tune, size: 16),
                label: const Text('Edit Quotas', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Daily & Weekly Quotas Progress
          _buildQuotaBar(
            isDark: isDark,
            label: 'Daily Quota',
            currentMinutes: _summary.today.totalMinutes,
            goalMinutes: dailyGoal,
            fraction: dailyFraction,
            accent: primaryColor,
          ),
          const SizedBox(height: 10),
          _buildQuotaBar(
            isDark: isDark,
            label: 'Weekly Quota',
            currentMinutes: _summary.thisWeek.totalMinutes,
            goalMinutes: weeklyGoal,
            fraction: weeklyFraction,
            accent: const Color(0xFFD4A253),
          ),

          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.shield_moon_outlined, size: 16, color: Color(0xFFD4A253)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'WEEKLY BOSS QUESTS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...quests.map((q) {
            final questColor = q.isCompleted ? CalmColors.success : primaryColor;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: q.isCompleted
                      ? const Color(0xFF4CAF7D).withValues(alpha: 0.45)
                      : Colors.transparent,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        q.isCompleted ? Icons.verified : Icons.bolt_rounded,
                        size: 16,
                        color: questColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          q.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        q.isCompleted ? 'CLEARED +${q.rewardXp} XP' : '+${q.rewardXp} XP',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: q.isCompleted ? const Color(0xFF4CAF7D) : const Color(0xFFD4A253),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    q.subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? CalmColors.darkTextMuted : CalmColors.lightTextMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: q.fraction,
                            minHeight: 6,
                            backgroundColor: isDark ? Colors.white10 : Colors.black12,
                            valueColor: AlwaysStoppedAnimation<Color>(questColor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${q.currentProgress}/${q.targetProgress}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildQuotaBar({
    required bool isDark,
    required String label,
    required int currentMinutes,
    required int goalMinutes,
    required double fraction,
    required Color accent,
  }) {
    final pct = (fraction * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$label • $currentMinutes / $goalMinutes min',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              pct >= 100 ? '100% Goal Hit!' : '$pct%',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: pct >= 100 ? const Color(0xFF4CAF7D) : accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 7,
            backgroundColor: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
            valueColor: AlwaysStoppedAnimation<Color>(
              pct >= 100 ? const Color(0xFF4CAF7D) : accent,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showQuotaEditorDialog() async {
    int daily = _prefs.dailyFocusQuotaMinutes;
    int weekly = _prefs.weeklyFocusQuotaMinutes;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Focus Quota Targets'),
            content: SizedBox(
              width: 340,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Daily Target: $daily min (${(daily / 60).toStringAsFixed(1)}h)',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    SizedBox(
                      width: double.infinity,
                      child: Slider(
                        value: daily.toDouble().clamp(30, 360),
                        min: 30,
                        max: 360,
                        divisions: 22,
                        onChanged: (v) => setDialogState(() => daily = (v / 15).round() * 15),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Weekly Target: $weekly min (${(weekly / 60).toStringAsFixed(1)}h)',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    SizedBox(
                      width: double.infinity,
                      child: Slider(
                        value: weekly.toDouble().clamp(120, 2400),
                        min: 120,
                        max: 2400,
                        divisions: 38,
                        onChanged: (v) => setDialogState(() => weekly = (v / 60).round() * 60),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  await _prefs.setFocusQuotas(dailyMinutes: daily, weeklyMinutes: weekly);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('Save Quotas'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showRhymeStudioSheet() async {
    FocusRhymeStyle selectedStyle = _prefs.rhymeStyle;
    bool autoBreak = _prefs.autoStartBreakOnDismiss;
    final customCtrl = TextEditingController(text: _prefs.customFocusRhyme);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rhyme & Persistent Alarm Studio',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Alarms chime & chant on loop until you tap Turn Off.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 14),
                  ...FocusRhymeStyle.values.map((style) {
                    final isSelected = selectedStyle == style;
                    return InkWell(
                      onTap: () => setSheetState(() => selectedStyle = style),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? context.orbitoTheme.palette.primaryTint
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? context.orbitoTheme.palette.primary
                                : Colors.grey.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isSelected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked,
                              size: 18,
                              color: isSelected
                                  ? context.orbitoTheme.palette.primary
                                  : Colors.grey,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(style.label,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700, fontSize: 13)),
                                  Text(style.subtitle,
                                      style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  if (selectedStyle == FocusRhymeStyle.custom) ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: customCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Custom Completion Rhyme / Mantra',
                        hintText: 'e.g., Bell rings clear, deep work done — rise and claim what you have won!',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-Start Break on Dismiss',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    subtitle: const Text(
                      'Automatically enter Pomodoro break countdown when tapping alarm off',
                      style: TextStyle(fontSize: 11),
                    ),
                    value: autoBreak,
                    onChanged: (v) => setSheetState(() => autoBreak = v),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await _prefs.setRhymeConfiguration(
                              style: selectedStyle,
                              customRhyme: customCtrl.text.trim(),
                              autoStartBreak: autoBreak,
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            await _controller.triggerTestRhymeAlarm();
                          },
                          icon: const Icon(Icons.notifications_active_outlined, size: 18),
                          label: const Text('Test Alarm'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            await _prefs.setRhymeConfiguration(
                              style: selectedStyle,
                              customRhyme: customCtrl.text.trim(),
                              autoStartBreak: autoBreak,
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Save Style'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    customCtrl.dispose();
  }
}

class _ModeTabButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? OrbitoThemePalettes.activePreset.dark.primaryTint
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? OrbitoThemePalettes.activePreset.dark.primary
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected
                  ? OrbitoThemePalettes.activePreset.dark.primary
                  : Colors.grey,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? Colors.white : Colors.grey[400],
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.grey, fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PassportStatPill extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;

  const _PassportStatPill({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color primaryColor;
  final VoidCallback onTap;

  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.primaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? primaryColor.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? primaryColor : Colors.grey.withValues(alpha: 0.25),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: selected ? primaryColor : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }
}
