import 'package:flutter/material.dart';
import 'package:orbito/core/services/focus_session_controller.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'focus_note_scratchpad_sheet.dart';
import 'focus_reactor_dial.dart';
import 'focus_soundscape_strip.dart';

/// Immersive obsidian Zen Fullscreen & Landscape Desk StandBy Clock overlay.
class FocusZenOverlay extends StatelessWidget {
  const FocusZenOverlay({super.key});

  String _formatClock(int totalSecs) {
    final h = totalSecs ~/ 3600;
    final m = ((totalSecs % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSecs % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final controller = FocusSessionController();

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snap = controller.snapshot;
        final size = MediaQuery.sizeOf(context);
        final isLandscapeDesk = size.width > size.height && size.height < 540;
        final isCountdown =
            snap.subMode != FocusSubMode.openFlowStopwatch || snap.isBreakPhase;
        final darkPalette = OrbitoThemePalettes.activePreset.dark;
        final accentColor = snap.isBreakPhase
            ? darkPalette.secondary
            : (snap.subMode == FocusSubMode.openFlowStopwatch
                ? const Color(0xFF7CA5B8)
                : darkPalette.primary);
        final phaseLabel = snap.isBreakPhase
            ? 'REST BREAK'
            : (snap.mode == FocusMode.pomodoro
                ? 'ROUND ${snap.currentRound}/${snap.totalRounds}'
                : (snap.subMode == FocusSubMode.openFlowStopwatch
                    ? 'OPEN FLOW'
                    : 'SOLO FOCUS'));

        return Scaffold(
          backgroundColor: darkPalette.bg,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: isLandscapeDesk
                  ? _buildDeskStandByLayout(
                      context,
                      controller,
                      snap,
                      accentColor,
                      phaseLabel,
                      isCountdown,
                    )
                  : _buildPortraitZenLayout(
                      context,
                      controller,
                      snap,
                      accentColor,
                      phaseLabel,
                      isCountdown,
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPortraitZenLayout(
    BuildContext context,
    FocusSessionController controller,
    FocusTimerSnapshot snap,
    Color accentColor,
    String phaseLabel,
    bool isCountdown,
  ) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  'ZEN SANCTUARY • $phaseLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.fullscreen_exit, color: Colors.white70),
              tooltip: 'Exit Zen Mode',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const Spacer(),
        FocusReactorDial(
          progress: snap.hasActiveSession ? snap.progress : 0.0,
          formattedTime: _formatClock(snap.displaySeconds),
          phaseLabel: phaseLabel,
          subLabel: snap.taskTitle,
          isRunning: snap.hasActiveSession && snap.isRunning,
          isBreak: snap.isBreakPhase,
          isOpenFlow: snap.subMode == FocusSubMode.openFlowStopwatch,
          accentColor: accentColor,
          size: 286,
        ),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: FocusSoundscapeStrip(accentColor: accentColor),
        ),
        const Spacer(),
        if (snap.hasActiveSession)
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
                    controller.pause();
                  } else {
                    controller.resume();
                  }
                },
                icon: Icon(snap.isRunning ? Icons.pause : Icons.play_arrow, size: 18),
                label: Text(snap.isRunning ? 'Pause' : 'Resume'),
              ),
              if (isCountdown)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accentColor,
                    side: BorderSide(color: accentColor.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  onPressed: () => controller.extendSessionMinutes(5),
                  child: const Text('+5m'),
                ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFD0DDD3),
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                onPressed: () => FocusNoteScratchpadSheet.show(context),
                icon: const Icon(Icons.edit_note_rounded, size: 17),
                label: const Text('Note'),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: const Color(0xFF0C100D),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
                onPressed: () async {
                  if (snap.isBreakPhase) {
                    controller.startNextPomodoroRound();
                  } else {
                    await controller.completeSessionNow(triggerAlarm: true);
                    if (context.mounted) Navigator.of(context).pop();
                  }
                },
                icon: Icon(
                  snap.isBreakPhase ? Icons.skip_next : Icons.workspace_premium,
                  size: 18,
                ),
                label: Text(snap.isBreakPhase ? 'Next Round' : 'Complete'),
              ),
            ],
          ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildDeskStandByLayout(
    BuildContext context,
    FocusSessionController controller,
    FocusTimerSnapshot snap,
    Color accentColor,
    String phaseLabel,
    bool isCountdown,
  ) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'DESK STANDBY • $phaseLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.fullscreen_exit, color: Colors.white70),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                _formatClock(snap.displaySeconds),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 82,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -2.0,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: snap.hasActiveSession ? snap.progress : 0.0,
                  minHeight: 7,
                  backgroundColor: Colors.white12,
                  valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                snap.taskTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          flex: 2,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FocusSoundscapeStrip(accentColor: accentColor),
              const SizedBox(height: 14),
              if (snap.hasActiveSession)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: const Color(0xFF0C100D),
                      ),
                      onPressed: () =>
                          snap.isRunning ? controller.pause() : controller.resume(),
                      icon: Icon(snap.isRunning ? Icons.pause : Icons.play_arrow),
                      label: Text(snap.isRunning ? 'Pause' : 'Resume'),
                    ),
                    if (isCountdown)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: accentColor,
                          side: BorderSide(color: accentColor),
                        ),
                        onPressed: () => controller.extendSessionMinutes(5),
                        child: const Text('+5m'),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
