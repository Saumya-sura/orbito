import 'dart:async';
import 'package:flutter/foundation.dart';

class UndoableEntry {
  final String label;
  final Future<void> Function() undoAction;

  const UndoableEntry({
    required this.label,
    required this.undoAction,
  });
}

/// Global Undo Controller backing both `Ctrl+Z` / `Cmd+Z` and the floating Undo bar
/// across Planner Tasks, Knowledge Base Notes/Folders, Habits, and Goals.
class GlobalUndoService extends ChangeNotifier {
  static final GlobalUndoService _instance = GlobalUndoService._internal();
  factory GlobalUndoService() => _instance;
  GlobalUndoService._internal();

  final List<UndoableEntry> _stack = [];
  UndoableEntry? _activeToastEntry;
  Timer? _hideTimer;
  bool _isExecuting = false;

  UndoableEntry? get activeToastEntry => _activeToastEntry;
  bool get hasUndoableAction => _stack.isNotEmpty;

  void record({
    required String label,
    required Future<void> Function() undoAction,
    bool autoHide = true,
  }) {
    final entry = UndoableEntry(label: label, undoAction: undoAction);
    _stack.add(entry);
    if (_stack.length > 20) {
      _stack.removeAt(0);
    }
    _activeToastEntry = entry;
    _hideTimer?.cancel();
    if (autoHide) {
      _hideTimer = Timer(const Duration(seconds: 6), () {
        if (identical(_activeToastEntry, entry)) {
          _activeToastEntry = null;
          notifyListeners();
        }
      });
    }
    notifyListeners();
  }

  Future<bool> undoLatest() async {
    if (_stack.isEmpty || _isExecuting) return false;
    _isExecuting = true;
    _hideTimer?.cancel();
    final entry = _stack.removeLast();
    _activeToastEntry = null;
    notifyListeners();
    try {
      await entry.undoAction();
      return true;
    } finally {
      _isExecuting = false;
    }
  }

  void dismissToast() {
    _hideTimer?.cancel();
    if (_activeToastEntry != null) {
      _activeToastEntry = null;
      notifyListeners();
    }
  }

  void clearAll() {
    _hideTimer?.cancel();
    _stack.clear();
    _activeToastEntry = null;
    notifyListeners();
  }
}
