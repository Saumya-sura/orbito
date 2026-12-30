enum Priority {
  low,
  medium,
  high,
  urgent;

  String get displayName {
    switch (this) {
      case Priority.low:
        return 'Low';
      case Priority.medium:
        return 'Medium';
      case Priority.high:
        return 'High';
      case Priority.urgent:
        return 'Urgent';
    }
  }

  static Priority fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'low':
        return Priority.low;
      case 'high':
        return Priority.high;
      case 'urgent':
        return Priority.urgent;
      case 'medium':
      default:
        return Priority.medium;
    }
  }
}

enum TaskStatus {
  notStarted,
  inProgress,
  blocked,
  completed,
  cancelled;

  String get displayName {
    switch (this) {
      case TaskStatus.notStarted:
        return 'Not Started';
      case TaskStatus.inProgress:
        return 'In Progress';
      case TaskStatus.blocked:
        return 'Blocked';
      case TaskStatus.completed:
        return 'Completed';
      case TaskStatus.cancelled:
        return 'Cancelled';
    }
  }

  /// Cycles active workflow states (Not Started -> In Progress -> Blocked -> Not Started).
  TaskStatus get nextWorkflowState {
    switch (this) {
      case TaskStatus.notStarted:
        return TaskStatus.inProgress;
      case TaskStatus.inProgress:
        return TaskStatus.blocked;
      case TaskStatus.blocked:
        return TaskStatus.notStarted;
      case TaskStatus.completed:
      case TaskStatus.cancelled:
        return TaskStatus.notStarted;
    }
  }

  /// Ranking within incomplete items: In Progress (0) -> Not Started (1) -> Blocked (2).
  int get activeSortRank {
    switch (this) {
      case TaskStatus.inProgress:
        return 0;
      case TaskStatus.notStarted:
        return 1;
      case TaskStatus.blocked:
        return 2;
      case TaskStatus.completed:
      case TaskStatus.cancelled:
        return 3;
    }
  }

  static TaskStatus fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'in_progress':
      case 'inprogress':
        return TaskStatus.inProgress;
      case 'blocked':
        return TaskStatus.blocked;
      case 'completed':
        return TaskStatus.completed;
      case 'cancelled':
        return TaskStatus.cancelled;
      case 'not_started':
      case 'notstarted':
      default:
        return TaskStatus.notStarted;
    }
  }
}

/// Embedded file, web resource, or research artifact attached to a Task or Habit.
class EmbeddedAttachment {
  final String label;
  final String url;
  final String type; // 'link', 'research', 'doc', 'image', 'code'

  const EmbeddedAttachment({
    required this.label,
    required this.url,
    this.type = 'link',
  });

  Map<String, dynamic> toMap() {
    return {
      'label': label,
      'url': url,
      'type': type,
    };
  }

  factory EmbeddedAttachment.fromMap(Map<String, dynamic> map) {
    return EmbeddedAttachment(
      label: map['label']?.toString() ?? map['url']?.toString() ?? 'Attachment',
      url: map['url']?.toString() ?? '',
      type: map['type']?.toString() ?? 'link',
    );
  }

  static List<EmbeddedAttachment> parseList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((m) => EmbeddedAttachment.fromMap(Map<String, dynamic>.from(m)))
        .where((a) => a.label.trim().isNotEmpty || a.url.trim().isNotEmpty)
        .toList();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmbeddedAttachment &&
          label == other.label &&
          url == other.url &&
          type == other.type;

  @override
  int get hashCode => Object.hash(label, url, type);
}

enum FrequencyType {
  daily,
  weekdays,
  specificDays,
  weeklyTarget;

  String get displayName {
    switch (this) {
      case FrequencyType.daily:
        return 'Every Day';
      case FrequencyType.weekdays:
        return 'Mon - Fri';
      case FrequencyType.specificDays:
        return 'Specific Days';
      case FrequencyType.weeklyTarget:
        return 'Days per Week';
    }
  }

  static FrequencyType fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'weekdays':
        return FrequencyType.weekdays;
      case 'specific_days':
      case 'specificdays':
        return FrequencyType.specificDays;
      case 'weekly_target':
      case 'weeklytarget':
        return FrequencyType.weeklyTarget;
      case 'daily':
      default:
        return FrequencyType.daily;
    }
  }
}

enum GoalTimeframe {
  weekly,
  monthly,
  custom;

  String get displayName {
    switch (this) {
      case GoalTimeframe.weekly:
        return 'Weekly Goal';
      case GoalTimeframe.monthly:
        return 'Monthly Goal';
      case GoalTimeframe.custom:
        return 'Custom Days Goal';
    }
  }

  static GoalTimeframe fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'monthly':
        return GoalTimeframe.monthly;
      case 'custom':
      case 'sprint':
      case 'days':
        return GoalTimeframe.custom;
      case 'weekly':
      default:
        return GoalTimeframe.weekly;
    }
  }
}

