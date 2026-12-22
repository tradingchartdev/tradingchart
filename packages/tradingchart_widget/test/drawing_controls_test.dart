import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

Drawing line(String id, {int z = 0}) => Drawing(
    id: id,
    tool: 'trendLine',
    z: z,
    anchors: const [(time: 0.0, price: 1.0), (time: 60000.0, price: 2.0)]);

void main() {
  late TradingChartController c;
  setUp(() => c = TradingChartController());
  tearDown(() => c.dispose());

  test('add, update and remove are one undo step each', () {
    c.addDrawing(line('a'));
    c.updateDrawing(line('a').copyWith(locked: true));
    c.removeDrawing('a');
    expect(c.drawings.value.drawings, isEmpty);
    c.undo();
    expect(c.drawings.value.byId('a')!.locked, isTrue);
    c.undo();
    expect(c.drawings.value.byId('a')!.locked, isFalse);
    c.undo();
    expect(c.drawings.value.drawings, isEmpty);
    expect(c.canUndo, isFalse);
    c.redo();
    expect(c.drawings.value.byId('a'), isNotNull);
    expect(c.canRedo, isTrue);
    c.addDrawing(line('b'));
    expect(c.canRedo, isFalse);
  });

  test('bad ids throw ArgumentError and change nothing', () {
    c.addDrawing(line('a'));
    expect(() => c.addDrawing(line('a')), throwsArgumentError);
    expect(() => c.updateDrawing(line('x')), throwsArgumentError);
    expect(() => c.select('x'), throwsArgumentError);
    expect(() => c.bringToFront('x'), throwsArgumentError);
    expect(() => c.startDrawing('nope'), throwsArgumentError);
    c.removeDrawing('x'); // no-op
    expect(c.drawings.value.drawings.length, 1);
  });

  test('a drag is one undo step and fires one edit', () {
    var edits = 0;
    c.drawingEdits.addListener(() => edits++);
    c.addDrawing(line('a'));
    expect(edits, 1);
    c.beginDrag();
    for (var k = 1; k <= 3; k++) {
      c.dragDrawing(line('a').copyWith(
          anchors: [(time: 0, price: 1.0 + k), (time: 60000, price: 2)]));
    }
    expect(edits, 1);
    c.endDrag();
    expect(edits, 2);
    expect(c.drawings.value.byId('a')!.anchors.first.price, 4);
    c.undo();
    expect(c.drawings.value.byId('a')!.anchors.first.price, 1);
  });

  test('a drag that changed nothing records nothing', () {
    c.setDrawings(DrawingSet([line('a')]));
    c.beginDrag();
    c.endDrag();
    expect(c.canUndo, isFalse);
    c.dragDrawing(line('gone')); // unknown id: ignored
    expect(c.drawings.value.byId('gone'), isNull);
  });

  test('onDrawingPlaced fires for placed drawings only', () {
    final placed = <String>[];
    c.onDrawingPlaced = (d) => placed.add('${d.id} ${c.selectedDrawing}');
    c.addDrawing(line('a'));
    c.startDrawing('horizontalLine');
    c.placeAnchor((time: 1, price: 2), 'main');
    c
      ..undo()
      ..redo();
    expect(placed, ['d1 d1']);
  });

  test('drawingsEpoch counts loads only', () {
    c.addDrawing(line('a'));
    expect(c.drawingsEpoch, 0);
    final seen = <int>[];
    c.drawings.addListener(() => seen.add(c.drawingsEpoch));
    c.setDrawings(DrawingSet([line('a')]));
    expect(seen, [1]);
  });

  test('setDrawings loads without history, selection or edits', () {
    var edits = 0;
    c.addDrawing(line('a'));
    c.select('a');
    c.drawingEdits.addListener(() => edits++);
    c.setDrawings(DrawingSet([line('b')]));
    expect(c.canUndo, isFalse);
    expect(c.selectedDrawing, isNull);
    expect(edits, 0);
    expect(c.drawings.value.byId('b'), isNotNull);
  });

  test('placing a trend line: anchor, pending anchor, anchor', () {
    c.startDrawing('trendLine');
    expect(c.activeTool, 'trendLine');
    c.movePendingAnchor((time: 0, price: 9)); // ignored before the first
    expect(c.placing.value, isNull);
    c.placeAnchor((time: 0, price: 1), 'main');
    c.movePendingAnchor((time: 60000, price: 3));
    expect(c.placing.value!.anchors,
        [(time: 0.0, price: 1.0), (time: 60000.0, price: 3.0)]);
    expect(c.placedAnchors, 1);
    c.placeAnchor((time: 120000, price: 2), 'main');
    final d = c.drawings.value.drawings.single;
    expect(d.anchors, [(time: 0.0, price: 1.0), (time: 120000.0, price: 2.0)]);
    expect(d.style.toJson(), const DrawingStyle().toJson());
    expect(c.selectedDrawing, d.id);
    expect(c.activeTool, isNull);
    expect(c.placing.value, isNull);
  });

  test('stay in drawing mode keeps the tool; one anchor for a horizontal line',
      () {
    c.stayInDrawingMode = true;
    c.startDrawing('horizontalLine');
    c.placeAnchor((time: 0, price: 1), 'main');
    c.placeAnchor((time: 0, price: 2), 'main');
    expect(c.drawings.value.drawings.length, 2);
    expect(c.activeTool, 'horizontalLine');
    c.cancelDrawing();
    expect(c.activeTool, isNull);
  });

  test('a polyline ends on finishDrawing; too few anchors drop it', () {
    c.startDrawing('polyline');
    for (var k = 0; k < 3; k++) {
      c.placeAnchor((time: k * 60000.0, price: 1.0 + k), 'main');
    }
    c.movePendingAnchor((time: 999999, price: 9));
    c.finishDrawing();
    expect(c.drawings.value.drawings.single.anchors.length, 3);
    c.startDrawing('polyline');
    c.placeAnchor((time: 0, price: 1), 'main');
    c.finishDrawing();
    expect(c.drawings.value.drawings.length, 1);
    expect(c.placing.value, isNull);
  });

  test('restack, and remove all keeps unknown records', () {
    c.setDrawings(DrawingSet([
      line('a'),
      line('b')
    ], const [
      {'id': 'u', 'tool': 'gizmo'}
    ]));
    c.bringToFront('a');
    c.sendToBack('b');
    expect(c.drawings.value.byId('a')!.z, 1);
    expect(c.drawings.value.byId('b')!.z, -1);
    c.removeAllDrawings();
    expect(c.drawings.value.drawings, isEmpty);
    expect(c.drawings.value.unknown.length, 1);
    c.undo();
    expect(c.drawings.value.drawings.length, 2);
  });

  test('new ids skip ids in use, unknown records included', () {
    c.setDrawings(const DrawingSet([], [
      {'id': 'd1', 'tool': 'gizmo'}
    ]));
    c.startDrawing('horizontalLine');
    c.placeAnchor((time: 0, price: 1), 'main');
    expect(c.drawings.value.drawings.single.id, 'd2');
  });

  test('a new drawing goes on top', () {
    c.setDrawings(DrawingSet([line('a', z: 4)]));
    c.startDrawing('horizontalLine');
    c.placeAnchor((time: 0, price: 1), 'main');
    expect(c.drawings.value.drawings.last.z, 5);
  });

  test('removing or undoing away the selected drawing clears the selection',
      () {
    final heard = <String?>[];
    c.selection.addListener(() => heard.add(c.selectedDrawing));
    c.addDrawing(line('a'));
    c.select('a');
    c.removeDrawing('a');
    expect(c.selectedDrawing, isNull);
    c.undo();
    c.select('a');
    c.undo(); // undoes the add
    expect(c.selectedDrawing, isNull);
    expect(heard, ['a', null, 'a', null]);
  });

  test('hideAll and lockAll notify', () {
    var n = 0;
    c.addListener(() => n++);
    c.hideAll = true;
    c.lockAll = true;
    expect(n, 2);
  });

  group('review fixes', () {
    const a = (time: 0.0, price: 1.0), b = (time: 60000.0, price: 2.0);
    Drawing at(String id, List<Anchor> anchors,
            {Map<String, Object?> props = const {}}) =>
        Drawing(id: id, tool: 'trendLine', anchors: anchors, props: props);

    test('a redo while placing does not clash with the new drawing', () {
      final c = TradingChartController()..addDrawing(at('d1', const [a, b]));
      c.undo();
      c.startDrawing('trendLine');
      c.placeAnchor(a, 'main');
      c.redo();
      c.placeAnchor(b, 'main');
      expect([for (final d in c.drawings.value.drawings) d.id], ['d1', 'd2']);
    });

    test('bad drawings throw and change nothing', () {
      final c = TradingChartController()..addDrawing(at('x', const [a, b]));
      final before = c.drawings.value;
      const nan = (time: 0.0, price: double.nan);
      final bad = [
        at('y', const [a, nan]),
        at('y', const [a, b], props: {'level': double.infinity}),
        at('y', const [a, b])
            .copyWith(style: const DrawingStyle(lineWidth: double.nan)),
      ];
      for (final d in bad) {
        expect(() => c.addDrawing(d), throwsArgumentError);
        expect(() => c.setDrawings(DrawingSet([d])), throwsArgumentError);
      }
      expect(
          () => c.updateDrawing(at('x', const [a, nan])), throwsArgumentError);
      expect(
          () => c.setDrawings(DrawingSet([
                at('y', const [a, b]),
                at('y', const [a, b])
              ])),
          throwsArgumentError);
      expect(c.drawings.value, same(before));
      expect(c.canUndo, isTrue);
    });

    test('an anchor on top of the last one is not placed', () {
      final c = TradingChartController()..startDrawing('trendLine');
      c.placeAnchor(a, 'main');
      c.placeAnchor(a, 'main');
      expect(c.placedAnchors, 1);
      c.placeAnchor(b, 'main');
      expect(c.drawings.value.drawings.length, 1);
    });

    test('a new pane does not take over the drawings of a closed one', () {
      final c = TradingChartController()
        ..moveIndicator('volume', newPane: true);
      final closed = c.panes.paneOf('volume')!.id;
      c.addDrawing(at('x', const [a, b]).copyWith(paneId: closed));
      c.moveIndicator('volume', newPane: true); // its pane keeps its id
      expect(c.panes.paneOf('volume')!.id, closed);
      c.removeIndicator('volume');
      c.addIndicator(Osc());
      expect(c.panes.paneOf('osc')!.id, isNot(closed));
    });
  });

  test('cancelDrag goes back without an undo step', () {
    final set = DrawingSet([line('a')]);
    c.setDrawings(set);
    var edits = 0;
    c.drawingEdits.addListener(() => edits++);
    c.beginDrag();
    c.dragDrawing(line('a', z: 5));
    c.cancelDrag();
    expect(c.drawings.value, same(set));
    expect((c.canUndo, edits), (false, 0));
    c.dragDrawing(line('a', z: 6)); // the drag is over
    c.endDrag();
    c.cancelDrag();
    expect(c.drawings.value, same(set));
  });

  test('reorderDrawings is one undo step', () {
    c.setDrawings(DrawingSet([line('a'), line('b', z: 9), line('c', z: 9)]));
    List<String> order() => [
          for (final d in [
            ...c.drawings.value.drawings
          ]..sort((a, b) => a.z.compareTo(b.z)))
            d.id
        ];
    c.reorderDrawings(['c', 'a', 'b']);
    expect(order(), ['c', 'a', 'b']);
    for (final bad in [
      ['a', 'b'],
      ['a', 'b', 'c', 'x'],
      ['a', 'b', 'b'],
    ]) {
      expect(() => c.reorderDrawings(bad), throwsArgumentError);
    }
    c.undo();
    expect(c.drawings.value.byId('b')!.z, 9);
    expect(c.canUndo, isFalse);
  });

  test('magnet and stay in drawing mode notify when they change', () {
    var n = 0;
    c.addListener(() => n++);
    c
      ..magnet = MagnetMode.weak
      ..magnet = MagnetMode.weak
      ..stayInDrawingMode = true
      ..stayInDrawingMode = true;
    expect(n, 2);
  });

  test('a removed drawing is not selected any more when the edit fires', () {
    c
      ..addDrawing(line('a'))
      ..addDrawing(line('b'));
    final seen = <String?>[];
    c.drawingEdits.addListener(() => seen.add(c.selectedDrawing));
    c
      ..select('b')
      ..removeDrawing('b')
      ..select('a')
      ..removeAllDrawings()
      ..undo()
      ..select('a')
      ..undo() // b is back
      ..undo() // b was never added
      ..undo();
    expect(seen, [null, null, null, 'a', 'a', null]);
  });
}
