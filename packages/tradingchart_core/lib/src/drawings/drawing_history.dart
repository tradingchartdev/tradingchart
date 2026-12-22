import 'drawing_set.dart';

/// Undo and redo as whole [DrawingSet] snapshots, at most [cap] undo steps.
final class DrawingHistory {
  DrawingHistory({this.cap = 100});

  final int cap;
  final _undo = <DrawingSet>[];
  final _redo = <DrawingSet>[];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Records [before], the set as it was before a change. Clears redo.
  void push(DrawingSet before) {
    _undo.add(before);
    if (_undo.length > cap) _undo.removeAt(0);
    _redo.clear();
  }

  /// The set before the last change, or null. [current] becomes redoable.
  DrawingSet? undo(DrawingSet current) {
    if (_undo.isEmpty) return null;
    _redo.add(current);
    return _undo.removeLast();
  }

  /// The set the last undo left, or null. [current] becomes undoable.
  DrawingSet? redo(DrawingSet current) {
    if (_redo.isEmpty) return null;
    _undo.add(current);
    return _redo.removeLast();
  }

  void clear() {
    _undo.clear();
    _redo.clear();
  }
}
