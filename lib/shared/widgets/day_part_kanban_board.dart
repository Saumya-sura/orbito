import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/color_palette.dart';
import '../models/common_enums.dart';
import 'day_part_badge.dart';
import 'ticket_keyboard_navigator.dart';

/// Shared Jira-style horizontal lane board for dragging tickets ([T]) across
/// Anytime, Morning, Afternoon, Evening, and Night buckets.
class DayPartKanbanBoard<T extends Object> extends StatefulWidget {
  final String headerTitle;
  final List<T> items;
  final DayPart Function(T item) dayPartOf;
  final int Function(T a, T b)? comparator;
  final void Function(T item, DayPart targetPart) onMoveToDayPart;
  final void Function(DayPart part) onAddInDayPart;
  final String Function(DayPart part, List<T> laneItems) laneSubtitleBuilder;
  final Widget Function(BuildContext context, T item, Color accent) cardBuilder;
  final String Function(T item) dragTitleOf;
  final String Function(T item)? idOf;
  final String? selectedItemId;
  final void Function(T item)? onSelectItem;
  final void Function(T draggedItem, T targetItem, {bool insertAfter})?
      onReorderInLane;
  final double desktopHeight;
  final double mobileHeight;

  const DayPartKanbanBoard({
    super.key,
    required this.headerTitle,
    required this.items,
    required this.dayPartOf,
    required this.onMoveToDayPart,
    required this.onAddInDayPart,
    required this.laneSubtitleBuilder,
    required this.cardBuilder,
    required this.dragTitleOf,
    this.idOf,
    this.selectedItemId,
    this.onSelectItem,
    this.onReorderInLane,
    this.comparator,
    this.desktopHeight = 480,
    this.mobileHeight = 460,
  });

  static List<DayPart> get lanes => DayPart.ordered;

  @override
  State<DayPartKanbanBoard<T>> createState() => _DayPartKanbanBoardState<T>();
}

