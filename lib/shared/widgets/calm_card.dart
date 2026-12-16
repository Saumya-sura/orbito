import 'package:flutter/material.dart';
import '../../core/theme/color_palette.dart';

/// Signature modern card surface adapting to the active Orbito visual preset
/// (frosted spatial glass, luminous hairline rims, and subtle ambient depth).
class CalmCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final double? borderRadius;
  final bool elevatedGlow;

  const CalmCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius,
    this.elevatedGlow = false,
  });

  @override
  Widget build(BuildContext context) {
    final spec = context.orbitoTheme;
    final p = spec.palette;
    final radius = borderRadius ?? p.cardRadius;
    final bg = backgroundColor ?? (p.usesGlass ? p.glassSurface : p.surface);
    final border = borderColor ??
        (elevatedGlow ? p.primary.withValues(alpha: spec.isDark ? 0.42 : 0.35) : p.border);

    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: border,
          width: elevatedGlow ? 1.2 : 1.0,
        ),
        gradient: elevatedGlow
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(p.glowStart, bg),
                  Color.alphaBlend(p.glowEnd, bg),
                ],
              )
            : (p.usesGlass && backgroundColor == null
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.alphaBlend(
                        p.specularRim.withValues(alpha: spec.isDark ? 0.08 : 0.35),
                        bg,
                      ),
                      bg,
                    ],
                  )
                : null),
        boxShadow: [
          BoxShadow(
            color: spec.isDark
                ? (elevatedGlow
                    ? p.primary.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.32))
                : p.primary.withValues(alpha: elevatedGlow ? 0.10 : 0.045),
            blurRadius: elevatedGlow ? 22 : 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: card,
        ),
      );
    }

    return card;
  }
}