enum GoalStatus {
  active,
  completed,
  paused,
  abandoned;

  String get displayName {
    switch (this) {
      case GoalStatus.active:
        return 'Active';
      case GoalStatus.completed:
        return 'Completed';
      case GoalStatus.paused:
        return 'Paused';
      case GoalStatus.abandoned:
        return 'Abandoned';
    }
  }

  static GoalStatus fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'completed':
        return GoalStatus.completed;
      case 'paused':
        return GoalStatus.paused;
      case 'abandoned':
        return GoalStatus.abandoned;
      case 'active':
      default:
        return GoalStatus.active;
    }
  }
}

enum NoteType {
  standard,
  quickCapture,
  journal,
  research;

  String get displayName {
    switch (this) {
      case NoteType.standard:
        return 'Note';
      case NoteType.quickCapture:
        return 'Quick Idea';
      case NoteType.journal:
        return 'Journal';
      case NoteType.research:
        return 'Research';
    }
  }

  static NoteType fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'quick_capture':
      case 'quickcapture':
        return NoteType.quickCapture;
      case 'journal':
        return NoteType.journal;
      case 'research':
        return NoteType.research;
      case 'standard':
      default:
        return NoteType.standard;
    }
  }
}

enum SyncStatus {
  synced,
  pending,
  offline,
  syncing,
  error;

  String get displayName {
    switch (this) {
      case SyncStatus.synced:
        return 'Synced to Cloud';
      case SyncStatus.pending:
        return 'Pending Sync';
      case SyncStatus.offline:
        return 'Offline Mode';
      case SyncStatus.syncing:
        return 'Syncing...';
      case SyncStatus.error:
        return 'Sync Error';
    }
  }
}

enum DayPart {
  morning,
  afternoon,
  evening,
  night,
  anytime;

  static const List<DayPart> ordered = [
    DayPart.morning,
    DayPart.afternoon,
    DayPart.evening,
    DayPart.night,
    DayPart.anytime,
  ];

  static const List<DayPart> timeWindows = [
    DayPart.morning,
    DayPart.afternoon,
    DayPart.evening,
    DayPart.night,
  ];

  String get displayName {
    switch (this) {
      case DayPart.morning:
        return 'Morning';
      case DayPart.afternoon:
        return 'Afternoon';
      case DayPart.evening:
        return 'Evening';
      case DayPart.night:
        return 'Night';
      case DayPart.anytime:
        return 'Anytime';
    }
  }

  String get shortLabel {
    switch (this) {
      case DayPart.morning:
        return 'Morning';
      case DayPart.afternoon:
        return 'Afternoon';
      case DayPart.evening:
        return 'Evening';
      case DayPart.night:
        return 'Night';
      case DayPart.anytime:
        return 'Flexible';
    }
  }

  String get timeRangeLabel {
    switch (this) {
      case DayPart.morning:
        return '5 AM - 12 PM';
      case DayPart.afternoon:
        return '12 PM - 5 PM';
      case DayPart.evening:
        return '5 PM - 9 PM';
      case DayPart.night:
        return '9 PM - Late';
      case DayPart.anytime:
        return 'Unscheduled';
    }
  }

  String get habitIconKey {
    switch (this) {
      case DayPart.morning:
        return 'slot_morning';
      case DayPart.afternoon:
        return 'slot_afternoon';
      case DayPart.evening:
        return 'slot_evening';
      case DayPart.night:
        return 'slot_night';
      case DayPart.anytime:
        return 'check_circle';
    }
  }

  String? get taskDueTimeValue {
    switch (this) {
      case DayPart.morning:
        return 'morning';
      case DayPart.afternoon:
        return 'afternoon';
      case DayPart.evening:
        return 'evening';
      case DayPart.night:
        return 'night';
      case DayPart.anytime:
        return null;
    }
  }

  static bool isNamedSlot(String? dueTime) {
    final raw = dueTime?.trim().toLowerCase();
    return raw == 'morning' ||
        raw == 'afternoon' ||
        raw == 'evening' ||
        raw == 'night';
  }

  static DayPart fromHabitIcon(String? iconName) {
    switch (iconName?.trim().toLowerCase()) {
      case 'slot_morning':
      case 'morning':
      case 'wb_sunny':
        return DayPart.morning;
      case 'slot_afternoon':
      case 'afternoon':
      case 'light_mode':
        return DayPart.afternoon;
      case 'slot_evening':
      case 'evening':
      case 'wb_twilight':
        return DayPart.evening;
      case 'slot_night':
      case 'night':
      case 'nights_stay':
        return DayPart.night;
      default:
        return DayPart.anytime;
    }
  }

