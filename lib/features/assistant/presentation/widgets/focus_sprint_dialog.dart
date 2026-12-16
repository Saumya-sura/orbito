import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:orbito/core/di/service_locator.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/core/services/focus_alarm_service.dart';
import 'package:orbito/core/services/home_widget_service.dart';
import 'package:orbito/features/focus/data/repositories/focus_repository.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'package:orbito/features/focus/domain/services/focus_gamification_engine.dart';

class FocusSprintDialog extends StatefulWidget {
  final String taskTitle;
  final int sprintMinutes;

  const FocusSprintDialog({
    super.key,
    required this.taskTitle,
    this.sprintMinutes = 45,
  });

  @override
  State<FocusSprintDialog> createState() => _FocusSprintDialogState();
}

class _FocusSprintDialogState extends State<FocusSprintDialog>
    with SingleTickerProviderStateMixin {
  late int _remainingSeconds;
  late AnimationController _pulseController;
  late DateTime _startedAt;
  Timer? _timer;
  bool _isRunning = true;
  bool _hasCompleted = false;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    _remainingSeconds = widget.sprintMinutes * 60;
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    FocusAlarmService().warmUpAudio();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        _timer?.cancel();
        setState(() => _isRunning = false);
        _concludeSprint(triggerAlarm: true);
      }
    });
  }

  Future<void> _concludeSprint({required bool triggerAlarm}) async {
    if (_hasCompleted) return;
    _hasCompleted = true;
    _timer?.cancel();

    final now = DateTime.now();
    final elapsedSecs =
        ((widget.sprintMinutes * 60) - _remainingSeconds).clamp(30, 86400);

    int priorToday = 0;
    FocusRepository? repo;
    if (sl.isRegistered<FocusRepository>()) {
      repo = sl<FocusRepository>();
      priorToday = repo.getTodaySessionCount(referenceTime: now);
    }

    final eval = FocusGamificationEngine.evaluateSession(
      mode: FocusMode.customOwn,
      durationSeconds: elapsedSecs,
      pomodoroRounds: 1,
      completedAt: now,
      priorSessionsToday: priorToday,
    );

    final session = FocusSession(
      id: const Uuid().v4(),
      mode: FocusMode.customOwn,
      subMode: FocusSubMode.customCountdown,
      focusCategory: 'Deep Work',
      taskTitle: widget.taskTitle,
      plannedDurationSeconds: widget.sprintMinutes * 60,
      actualDurationSeconds: elapsedSecs,
      achievedTagId: eval.primaryTag.id,
      achievedTagName: eval.primaryTag.name,
      xpEarned: eval.xpEarned,
      sessionDate: DateFormat('yyyy-MM-dd').format(now),
      startedAt: _startedAt,
      completedAt: now,
      isCompleted: true,
    );

    if (repo != null) {
      await repo.saveSession(session);
      await HomeWidgetService.syncAllWidgets();
    }

    if (mounted) {
      Navigator.pop(context);
      if (triggerAlarm) {
        await FocusAlarmService().triggerPersistentCompletionAlarm(
          session: session,
          rhyme: eval.completionRhyme,
          hasPendingBreak: false,
          enableAudioLoop: true,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Focus Sprint concluded! Tag "${session.achievedTagName}" (+${session.xpEarned} XP) earned.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _togglePause() {
    setState(() {
      _isRunning = !_isRunning;
      if (_isRunning) {
        _startTimer();
        _pulseController.repeat(reverse: true);
      } else {
        _timer?.cancel();
        _pulseController.stop();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  String _formatTime(int totalSecs) {
    final m = (totalSecs ~/ 60).toString().padLeft(2, '0');
    final s = (totalSecs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.orbitoTheme.palette;
    final darkSurface = OrbitoThemePalettes.activePreset.dark;
    final accent = darkSurface.primary;
    final secondaryAccent = darkSurface.secondary;

    final progress = 1.0 - (_remainingSeconds / (widget.sprintMinutes * 60));

    return Scaffold(
      backgroundColor: darkSurface.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.amber,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Colors.amber, blurRadius: 6),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'FOCUS PROTOCOL // ZERO DISTRACTION',
                        style: TextStyle(
                          color: Colors.amber,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white70,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Spacer(),
              Center(
                child: AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, _) {
                    final pulse = _isRunning ? _pulseController.value : 0.0;
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 220 + (pulse * 12),
                          height: 220 + (pulse * 12),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: accent.withValues(
                                alpha: 0.15 + (pulse * 0.15),
                              ),
                              width: 1.5,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 200,
                          height: 200,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 4,
                            backgroundColor: Colors.white10,
                            valueColor: AlwaysStoppedAnimation<Color>(accent),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatTime(_remainingSeconds),
                              style: TextStyle(
                                color: darkSurface.textMain,
                                fontSize: 48,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                                letterSpacing: -1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _isRunning ? 'DEEP WORK ACTIVE' : 'PAUSED',
                              style: TextStyle(
                                color: accent.withValues(alpha: 0.9),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 36),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: darkSurface.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: secondaryAccent.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ACTIVE FOCUS TARGET',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.taskTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    onPressed: _togglePause,
                    icon: Icon(
                      _isRunning ? Icons.pause : Icons.play_arrow,
                      size: 18,
                    ),
                    label: Text(
                      _isRunning ? 'Pause Protocol' : 'Resume Protocol',
                    ),
                  ),
                  const SizedBox(width: 14),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: p.primary,
                      foregroundColor: p.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => _concludeSprint(triggerAlarm: true),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Complete Sprint'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