class _DayPartKanbanBoardState<T extends Object>
    extends State<DayPartKanbanBoard<T>> {
  final ScrollController _horizontalCtrl = ScrollController();
  final GlobalKey _horizontalViewportKey = GlobalKey();
  Timer? _autoScrollTimer;
  int _autoScrollDirection = 0; // -1 left, 0 stopped, 1 right
  int _activeDragCount = 0;

  @override
  void dispose() {
    _stopAutoScroll();
    _horizontalCtrl.dispose();
    super.dispose();
  }

  void _onDragStarted() {
    _activeDragCount++;
  }

  void _onDragEnded() {
    if (_activeDragCount > 0) _activeDragCount--;
    if (_activeDragCount == 0) {
      _stopAutoScroll();
    }
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    _autoScrollDirection = 0;
  }

  void _setAutoScrollDirection(int direction) {
    if (direction == 0) {
      _stopAutoScroll();
      return;
    }
    if (_autoScrollDirection == direction && _autoScrollTimer != null) return;
    _autoScrollDirection = direction;
    _autoScrollTimer?.cancel();
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted ||
          _activeDragCount <= 0 ||
          !_horizontalCtrl.hasClients) {
        _stopAutoScroll();
        return;
      }
      final pos = _horizontalCtrl.position;
      final next = (pos.pixels + _autoScrollDirection * 8.0).clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
      if ((next - pos.pixels).abs() > 0.1) {
        _horizontalCtrl.jumpTo(next);
      }
    });
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_activeDragCount <= 0 || !_horizontalCtrl.hasClients) return;
    final ctx = _horizontalViewportKey.currentContext;
    final box = ctx?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final local = box.globalToLocal(event.position);
    const edgeThreshold = 46.0;
    if (local.dx >= 0 && local.dx <= edgeThreshold) {
      _setAutoScrollDirection(-1);
    } else if (local.dx >= box.size.width - edgeThreshold &&
        local.dx <= box.size.width) {
      _setAutoScrollDirection(1);
    } else {
      _setAutoScrollDirection(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor =
        isDark ? CalmColors.darkSurface : CalmColors.lightSurface;

    return Listener(
      onPointerMove: _handlePointerMove,
      onPointerUp: (_) => _stopAutoScroll(),
      onPointerCancel: (_) => _stopAutoScroll(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              widget.headerTitle,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.85,
                color: Colors.grey,
              ),
            ),
          ),
          // Always-visible 5-slot Quick Drop Bar (lets phone users drop onto off-screen lanes effortlessly)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: DayPartKanbanBoard.lanes.map((part) {
              final accent = part.accentColor(isDark);
              final count = widget.items
                  .where((item) => widget.dayPartOf(item) == part)
                  .length;
              return DragTarget<T>(
                onWillAcceptWithDetails: (details) =>
                    widget.dayPartOf(details.data) != part,
                onAcceptWithDetails: (details) =>
                    widget.onMoveToDayPart(details.data, part),
                builder: (context, candidateData, _) {
                  final hovered = candidateData.isNotEmpty;
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: hovered
                          ? accent.withValues(alpha: 0.25)
                          : accent.withValues(alpha: isDark ? 0.10 : 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            hovered ? accent : accent.withValues(alpha: 0.35),
                        width: 1.4,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(part.icon, size: 13, color: accent),
                        const SizedBox(width: 4),
                        Text(
                          '${part.displayName} ($count)',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                hovered ? FontWeight.w800 : FontWeight.w600,
                            color: hovered ? accent : null,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final fitAllDesktop = constraints.maxWidth >= 1040;
              Widget buildLane(DayPart part, {double? fixedWidth}) {
                final laneItems = widget.items
                    .where((item) => widget.dayPartOf(item) == part)
                    .toList();
                if (widget.comparator != null) {
                  laneItems.sort(widget.comparator);
                }
                final accent = part.accentColor(isDark);

                return DragTarget<T>(
                  onWillAcceptWithDetails: (details) =>
                      widget.dayPartOf(details.data) != part,
                  onAcceptWithDetails: (details) =>
                      widget.onMoveToDayPart(details.data, part),
                  builder: (context, candidateData, rejectedData) {
                    final isHovered = candidateData.isNotEmpty;
                    return Container(
                      width: fixedWidth,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isHovered
                            ? Color.alphaBlend(
                                accent.withValues(alpha: isDark ? 0.22 : 0.14),
                                surfaceColor,
                              )
                            : surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isHovered
                              ? accent
                              : accent.withValues(alpha: 0.28),
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(part.icon, size: 16, color: accent),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  part.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${laneItems.length}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: accent,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.add_rounded,
                                    size: 17, color: accent),
                                tooltip: 'Add to ${part.displayName}',
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 28, minHeight: 28),
                                onPressed: () => widget.onAddInDayPart(part),
                              ),
                            ],
                          ),
                          Text(
                            widget.laneSubtitleBuilder(part, laneItems),
                            style: const TextStyle(
                                fontSize: 10.5, color: Colors.grey),
                          ),
                          const Divider(height: 14),
                          Expanded(
                            child: laneItems.isEmpty
                                ? Center(
                                    child: Text(
                                      isHovered
                                          ? 'Drop ticket here'
                                          : 'Drag ticket here',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: isHovered ? accent : Colors.grey,
                                        fontWeight: isHovered
                                            ? FontWeight.w700
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    itemCount: laneItems.length +
                                        (widget.onReorderInLane != null
                                            ? 1
                                            : 0),
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 4),
                                    itemBuilder: (ctx, idx) {
                                      if (widget.onReorderInLane != null &&
                                          idx == laneItems.length) {
                                        final lastItem = laneItems.last;
                                        return TrailingLaneDropZone<T>(
                                          accent: accent,
                                          isSameItem: (dragged) =>
                                              (widget.idOf != null &&
                                                  widget.idOf!(dragged) ==
                                                      widget.idOf!(lastItem)) ||
                                              identical(dragged, lastItem),
                                          onDrop: (dragged) =>
                                              widget.onReorderInLane!(
                                            dragged,
                                            lastItem,
                                            insertAfter: true,
                                          ),
                                        );
                                      }
                                      final item = laneItems[idx];
                                      final itemId = widget.idOf?.call(item);
                                      final isSelected =
                                          widget.selectedItemId != null &&
                                              itemId == widget.selectedItemId;
                                      final rawTicket =
                                          widget.cardBuilder(ctx, item, accent);
                                      final styledTicket = isSelected
                                          ? Container(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(13),
                                                border: Border.all(
                                                    color: accent, width: 2),
                                              ),
                                              child: rawTicket,
                                            )
                                          : rawTicket;
                                      final draggableTicket =
                                          RepaintBoundary(
                                        key: itemId != null
                                            ? ValueKey('kanban_$itemId')
                                            : null,
                                        child: LongPressDraggable<T>(
                                          delay:
                                              const Duration(milliseconds: 160),
                                          data: item,
                                          onDragStarted: _onDragStarted,
                                          onDragEnd: (_) => _onDragEnded(),
                                          onDragCompleted: _onDragEnded,
                                          onDraggableCanceled: (_, _) =>
                                              _onDragEnded(),
                                          feedback: IgnorePointer(
                                            child: Material(
                                              elevation: 10,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: Container(
                                                width: 218,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 10,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: surfaceColor,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: accent,
                                                    width: 1.8,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(part.icon,
                                                        size: 14,
                                                        color: accent),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        widget
                                                            .dragTitleOf(item),
                                                        maxLines: 2,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          childWhenDragging: Opacity(
                                            opacity: 0.32,
                                            child: styledTicket,
                                          ),
                                          child: GestureDetector(
                                            behavior:
                                                HitTestBehavior.translucent,
                                            onTap: widget.onSelectItem != null
                                                ? () =>
                                                    widget.onSelectItem!(item)
                                                : null,
                                            child: SelectableTicketScrollAnchor(
                                              isSelected: isSelected,
                                              child: styledTicket,
                                            ),
                                          ),
                                        ),
                                      );
                                      if (widget.onReorderInLane == null) {
                                        return draggableTicket;
                                      }
                                      return StackReorderSlot<T>(
                                        item: item,
                                        accent: accent,
                                        isSameItem: (dragged) =>
                                            (widget.idOf != null &&
                                                widget.idOf!(dragged) ==
                                                    widget.idOf!(item)) ||
                                            identical(dragged, item),
                                        onReorderBefore: (dragged) =>
                                            widget.onReorderInLane!(
                                          dragged,
                                          item,
                                          insertAfter: false,
                                        ),
                                        child: draggableTicket,
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              }

              if (fitAllDesktop) {
                return SizedBox(
                  height: widget.desktopHeight,
                  child: Row(
                    children: [
                      for (int i = 0; i < DayPartKanbanBoard.lanes.length; i++) ...[
                        Expanded(
                            child: buildLane(DayPartKanbanBoard.lanes[i])),
                        if (i < DayPartKanbanBoard.lanes.length - 1)
                          const SizedBox(width: 10),
                      ],
                    ],
                  ),
                );
              }

              return SizedBox(
                key: _horizontalViewportKey,
                height: widget.mobileHeight,
                child: ListView.separated(
                  controller: _horizontalCtrl,
                  scrollDirection: Axis.horizontal,
                  itemCount: DayPartKanbanBoard.lanes.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => buildLane(
                    DayPartKanbanBoard.lanes[i],
                    fixedWidth: 248,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Zero-layout-shift insertion slot that draws its glowing drop indicator in a fixed
/// top overlay so hovered items never jump vertically or flicker during drags.
class StackReorderSlot<T extends Object> extends StatelessWidget {
  final T item;
  final Color accent;
  final bool Function(T dragged) isSameItem;
  final void Function(T dragged) onReorderBefore;
  final Widget child;

  const StackReorderSlot({
    super.key,
    required this.item,
    required this.accent,
    required this.isSameItem,
    required this.onReorderBefore,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return DragTarget<T>(
      onWillAcceptWithDetails: (details) => !isSameItem(details.data),
      onAcceptWithDetails: (details) => onReorderBefore(details.data),
      builder: (context, candidateData, _) {
        final hovered = candidateData.isNotEmpty;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: child,
            ),
            if (hovered)
              Positioned(
                top: 0,
                left: 4,
                right: 4,
                child: IgnorePointer(
                  child: Container(
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Fixed-height trailing drop target at the bottom of a vertical lane/stack so
/// dragging to the final position (`insertAfter: true`) never bounces list height.
class TrailingLaneDropZone<T extends Object> extends StatelessWidget {
  final Color accent;
  final bool Function(T dragged) isSameItem;
  final void Function(T dragged) onDrop;

  const TrailingLaneDropZone({
    super.key,
    required this.accent,
    required this.isSameItem,
    required this.onDrop,
  });

  @override
  Widget build(BuildContext context) {
    return DragTarget<T>(
      onWillAcceptWithDetails: (details) => !isSameItem(details.data),
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidateData, _) {
        final hovered = candidateData.isNotEmpty;
        return Container(
          height: 24,
          decoration: BoxDecoration(
            color: hovered ? accent.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: hovered
                ? Border.all(color: accent, width: 1.5)
                : null,
          ),
          child: hovered
              ? Center(
                  child: Text(
                    'Move to bottom',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                )
              : null,
        );
      },
    );
  }
}

/// Compact `PopupMenuButton<DayPart>` + instant [Draggable<T>] handle pair shared
/// by Jira-style Task and Habit ticket cards.
class DayPartTicketControls<T extends Object> extends StatelessWidget {
  final T item;
  final DayPart currentPart;
  final Color accent;
  final String dragTitle;
  final ValueChanged<DayPart> onMoveToPart;

  const DayPartTicketControls({
    super.key,
    required this.item,
    required this.currentPart,
    required this.accent,
    required this.dragTitle,
    required this.onMoveToPart,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopupMenuButton<DayPart>(
          tooltip: 'Move to Morning / Afternoon / Evening / Night / Anytime',
          icon: const Icon(Icons.swap_horiz_rounded, size: 15, color: Colors.grey),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
          onSelected: onMoveToPart,
          itemBuilder: (ctx) => DayPart.ordered
              .map(
                (p) => PopupMenuItem<DayPart>(
                  value: p,
                  child: Row(
                    children: [
                      Icon(p.icon, size: 15, color: p.accentColor(isDark)),
                      const SizedBox(width: 8),
                      Text(
                        p.displayName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: currentPart == p
                              ? FontWeight.w800
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
        ),
        Draggable<T>(
          data: item,
          feedback: IgnorePointer(
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 210,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color:
                      isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent, width: 1.5),
                ),
                child: Text(
                  dragTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 5, vertical: 5),
            child: Tooltip(
              message: 'Drag ticket immediately',
              child: Icon(Icons.drag_indicator_rounded,
                  size: 17, color: Colors.grey),
            ),
          ),
        ),
      ],
    );
  }
}
