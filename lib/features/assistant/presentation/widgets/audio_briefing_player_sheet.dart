import 'package:flutter/material.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/core/services/jarvis_voice_service.dart';
import 'package:orbito/features/assistant/domain/services/voice_briefing_generator.dart';

class AudioBriefingPlayerSheet extends StatefulWidget {
  final VoiceBriefingScript script;
  final VoidCallback? onComplete;

  const AudioBriefingPlayerSheet({
    super.key,
    required this.script,
    this.onComplete,
  });

  @override
  State<AudioBriefingPlayerSheet> createState() => _AudioBriefingPlayerSheetState();
}

class _AudioBriefingPlayerSheetState extends State<AudioBriefingPlayerSheet> with SingleTickerProviderStateMixin {
  late AnimationController _waveController;
  bool _isPlaying = true;
  double _currentSeconds = 0;
  double _playbackSpeed = 1.0;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    JarvisVoiceService().init().then((_) {
      if (_isPlaying && mounted) {
        JarvisVoiceService().speak(widget.script.fullSpeechText);
      }
    });

    JarvisVoiceService().onDoneSpeaking = () {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _waveController.stop();
        });
      }
    };
  }

  @override
  void dispose() {
    JarvisVoiceService().stop();
    JarvisVoiceService().onDoneSpeaking = null;
    _waveController.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    setState(() {
      _isPlaying = !_isPlaying;
      if (_isPlaying) {
        _waveController.repeat(reverse: true);
        JarvisVoiceService().speak(widget.script.fullSpeechText);
      } else {
        _waveController.stop();
        JarvisVoiceService().stop();
      }
    });
  }

  void _cycleSpeed() {
    setState(() {
      if (_playbackSpeed == 1.0) {
        _playbackSpeed = 1.25;
      } else if (_playbackSpeed == 1.25) {
        _playbackSpeed = 1.5;
      } else {
        _playbackSpeed = 1.0;
      }
    });
    JarvisVoiceService().setSpeechRate(0.5 * _playbackSpeed);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final totalSec = widget.script.estimatedSeconds.toDouble();

    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.script.formattedDate.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.script.title,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: -0.3),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Calm Luxury Waveform Animation
          Container(
            height: 72,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: isDark ? CalmColors.darkSurfaceInset : CalmColors.lightSurfaceInset,
              borderRadius: BorderRadius.circular(16),
            ),
            child: AnimatedBuilder(
              animation: _waveController,
              builder: (context, _) {
                final v = _waveController.value;
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(24, (index) {
                    final factor = (index % 4 == 0)
                        ? (0.4 + v * 0.5)
                        : ((index % 2 == 0) ? (0.2 + (1 - v) * 0.6) : (0.5 + v * 0.4));
                    final height = _isPlaying ? (50 * factor) : 8.0;

                    return Container(
                      width: 4,
                      height: height,
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                );
              },
            ),
          ),
          const SizedBox(height: 20),

          // Player Controls (Speed, Rewind, Play/Pause, Forward, Done)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: _cycleSpeed,
                child: Text('${_playbackSpeed}x', style: TextStyle(fontWeight: FontWeight.bold, color: primaryColor)),
              ),
              const SizedBox(width: 16),
              IconButton(
                icon: const Icon(Icons.replay_10),
                iconSize: 28,
                onPressed: () {
                  setState(() => _currentSeconds = (_currentSeconds - 10).clamp(0, totalSec));
                },
              ),
              const SizedBox(width: 12),
              InkWell(
                onTap: _togglePlayPause,
                customBorder: const CircleBorder(),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: primaryColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isPlaying ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                icon: const Icon(Icons.forward_10),
                iconSize: 28,
                onPressed: () {
                  setState(() => _currentSeconds = (_currentSeconds + 10).clamp(0, totalSec));
                },
              ),
              const SizedBox(width: 16),
              const SizedBox(width: 40),
            ],
          ),
          const SizedBox(height: 16),

          // Key Highlights
          const Text(
            'KEY EXECUTIVE ANCHORS',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.1, color: Colors.grey),
          ),
          const SizedBox(height: 8),

          ...widget.script.bulletPoints.map((bullet) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, size: 14, color: primaryColor),
                  const SizedBox(width: 8),
                  Expanded(child: Text(bullet, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500))),
                ],
              ),
            );
          }),

          const Spacer(),

          // Spoken Transcript preview
          Text(
            widget.script.fullSpeechText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey),
          ),
          const SizedBox(height: 12),

          if (widget.onComplete != null)
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.pop(context);
                  widget.onComplete!();
                },
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: primaryColor),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Mark Routine Completed'),
              ),
            ),
        ],
      ),
    );
  }
}
