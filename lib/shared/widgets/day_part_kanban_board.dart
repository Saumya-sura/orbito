import 'package:flutter/material.dart';
import '../../core/theme/color_palette.dart';
import '../models/common_enums.dart';
import 'day_part_badge.dart';

/// Shared Jira-style horizontal lane board for dragging tickets ([T]) across
/// Anytime, Morning, Afternoon, Evening, and Night buckets.
class DayPartKanbanBoard<T extends Object> extends StatelessWidget {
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
  final void Function(T draggedItem, T targetItem, {bool insertAfter})? onReorderInLane;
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
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            headerTitle,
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
          children: lanes.map((part) {
            final accent = part.accentColor(isDark);
            final count = items.where((item) => dayPartOf(item) == part).length;
            return DragTarget<T>(
              onWillAcceptWithDetails: (details) => dayPartOf(details.data) != part,
              onAcceptWithDetails: (details) => onMoveToDayPart(details.data, part),
              builder: (context, candidateData, _) {
                final hovered = candidateData.isNotEmpty;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: hovered
                        ? accent.withValues(alpha: 0.25)
                        : accent.withValues(alpha: isDark ? 0.10 : 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: hovered ? accent : accent.withValues(alpha: 0.35),
                      width: hovered ? 1.8 : 1.0,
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
                          fontWeight: hovered ? FontWeight.w800 : FontWeight.w600,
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
              final laneItems = items.where((item) => dayPartOf(item) == part).toList();
              if (comparator != null) {
                laneItems.sort(comparator);
              }
              final accent = part.accentColor(isDark);

              return DragTarget<T>(
                onWillAcceptWithDetails: (details) => dayPartOf(details.data) != part,
                onAcceptWithDetails: (details) => onMoveToDayPart(details.data, part),
                builder: (context, candidateData, rejectedData) {
                  final isHovered = candidateData.isNotEmpty;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: fixedWidth,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isHovered
                          ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
                          : (isDark ? CalmColors.darkSurface : CalmColors.lightSurface),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isHovered ? accent : accent.withValues(alpha: 0.28),
                        width: isHovered ? 2.0 : 1.0,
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
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                              icon: Icon(Icons.add_rounded, size: 17, color: accent),
                              tooltip: 'Add to ${part.displayName}',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                              onPressed: () => onAddInDayPart(part),
                            ),
                          ],
                        ),
                        Text(
                          laneSubtitleBuilder(part, laneItems),
                          style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                        ),
                        const Divider(height: 14),
                        Expanded(
                          child: laneItems.isEmpty
                              ? Center(
                                  child: Text(
                                    isHovered ? 'Drop ticket here' : 'Drag ticket here',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isHovered ? accent : Colors.grey,
                                      fontWeight: isHovered ? FontWeight.w700 : FontWeight.normal,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: laneItems.length +
                                      (onReorderInLane != null ? 1 : 0),
                                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                                  itemBuilder: (ctx, idx) {
                                    if (onReorderInLane != null &&
                                        idx == laneItems.length) {
                                      final lastItem = laneItems.last;
                                      return TrailingLaneDropZone<T>(
                                        accent: accent,
                                        isSameItem: (dragged) =>
                                            (idOf != null &&
                                                idOf!(dragged) == idOf!(lastItem)) ||
                                            identical(dragged, lastItem),
                                        onDrop: (dragged) => onReorderInLane!(
                                          dragged,
                                          lastItem,
                                          insertAfter: true,
                                        ),
                                      );
                                    }
                                    final item = laneItems[idx];
                                    final isSelected = selectedItemId != null &&
                                        idOf?.call(item) == selectedItemId;
                                    final rawTicket = cardBuilder(ctx, item, accent);
                                    final styledTicket = isSelected
                                        ? Container(
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(13),
                                              border: Border.all(color: accent, width: 2),
                                            ),
                                            child: rawTicket,
                                          )
                                        : rawTicket;
                                    final draggableTicket = LongPressDraggable<T>(
                                      data: item,
                                      feedback: Material(
                                        elevation: 8,
                                        borderRadius: BorderRadius.circular(12),
                                        child: SizedBox(
                                          width: 224,
                                          child: rawTicket,
                                        ),
                                      ),
                                      childWhenDragging: Opacity(
                                        opacity: 0.35,
                                        child: styledTicket,
                                      ),
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.translucent,
                                        onTap: onSelectItem != null
                                            ? () => onSelectItem!(item)
                                            : null,
                                        child: styledTicket,
                                      ),
                                    );
                                    if (onReorderInLane == null) {
                                      return draggableTicket;
                                    }
                                    return StackReorderSlot<T>(
                                      item: item,
                                      accent: accent,
                                      isSameItem: (dragged) =>
                                          (idOf != null &&
                                              idOf!(dragged) == idOf!(item)) ||
                                          identical(dragged, item),
                                      onReorderBefore: (dragged) => onReorderInLane!(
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
                height: desktopHeight,
                child: Row(
                  children: [
                    for (int i = 0; i < lanes.length; i++) ...[
                      Expanded(child: buildLane(lanes[i])),
                      if (i < lanes.length - 1) const SizedBox(width: 10),
                    ],
                  ],
                ),
              );
            }

            return SizedBox(
              height: mobileHeight,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: lanes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => buildLane(lanes[i], fixedWidth: 248),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Wraps any ticket or stack card with a glowing insertion line above it so
/// dragging within a lane (or across lanes onto a specific slot) reorders 1-2-3 cleanly.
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
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hovered)
              Container(
                height: 3,
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            child,
          ],
        );
      },
    );
  }
}

/// Trailing drop target at the bottom of a vertical lane/stack so users can
/// explicitly drag a ticket to the final position (`insertAfter: true`).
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
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: hovered ? 26 : 14,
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
          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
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
                          fontWeight: currentPart == p ? FontWeight.w800 : FontWeight.w500,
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
          feedback: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 210,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? CalmColors.darkSurface : CalmColors.lightSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent, width: 1.5),
              ),
              child: Text(
                dragTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          child: const Tooltip(
            message: 'Drag ticket to another DayPart',
            child: Icon(Icons.drag_indicator_rounded, size: 16, color: Colors.grey),
          ),
        ),
      ],
    );
  }
}
