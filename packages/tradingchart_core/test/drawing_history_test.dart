import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  // Not const: each must be its own instance.
  final s0 = DrawingSet(), s1 = DrawingSet(), s2 = DrawingSet();

  test('undo and redo walk the snapshots', () {
    final h = DrawingHistory()
      ..push(s0) // s0 -> s1
      ..push(s1); // s1 -> s2
    expect(h.canUndo, isTrue);
    expect(h.canRedo, isFalse);
    expect(h.undo(s2), same(s1));
    expect(h.undo(s1), same(s0));
    expect(h.undo(s0), isNull);
    expect(h.canRedo, isTrue);
    expect(h.redo(s0), same(s1));
    expect(h.redo(s1), same(s2));
    expect(h.redo(s2), isNull);
  });

  test('a new change clears redo', () {
    final h = DrawingHistory()..push(s0);
    h.undo(s1);
    h.push(s0);
    expect(h.canRedo, isFalse);
  });

  test('keeps at most cap snapshots, dropping the oldest', () {
    final sets = [for (var i = 0; i < 5; i++) DrawingSet()];
    final h = DrawingHistory(cap: 3);
    sets.forEach(h.push);
    expect(h.undo(DrawingSet()), same(sets[4]));
    expect(h.undo(DrawingSet()), same(sets[3]));
    expect(h.undo(DrawingSet()), same(sets[2]));
    expect(h.undo(DrawingSet()), isNull);
    expect(DrawingHistory().cap, 100);
  });

  test('clear', () {
    final h = DrawingHistory()..push(s0);
    h.undo(s1);
    h.push(s1);
    h.clear();
    expect(h.canUndo || h.canRedo, isFalse);
  });
}
