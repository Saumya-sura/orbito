import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:orbito/core/services/app_preferences_controller.dart';
import 'package:orbito/core/services/focus_alarm_service.dart';
import 'package:orbito/core/services/focus_session_controller.dart';
import 'package:orbito/features/focus/domain/models/focus_session.dart';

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

        // Live Floating Focus Bar when user browses Home/Notes/Planner during an active session
        if (showMiniBar)
          Positioned(
            right: 16,
            bottom: 84,
            child: SafeArea(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => context.go('/focus'),
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1311),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: const Color(0xFF8EAA97).withValues(alpha: 0.65),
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
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: snap.isRunning
                                ? const Color(0xFF8EAA97)
                                : Colors.amber,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${_fmt(snap.displaySeconds)} • ${snap.focusCategory}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          constraints: const BoxConstraints(),
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          color: const Color(0xFF8EAA97),
                          icon: Icon(snap.isRunning ? Icons.pause_circle : Icons.play_circle),
                          onPressed: () {
                            if (snap.isRunning) {
                              _controller.pause();
                            } else {
                              _controller.resume();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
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
                                ],
                                const SizedBox(height: 18),
                                // Primary Explicit Dismiss Action
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () async {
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
                                        foregroundColor: const Color(0xFF8EAA97),
                                        side: const BorderSide(color: Color(0xFF8EAA97)),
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
