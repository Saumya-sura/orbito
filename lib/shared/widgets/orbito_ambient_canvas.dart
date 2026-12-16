import 'package:flutter/material.dart';
import '../../core/theme/color_palette.dart';

class _AmbientCanvasScope extends InheritedWidget {
  const _AmbientCanvasScope({required super.child});

  @override
  bool updateShouldNotify(covariant _AmbientCanvasScope oldWidget) => false;
}

extension OrbitoAmbientScaffoldExt on BuildContext {
  /// Returns `Colors.transparent` when wrapped inside [OrbitoAmbientCanvas], otherwise `null`
  /// so standalone test/dialog Scaffolds still render their opaque theme background cleanly.
  Color? get orbitoScaffoldBg {
    return dependOnInheritedWidgetOfExactType<_AmbientCanvasScope>() != null
        ? Colors.transparent
        : null;
  }
}

/// Paints a soft, non-intrusive ambient aurora gradient mesh matching the active visual theme.
class OrbitoAmbientCanvas extends StatelessWidget {
  final Widget child;

  const OrbitoAmbientCanvas({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final spec = context.orbitoTheme;
    final p = spec.palette;

    return _AmbientCanvasScope(
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(color: p.bg),
            ),
          ),
          Positioned(
            top: -120,
            right: -90,
            child: IgnorePointer(
              child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      p.glowStart.withValues(alpha: spec.isDark ? 0.24 : 0.16),
                      p.glowStart.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            left: -100,
            child: IgnorePointer(
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      p.glowEnd.withValues(alpha: spec.isDark ? 0.18 : 0.12),
                      p.glowEnd.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}