  static DayPart fromTaskDueTime(String? dueTime) {
    if (dueTime == null || dueTime.trim().isEmpty) return DayPart.anytime;
    final raw = dueTime.trim().toLowerCase();
    if (raw == 'morning') return DayPart.morning;
    if (raw == 'afternoon') return DayPart.afternoon;
    if (raw == 'evening') return DayPart.evening;
    if (raw == 'night') return DayPart.night;

    final match = RegExp(r'^(\d{1,2})(?::(\d{2}))?\s*(am|pm)?$').firstMatch(raw);
    if (match == null) return DayPart.anytime;
    var hour = int.tryParse(match.group(1)!) ?? 0;
    final ampm = match.group(3);
    if (ampm == 'pm' && hour < 12) hour += 12;
    if (ampm == 'am' && hour == 12) hour = 0;

    return fromHour(hour);
  }

  static DayPart fromHour(int hour) {
    final normalized = hour.clamp(0, 23);
    if (normalized >= 5 && normalized < 12) return DayPart.morning;
    if (normalized >= 12 && normalized < 17) return DayPart.afternoon;
    if (normalized >= 17 && normalized < 21) return DayPart.evening;
    return DayPart.night;
  }

  static DayPart current([DateTime? now]) {
    final dt = now ?? DateTime.now();
    return fromHour(dt.hour);
  }
}

/// Shared priority-and-completion sorter guaranteeing remaining items stack at the
/// top (Top Priority -> Status -> Priority -> Stack Order) and completed sink down.
class ItemStackSorter {
  static int compare({
    required bool aDone,
    required bool bDone,
    bool aTop = false,
    bool bTop = false,
    TaskStatus aStatus = TaskStatus.notStarted,
    TaskStatus bStatus = TaskStatus.notStarted,
    Priority aPriority = Priority.medium,
    Priority bPriority = Priority.medium,
    int aStackOrder = 0,
    int bStackOrder = 0,
    DateTime? aCreatedAt,
    DateTime? bCreatedAt,
  }) {
    if (aDone != bDone) return aDone ? 1 : -1;

    // Explicit manual ordering (`stackOrder != 0`):
    // - Negative (`< 0`, pinned to top) precedes all others.
    // - Non-zero explicit positions (`1, 2, 3...`) preserve dragged 1-2-3 lane order
    //   even across differing priority tiers (Urgent/High vs Medium/Low).
    final aPinned = aStackOrder < 0;
    final bPinned = bStackOrder < 0;
    if (aPinned != bPinned) return aPinned ? -1 : 1;
    if (aStackOrder != 0 && bStackOrder != 0) {
      final orderCmp = aStackOrder.compareTo(bStackOrder);
      if (orderCmp != 0) return orderCmp;
    }

    if (!aDone && aTop != bTop) return aTop ? -1 : 1;

    final statusCmp = aStatus.activeSortRank.compareTo(bStatus.activeSortRank);
    if (statusCmp != 0) return statusCmp;
    final prioCmp = bPriority.index.compareTo(aPriority.index);
    if (prioCmp != 0) return prioCmp;
    final orderCmp = aStackOrder.compareTo(bStackOrder);
    if (orderCmp != 0) return orderCmp;
    if (aCreatedAt != null && bCreatedAt != null) {
      return aCreatedAt.compareTo(bCreatedAt);
    }
    return 0;
  }

  /// Moves [dragged] cleanly before (or after when [insertAfter] is true) [target]
  /// within [laneItems], returning the new ordered list for 1-based `stackOrder` assignment.
  static List<T> reorderAroundTarget<T>({
    required List<T> laneItems,
    required T dragged,
    required T target,
    required String Function(T item) idOf,
    bool insertAfter = false,
  }) {
    final draggedId = idOf(dragged);
    final targetId = idOf(target);
    if (draggedId == targetId) return List<T>.from(laneItems);

    final list = List<T>.from(laneItems)
      ..removeWhere((item) => idOf(item) == draggedId);
    final targetIdx = list.indexWhere((item) => idOf(item) == targetId);
    if (targetIdx < 0) {
      list.add(dragged);
      return list;
    }
    final insertIdx = (targetIdx + (insertAfter ? 1 : 0)).clamp(0, list.length);
    list.insert(insertIdx, dragged);
    return list;
  }

  /// Finds the adjacent item inside [laneItems] for keyboard step-reordering
  /// (`delta < 0` moves up, `delta > 0` moves down), returning `null` at bounds.
  static ({T target, bool insertAfter})? stepOrderTarget<T>({
    required List<T> laneItems,
    required T current,
    required String Function(T item) idOf,
    required int delta,
  }) {
    if (delta == 0 || laneItems.length < 2) return null;
    final idx = laneItems.indexWhere((item) => idOf(item) == idOf(current));
    if (idx < 0) return null;
    final nextIdx = (idx + delta).clamp(0, laneItems.length - 1);
    if (nextIdx == idx) return null;
    return (target: laneItems[nextIdx], insertAfter: delta > 0);
  }
}
