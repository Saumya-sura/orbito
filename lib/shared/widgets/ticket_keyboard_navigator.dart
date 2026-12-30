import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../core/theme/color_palette.dart';
import '../models/common_enums.dart';
import 'day_part_badge.dart';

/// Intercepts single-key desktop productivity shortcuts (`J` / `K` / `Space` / `M` / `F`)
/// only when [enabled], this route is topmost, no modifier keys are pressed, and focus is
/// NOT inside an [EditableText].
class TicketKeyboardShortcutsScope extends StatefulWidget {
  final Widget child;
  final bool enabled;
  final bool Function()? isEnabled;
  final void Function(int delta) onStepSelection;
  final void Function(int delta)? onReorderSelected;
  final VoidCallback onToggleSelected;
  final VoidCallback onMoveSelected;
  final VoidCallback onFocusSelected;

  const TicketKeyboardShortcutsScope({
    super.key,
    required this.child,
    this.enabled = true,
    this.isEnabled,
    required this.onStepSelection,
    this.onReorderSelected,
    required this.onToggleSelected,
    required this.onMoveSelected,
    required this.onFocusSelected,
  });

  /// Returns the adjacent item ID (`delta = +1` for `J`, `-1` for `K`) from [items].
  static String? stepSelectionId<T>({
    required List<T> items,
    required String Function(T item) idOf,
    required String? currentId,
    required int delta,
  }) {
    if (items.isEmpty) return null;
    if (currentId == null) {
      return idOf(delta >= 0 ? items.first : items.last);
    }
    final idx = items.indexWhere((item) => idOf(item) == currentId);
    if (idx < 0) {
      return idOf(delta >= 0 ? items.first : items.last);
    }
    final nextIdx = (idx + delta).clamp(0, items.length - 1);
    return idOf(items[nextIdx]);
  }

  /// Resolves the currently selected item matching [currentId], or `null` if absent.
  static T? findSelectedItem<T>({
    required List<T> items,
    required String Function(T item) idOf,
    required String? currentId,
  }) {
    if (currentId == null || items.isEmpty) return null;
    for (final item in items) {
      if (idOf(item) == currentId) return item;
    }
    return null;
  }

  @override
  State<TicketKeyboardShortcutsScope> createState() =>
      _TicketKeyboardShortcutsScopeState();
}

class _TicketKeyboardShortcutsScopeState
    extends State<TicketKeyboardShortcutsScope> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    super.dispose();
  }

  bool _isTypingInTextField() {
    final primary = FocusManager.instance.primaryFocus;
    final ctx = primary?.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool _handleKey(KeyEvent event) {
    if (!mounted ||
        !widget.enabled ||
        !(widget.isEnabled?.call() ?? true) ||
        event is! KeyDownEvent) {
      return false;
    }

    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final hw = HardwareKeyboard.instance;
    if (hw.isControlPressed || hw.isMetaPressed || hw.isAltPressed) {
      return false;
    }
    if (_isTypingInTextField()) return false;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.keyJ) {
      if (hw.isShiftPressed && widget.onReorderSelected != null) {
        widget.onReorderSelected!(1);
      } else {
        widget.onStepSelection(1);
      }
      return true;
    }
    if (key == LogicalKeyboardKey.keyK) {
      if (hw.isShiftPressed && widget.onReorderSelected != null) {
        widget.onReorderSelected!(-1);
      } else {
        widget.onStepSelection(-1);
      }
      return true;
    }
    if (key == LogicalKeyboardKey.space) {
      widget.onToggleSelected();
      return true;
    }
    if (key == LogicalKeyboardKey.keyM) {
      widget.onMoveSelected();
      return true;
    }
    if (key == LogicalKeyboardKey.keyF) {
      widget.onFocusSelected();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Keeps a selected ticket card scrolled into view inside its nearest [Scrollable]
/// only when [isSelected] transitions to `true` and it lies outside the viewport.
class SelectableTicketScrollAnchor extends StatefulWidget {
  final bool isSelected;
  final Widget child;

  const SelectableTicketScrollAnchor({
    super.key,
    required this.isSelected,
    required this.child,
  });

  @override
  State<SelectableTicketScrollAnchor> createState() =>
      _SelectableTicketScrollAnchorState();
}

class _SelectableTicketScrollAnchorState
    extends State<SelectableTicketScrollAnchor> {
  @override
  void didUpdateWidget(covariant SelectableTicketScrollAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          final ro = context.findRenderObject();
          final scrollable = Scrollable.maybeOf(context);
          if (ro == null || scrollable == null) return;
          final viewport = RenderAbstractViewport.of(ro);
          final topOffset = viewport.getOffsetToReveal(ro, 0.0).offset;
          final bottomOffset = viewport.getOffsetToReveal(ro, 1.0).offset;
          final pos = scrollable.position;
          double? targetOffset;
          if (pos.pixels < bottomOffset) {
            targetOffset = bottomOffset;
          } else if (pos.pixels > topOffset) {
            targetOffset = topOffset;
          }
          if (targetOffset != null) {
            pos.animateTo(
              targetOffset.clamp(pos.minScrollExtent, pos.maxScrollExtent),
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
            );
          }
        } catch (_) {}
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Compact desktop hotkey cheat-bar showing `J/K • Shift+J/K • Space • M • F` and active ticket title.
class TicketKeyboardHintBar extends StatelessWidget {
  final String? selectedTitle;
  final Color primaryColor;

  const TicketKeyboardHintBar({
    super.key,
    required this.selectedTitle,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: primaryColor.withValues(alpha: isDark ? 0.09 : 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: primaryColor.withValues(alpha: 0.2)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text(
            'J / K Select  •  Shift+J/K Order  •  Space Done  •  M Move  •  F Focus',
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Colors.grey),
          ),
          if (selectedTitle != null && selectedTitle!.trim().isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Active: $selectedTitle',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: primaryColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Quick bucket picker opened by `M`, supporting keys `1`–`5` or tap.
Future<DayPart?> showDayPartQuickMoveDialog(
  BuildContext context, {
  required String itemTitle,
  required DayPart currentPart,
}) {
  return showDialog<DayPart>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
      return CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          for (int i = 0; i < DayPart.ordered.length; i++)
            SingleActivator(
              LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + i),
            ): () => Navigator.of(ctx).pop(DayPart.ordered[i]),
        },
        child: Focus(
          autofocus: true,
          child: AlertDialog(
            title: Text(
              'Move "$itemTitle"',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < DayPart.ordered.length; i++)
                  () {
                    final part = DayPart.ordered[i];
                    final selected = part == currentPart;
                    final accent = part.accentColor(isDark);
                    return ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      selected: selected,
                      selectedTileColor: primaryColor.withValues(alpha: 0.12),
                      leading: Icon(part.icon, size: 18, color: accent),
                      title: Text(
                        part.displayName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                        ),
                      ),
                      onTap: () => Navigator.of(ctx).pop(part),
                    );
                  }(),
              ],
            ),
          ),
        ),
      );
    },
  );
}
