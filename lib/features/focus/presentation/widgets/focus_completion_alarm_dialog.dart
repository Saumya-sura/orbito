import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/focus_alarm_service.dart';
import 'package:orbito/core/services/focus_session_controller.dart';
import 'package:orbito/core/services/global_undo_service.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';
import 'focus_note_scratchpad_sheet.dart';

/// Persistent App-Wide Host that renders:
/// 1) Floating Mini Focus Pill whenever a Focus session runs while browsing other tabs
/// 2) Relentless Fullscreen Alarm Overlay when Focus ends — DOES NOT CLOSE until user taps off!
class FocusAlarmHostOverlay extends StatefulWidget {
  final Widget child;
  final String currentLocation;

  const FocusAlarmHostOverlay({
    super.key,
    required this.child,
    required this.currentLocation,
  });

  @override
  State<FocusAlarmHostOverlay> createState() => _FocusAlarmHostOverlayState();
}

class _FocusAlarmHostOverlayState extends State<FocusAlarmHostOverlay>
    with SingleTickerProviderStateMixin {
  final FocusAlarmService _alarm = FocusAlarmService();
  final FocusSessionController _controller = FocusSessionController();
  late AnimationController _pulseController;
  String _selectedQuality = 'locked_in';
  final TextEditingController _debriefController = TextEditingController();
  Offset? _tickerPos;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _controller.addListener(_onControllerChanged);
    _alarm.isRingingNotifier.addListener(_onAlarmStateChanged);
    if (_alarm.isRinging) {
      _pulseController.repeat(reverse: true);
    }
  }

  void _onAlarmStateChanged() {
    if (!mounted) return;
    if (_alarm.isRinging) {
      _pulseController.repeat(reverse: true);
    } else {
      _pulseController.stop();
    }
    setState(() {});
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _alarm.isRingingNotifier.removeListener(_onAlarmStateChanged);
    _controller.removeListener(_onControllerChanged);
    _pulseController.dispose();
    _debriefController.dispose();
    super.dispose();
  }

  String _fmt(int secs) {
    final h = secs ~/ 3600;
    final m = ((secs % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    if (h > 0) return '$h:$m:$s';
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final snap = _controller.snapshot;
    final showMiniBar = snap.hasActiveSession && !widget.currentLocation.startsWith('/focus');

    return Stack(
      children: [
        widget.child,

        // Draggable Floating Focus Ticker Pill when browsing other tabs
        if (showMiniBar)
          LayoutBuilder(
            builder: (ctx, box) {
              final maxX = (box.maxWidth - 210).clamp(12.0, 2000.0);
              final maxY = (box.maxHeight - 64).clamp(12.0, 2000.0);
              final pos = _tickerPos ?? Offset(maxX - 4, (maxY - 76).clamp(12.0, maxY));
              final left = pos.dx.clamp(12.0, maxX);
              final top = pos.dy.clamp(12.0, maxY);

              return Stack(
                children: [
                  Positioned(
                    left: left,
                    top: top,
                    child: GestureDetector(
                      onPanUpdate: (details) {
                        setState(() {
                          _tickerPos = Offset(
                            (left + details.delta.dx).clamp(12.0, maxX),
                            (top + details.delta.dy).clamp(12.0, maxY),
                          );
                        });
                      },
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => context.go('/focus'),
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 225),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: OrbitoThemePalettes.activePreset.dark.surface.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: OrbitoThemePalettes.activePreset.dark.primary.withValues(alpha: 0.65),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.drag_indicator_rounded, size: 14, color: Colors.white54),
                                const SizedBox(width: 4),
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: snap.isRunning
                                        ? OrbitoThemePalettes.activePreset.dark.primary
                                        : Colors.amber,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  _fmt(snap.displaySeconds),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    snap.taskTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                InkWell(
                                  onTap: () {
                                    if (snap.isRunning) {
                                      _controller.pause();
                                    } else {
                                      _controller.resume();
                                    }
                                  },
                                  child: Icon(
                                    snap.isRunning ? Icons.pause_circle : Icons.play_circle,
                                    size: 18,
                                    color: OrbitoThemePalettes.activePreset.dark.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

        // Global Floating Undo Bar (bottom center overlay)
        AnimatedBuilder(
          animation: GlobalUndoService(),
          builder: (ctx, _) {
            final entry = GlobalUndoService().activeToastEntry;
            if (entry == null) return const SizedBox.shrink();
            return Positioned(
              left: 16,
              right: 16,
              bottom: 18,
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Material(
                      elevation: 6,
                      borderRadius: BorderRadius.circular(14),
                      color: OrbitoThemePalettes.activePreset.dark.surface,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(
                          children: [
                            Icon(Icons.history_rounded, size: 17, color: OrbitoThemePalettes.activePreset.dark.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                entry.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                            ),
                            TextButton(
                              onPressed: () => GlobalUndoService().undoLatest(),
                              child: Text(
                                'UNDO',
                                style: TextStyle(color: OrbitoThemePalettes.activePreset.dark.primary, fontWeight: FontWeight.w800),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 15, color: Colors.white54),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                              onPressed: () => GlobalUndoService().dismissToast(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),

        // Persistent Non-Dismissible Alarm Overlay when Focus completes
        ValueListenableBuilder<bool>(
          valueListenable: _alarm.isRingingNotifier,
          builder: (context, isRinging, _) {
            if (!isRinging) return const SizedBox.shrink();

            final session = _alarm.ringingSessionNotifier.value;
            final rhyme = _alarm.activeRhymeNotifier.value;
            final hasBreak = _alarm.hasPendingBreakNotifier.value;
            final tag = session != null
                ? FocusAchievementTag.byId(session.achievedTagId)
                : FocusAchievementTag.catalog.first;
            final tagColor = Color(tag.accentColorHex);

            return Positioned.fill(
              child: PopScope(
                canPop: false,
                child: Material(
                  color: const Color(0xF50B0E0C),
                  child: SafeArea(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: AnimatedBuilder(
                            animation: _pulseController,
                            builder: (context, child) {
                              final p = _pulseController.value;
                              return Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF141916),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: tagColor.withValues(alpha: 0.45 + (p * 0.45)),
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: tagColor.withValues(alpha: 0.16 + (p * 0.18)),
                                      blurRadius: 36,
                                      spreadRadius: 4,
                                    ),
                                  ],
                                ),
                                child: child,
                              );
                            },
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Pulsing Notification Bell Badge
                                Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: tagColor.withValues(alpha: 0.18),
                                    border: Border.all(color: tagColor, width: 2),
                                  ),
                                  child: Icon(
                                    Icons.notifications_active,
                                    color: tagColor,
                                    size: 36,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'FOCUS ALARM // RHYME ACTIVE',
                                  style: TextStyle(
                                    color: Color(0xFFD4A253),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  session?.isCompleted == false
                                      ? 'Break Completed!'
                                      : 'Focus Complete!',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (session != null && session.isCompleted) ...[
                                  const SizedBox(height: 14),
                                  // Unlocked Achievement Tag Seal
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: tagColor.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: tagColor.withValues(alpha: 0.55)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.workspace_premium, color: tagColor, size: 22),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'TAG ACHIEVED • ${tag.rarity.toUpperCase()}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: tagColor,
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: 1.0,
                                                ),
                                              ),
                                              Text(
                                                '${session.achievedTagName} (+${session.xpEarned} XP)',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    '${session.focusedMinutes} min • ${session.mode.displayName} • ${session.focusCategory}',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.7),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                // Displayed Notification Rhyme Verse
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: Text(
                                    '"$rhyme"',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFFE0EBE4),
                                      fontSize: 13,
                                      fontStyle: FontStyle.italic,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Chime & rhyme keep repeating until you tap off.',
                                  style: TextStyle(
                                    color: Colors.amber.withValues(alpha: 0.85),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (session != null && session.isCompleted) ...[
                                  const SizedBox(height: 14),
                                  Text(
                                    'HOW WAS YOUR FOCUS FLOW?',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.6),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      for (final q in const [
                                        (id: 'locked_in', label: '🔥 Locked In'),
                                        (id: 'steady', label: '⚖️ Steady'),
                                        (id: 'distracted', label: '⚡ Distracted'),
                                      ])
                                        ChoiceChip(
                                          label: Text(
                                            q.label,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: _selectedQuality == q.id
                                                  ? const Color(0xFF0C100D)
                                                  : Colors.white70,
                                            ),
                                          ),
                                          selected: _selectedQuality == q.id,
                                          selectedColor: tagColor,
                                          backgroundColor: const Color(0xFF1D2420),
                                          side: BorderSide(
                                            color: _selectedQuality == q.id
                                                ? tagColor
                                                : Colors.white12,
                                          ),
                                          onSelected: (_) {
                                            setState(() => _selectedQuality = q.id);
                                          },
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _debriefController,
                                    style: const TextStyle(color: Colors.white, fontSize: 12.5),
                                    decoration: InputDecoration(
                                      hintText: 'Quick debrief: what moved forward? (saves to note)',
                                      hintStyle: const TextStyle(color: Colors.white38, fontSize: 11.5),
                                      prefixIcon: Icon(Icons.edit_note_rounded, color: OrbitoThemePalettes.activePreset.dark.primary, size: 18),
                                      filled: true,
                                      fillColor: OrbitoThemePalettes.activePreset.dark.surfaceInset,
                                      isDense: true,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(color: Colors.white12),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                // Primary Explicit Dismiss Action
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () async {
                                      final debriefText = _debriefController.text.trim();
                                      await _alarm.dismissAlarm();
                                      if (hasBreak &&
                                          AppPreferencesController().autoStartBreakOnDismiss) {
                                        _controller.startRestBreak();
                                      }
                                      if (session != null && session.isCompleted) {
                                        await _controller.recordFocusQuality(
                                          session,
                                          _selectedQuality,
                                        );
                                        if (debriefText.isNotEmpty) {
                                          await FocusNoteDebriefHelper.appendEntryToNote(
                                            noteId: _controller.lastCompletedNoteId,
                                            entryText: debriefText,
                                            sessionTitle: session.taskTitle,
                                            focusedMinutes: session.focusedMinutes,
                                          );
                                          _debriefController.clear();
                                        }
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: tagColor,
                                      foregroundColor: const Color(0xFF0C100D),
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      elevation: 6,
                                    ),
                                    icon: const Icon(Icons.notifications_off, size: 20),
                                    label: Text(
                                      hasBreak && AppPreferencesController().autoStartBreakOnDismiss
                                          ? 'TURN OFF & START BREAK'
                                          : 'TAP TO TURN OFF ALARM',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                ),
                                if (hasBreak) ...[
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: () async {
                                        if (session != null && session.isCompleted) {
                                          await _controller.recordFocusQuality(
                                            session,
                                            _selectedQuality,
                                          );
                                        }
                                        await _alarm.dismissAlarm();
                                        _controller.startRestBreak();
                                      },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: OrbitoThemePalettes.activePreset.dark.primary,
                                        side: BorderSide(color: OrbitoThemePalettes.activePreset.dark.primary),
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                      ),
                                      icon: const Icon(Icons.coffee_outlined, size: 18),
                                      label: const Text('Turn Off & Start Rest Break'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
