import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/frame.dart';
import 'package:tradingchart_widget/src/render/scene.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

Drawing line(String id) => Drawing(
    id: id,
    tool: 'trendLine',
    anchors: const [(time: 0.0, price: 1.0), (time: 60000.0, price: 2.0)]);

void main() {
  testWidgets('callbacks fire on committed edits and on selection',
      (tester) async {
    final c = TradingChartController()..setBars(sampleBars(500));
    final sets = <DrawingSet>[];
    final selections = <String?>[];
    await tester.pumpWidget(host(TradingChart(
        controller: c,
        onDrawingsChanged: sets.add,
        onSelectionChanged: selections.add)));
    c.setDrawings(DrawingSet([line('a')]));
    expect(sets, isEmpty);
    c.addDrawing(line('b'));
    expect(sets.single.byId('b'), isNotNull);
    c.beginDrag();
    c.dragDrawing(line('b').copyWith(z: 3));
    expect(sets.length, 1);
    c.endDrag();
    expect(sets.length, 2);
    c.select('b');
    c.select(null);
    expect(selections, ['b', null]);
  });

  testWidgets('a new controller takes the callbacks over', (tester) async {
    final a = TradingChartController()..setBars(sampleBars(500));
    final b = TradingChartController()..setBars(sampleBars(500));
    final sets = <DrawingSet>[];
    await tester.pumpWidget(
        host(TradingChart(controller: a, onDrawingsChanged: sets.add)));
    await tester.pumpWidget(
        host(TradingChart(controller: b, onDrawingsChanged: sets.add)));
    a.addDrawing(line('x'));
    expect(sets, isEmpty);
    b.addDrawing(line('y'));
    expect(sets.length, 1);
  });

  Future<TradingChartController> pump(WidgetTester tester) async {
    final c = TradingChartController()..setBars(sampleBars(500));
    await tester.pumpWidget(host(TradingChart(controller: c)));
    return c;
  }

  Future<void> click(WidgetTester tester, Offset p) =>
      tester.tapAt(p, kind: PointerDeviceKind.mouse);

  void expectAt(TradingChartController c, Anchor a, Offset p, {int pane = 0}) {
    final q = pixelOf(c, a, pane: pane);
    expect(q.dx, closeTo(p.dx, 0.01));
    expect(q.dy, closeTo(p.dy, 0.01));
  }

  testWidgets('mouse: click, the next anchor follows the pointer, click',
      (tester) async {
    final c = await pump(tester);
    c.startDrawing('trendLine');
    // One mouse for clicks and hover (a second mouse device would clash).
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(300, 150));
    await mouse.down(const Offset(300, 150));
    await mouse.up();
    await mouse.moveTo(const Offset(452, 230));
    expectAt(c, c.placing.value!.anchors.last, const Offset(452, 230));
    await mouse.moveTo(const Offset(500, 250));
    await mouse.down(const Offset(500, 250));
    await mouse.up();
    await mouse.removePointer();
    final d = c.drawings.value.drawings.single;
    expectAt(c, d.anchors[0], const Offset(300, 150));
    expectAt(c, d.anchors[1], const Offset(500, 250));
    expect(c.activeTool, isNull);
    expect(c.selectedDrawing, d.id);
  });

  testWidgets('a horizontal line takes one tap', (tester) async {
    final c = await pump(tester);
    c.startDrawing('horizontalLine');
    await tester.tapAt(const Offset(300, 150));
    expectAt(c, c.drawings.value.drawings.single.anchors.single,
        const Offset(300, 150));
  });

  testWidgets(
      'touch: once an anchor is placed, a drag moves the next one by the finger movement',
      (tester) async {
    final c = await pump(tester);
    c.startDrawing('trendLine');
    await tester.tapAt(const Offset(300, 150));
    final g = await tester.startGesture(const Offset(600, 300));
    await g.moveBy(const Offset(48, 20));
    await tester.pump();
    expectAt(c, c.placing.value!.anchors.last, const Offset(348, 170));
    await g.up();
    expectAt(
        c, c.drawings.value.drawings.single.anchors[1], const Offset(348, 170));
  });

  testWidgets(
      'touch: before the first anchor a drag pans and a long press shows no crosshair',
      (tester) async {
    final c = await pump(tester);
    c.startDrawing('trendLine');
    final before = c.viewport.value.rightIndex;
    final g = await tester.startGesture(const Offset(400, 200));
    await tester.pump(const Duration(seconds: 1));
    expect(c.crosshair.value, isNull);
    await g.moveBy(const Offset(80, 0));
    await g.up();
    await tester.pumpAndSettle();
    expect(c.viewport.value.rightIndex, lessThan(before));
    expect(c.placing.value, isNull);
  });

  testWidgets(
      'double tap finishes a polyline and does not jump to the last bar',
      (tester) async {
    final c = await pump(tester);
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 450);
    c.startDrawing('polyline');
    for (final p in const [
      Offset(300, 150),
      Offset(400, 100),
      Offset(500, 200)
    ]) {
      await click(tester, p);
    }
    await click(tester, const Offset(500, 200));
    expect(c.drawings.value.drawings.single.anchors.length, 3);
    expect(c.activeTool, isNull);
    expect(c.viewport.value.rightIndex, 450);
  });

  testWidgets('taps on the price axis place no anchor', (tester) async {
    final c = await pump(tester);
    c.startDrawing('trendLine');
    await tester.tapAt(const Offset(770, 150));
    expect(c.placing.value, isNull);
  });

  testWidgets('magnet: weak within 20 px of a price, strong always',
      (tester) async {
    final c = await pump(tester);
    const i = 450; // the bar at x = 300
    final high = c.bars.high(i);
    final y = pixelOf(c, (time: c.bars.time(i), price: high)).dy;
    double placed() => c.drawings.value.drawings.last.anchors.single.price;
    c.magnet = MagnetMode.weak;
    c.startDrawing('horizontalLine');
    await tester.tapAt(Offset(300, y - 10));
    expect(placed(), high);
    c.startDrawing('horizontalLine');
    await tester.tapAt(Offset(300, y - 30));
    expect(placed(), isNot(high));
    c.magnet = MagnetMode.strong;
    c.startDrawing('horizontalLine');
    await tester.tapAt(Offset(300, y - 30));
    expect(placed(), high);
  });

  testWidgets('Shift locks the angle to 45 degree steps', (tester) async {
    final c = await pump(tester);
    c.startDrawing('trendLine');
    await click(tester, const Offset(300, 200));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await click(tester, const Offset(404, 150));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    final p = pixelOf(c, c.drawings.value.drawings.single.anchors[1]);
    // -25.7 degrees locks to -45; then x snaps to the bar centre at 380.
    expect(p.dx, closeTo(380, 0.01));
    expect(p.dy,
        closeTo(200 - math.sqrt(104 * 104 + 50 * 50) * math.sqrt1_2, 0.01));
  });

  testWidgets('the pane of a drawing being placed closes: no throw',
      (tester) async {
    final c = await pump(tester);
    c.moveIndicator('volume', newPane: true);
    await tester.pump();
    c.startDrawing('trendLine');
    await tester.tapAt(const Offset(300, 330)); // the volume pane
    expect(c.placing.value!.paneId, isNot(PaneLayout.mainId));
    c.removeIndicator('volume');
    await tester.pump();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(400, 100));
    await mouse.moveTo(const Offset(420, 120));
    await mouse.removePointer();
    await tester.tapAt(const Offset(500, 200));
    expect(tester.takeException(), isNull);
    expect(c.drawings.value.drawings.length, 1);
  });

  Future<TradingChartController> withLine(WidgetTester tester,
      {bool locked = false}) async {
    final c = await pump(tester);
    c.addDrawing(
        Drawing(id: 'line', tool: 'trendLine', locked: locked, anchors: [
      anchorAt(c, const Offset(300, 150)),
      anchorAt(c, const Offset(500, 250)),
    ]));
    return c;
  }

  Future<void> mouseDrag(WidgetTester tester, Offset from, Offset by) async {
    final g = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
    await g.moveBy(by);
    await g.up();
    await tester.pumpAndSettle();
  }

  testWidgets('a tap selects the drawing under it, a tap elsewhere clears',
      (tester) async {
    final c = await withLine(tester);
    await click(tester, const Offset(400, 200));
    expect(c.selectedDrawing, 'line');
    await click(tester, const Offset(400, 300));
    expect(c.selectedDrawing, isNull);
  });

  testWidgets('dragging a drawing moves it as one undo step and does not pan',
      (tester) async {
    final c = await withLine(tester);
    final view = c.viewport.value;
    await mouseDrag(tester, const Offset(400, 200), const Offset(40, 30));
    final d = c.drawings.value.byId('line')!;
    expectAt(c, d.anchors[0], const Offset(340, 180));
    expectAt(c, d.anchors[1], const Offset(540, 280));
    expect(c.viewport.value, view);
    expect(c.selectedDrawing, 'line');
    c.undo();
    expectAt(
        c, c.drawings.value.byId('line')!.anchors[0], const Offset(300, 150));
  });

  testWidgets('dragging a handle of the selected drawing moves that anchor',
      (tester) async {
    final c = await withLine(tester);
    c.select('line');
    await mouseDrag(tester, const Offset(300, 150), const Offset(-40, 20));
    final d = c.drawings.value.byId('line')!;
    expectAt(c, d.anchors[0], const Offset(260, 170));
    expectAt(c, d.anchors[1], const Offset(500, 250));
  });

  testWidgets('locked drawings select, but a drag pans', (tester) async {
    final c = await withLine(tester, locked: true);
    final anchors = c.drawings.value.byId('line')!.anchors;
    await click(tester, const Offset(400, 200));
    expect(c.selectedDrawing, 'line');
    final before = c.viewport.value.rightIndex;
    await mouseDrag(tester, const Offset(400, 200), const Offset(80, 0));
    expect(c.viewport.value.rightIndex, lessThan(before));
    expect(c.drawings.value.byId('line')!.anchors, anchors);
  });

  testWidgets('lock all: a drag pans', (tester) async {
    final c = await withLine(tester);
    c.lockAll = true;
    final anchors = c.drawings.value.byId('line')!.anchors;
    await mouseDrag(tester, const Offset(400, 200), const Offset(80, 0));
    expect(c.drawings.value.byId('line')!.anchors, anchors);
  });

  testWidgets('a mouse must be within 8 px', (tester) async {
    final c = await withLine(tester);
    await click(tester, const Offset(400, 212)); // 10.7 px from the line
    expect(c.selectedDrawing, isNull);
  });

  testWidgets('a finger may be 16 px off', (tester) async {
    final c = await withLine(tester);
    await tester.tapAt(const Offset(400, 212));
    expect(c.selectedDrawing, 'line');
  });

  testWidgets('removing the drawing mid-drag does not throw', (tester) async {
    final c = await withLine(tester);
    final g = await tester.startGesture(const Offset(400, 200),
        kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(16, 0));
    c.removeDrawing('line');
    await g.moveBy(const Offset(16, 0));
    await g.up();
    expect(tester.takeException(), isNull);
    expect(c.drawings.value.drawings, isEmpty);
  });

  testWidgets('the topmost drawing wins; hidden ones are not hit',
      (tester) async {
    final c = await withLine(tester);
    c.addDrawing(Drawing(id: 'cross', tool: 'trendLine', anchors: [
      anchorAt(c, const Offset(300, 250)),
      anchorAt(c, const Offset(500, 150)),
    ]));
    await click(tester, const Offset(400, 200));
    expect(c.selectedDrawing, 'cross');
    c.bringToFront('line');
    await click(tester, const Offset(400, 200));
    expect(c.selectedDrawing, 'line');
    for (final id in ['line', 'cross']) {
      c.updateDrawing(c.drawings.value.byId(id)!.copyWith(hidden: true));
    }
    await click(tester, const Offset(430, 140)); // away from the last tap
    await click(tester, const Offset(400, 200));
    expect(c.selectedDrawing, isNull);
  });

  testWidgets('touch: a long press on a drawing opens its menu',
      (tester) async {
    for (final locked in [false, true]) {
      final c = await withLine(tester, locked: locked);
      final menus = <(Offset, String?)>[];
      await tester.pumpWidget(host(TradingChart(
          key: UniqueKey(),
          controller: c,
          onContextMenu: (at, id) => menus.add((at, id)))));
      final view = c.viewport.value;
      final line = c.drawings.value.byId('line');
      var g = await tester.startGesture(const Offset(400, 200));
      await tester.pump(const Duration(milliseconds: 600));
      expect(menus, [(const Offset(400, 200), 'line')]);
      expect(c.crosshair.value, isNull);
      // The finger does nothing more.
      await g.moveBy(const Offset(80, 60));
      await g.up();
      await tester.pumpAndSettle();
      expect(c.viewport.value, view);
      expect(c.drawings.value.byId('line'), same(line));

      // Not when it moved, lifted, or on the empty chart.
      menus.clear();
      g = await tester.startGesture(const Offset(400, 200));
      await g.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 600));
      await g.up();
      await tester.tapAt(const Offset(500, 60));
      await tester.pump(const Duration(milliseconds: 600));
      g = await tester.startGesture(const Offset(300, 60));
      await tester.pump(const Duration(milliseconds: 600));
      await g.up();
      expect(menus, isEmpty);
      expect(c.crosshair.value, isNotNull);
    }
  });

  testWidgets('clone, and copy and paste with the keys', (tester) async {
    final c = await withLine(tester, locked: true);
    final from = c.drawings.value.byId('line')!;
    c.cloneDrawing('line');
    final clone = c.drawings.value.byId(c.selectedDrawing!)!;
    expect(clone.locked, isFalse);
    expectAt(c, clone.anchors[0],
        pixelOf(c, from.anchors[0]) + const Offset(24, 20));
    c.undo();
    expect(c.drawings.value.drawings, hasLength(1));

    Future<void> key(LogicalKeyboardKey k) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(k);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    }

    await click(tester, const Offset(400, 200));
    await tester.pump();
    await key(LogicalKeyboardKey.keyC);
    await key(LogicalKeyboardKey.keyV);
    expect(c.drawings.value.drawings, hasLength(2));
    expect(c.selectedDrawing, isNot('line'));

    // A chart without it: the same times and prices.
    c.setDrawings(const DrawingSet());
    c.pasteDrawing();
    expect(c.drawings.value.drawings.single.anchors, from.anchors);
  });

  testWidgets('pasted on a symbol with other prices, it is in sight',
      (tester) async {
    final c = await withLine(tester);
    final a = c.drawings.value.byId('line')!.anchors;
    final size = pixelOf(c, a[1]) - pixelOf(c, a[0]);
    c.copyDrawing('line');
    final other = TradingChartController()
      ..setBars([
        for (var i = 0; i < 500; i++)
          () {
            final b = sampleBars(500)[i];
            return Bar(
                time: b.time,
                open: b.open * 400,
                high: b.high * 400,
                low: b.low * 400,
                close: b.close * 400,
                volume: b.volume);
          }()
      ]);
    await tester.pumpWidget(host(TradingChart(controller: other)));
    expect(other.canPaste, isTrue);
    other.pasteDrawing();
    final b = other.drawings.value.drawings.single.anchors;
    final p = pixelOf(other, b[0]), q = pixelOf(other, b[1]);
    expect((q - p).dy, closeTo(size.dy, 0.5));
    expect(p.dy, inInclusiveRange(0, 560));
    expect(b[0].time, a[0].time);
  });

  testWidgets('Delete removes the selected drawing, not a locked one',
      (tester) async {
    final c = await withLine(tester, locked: true);
    await click(tester, const Offset(400, 200));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    expect(c.drawings.value.drawings.length, 1);
    c.updateDrawing(c.drawings.value.byId('line')!.copyWith(locked: false));
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    expect(c.drawings.value.drawings, isEmpty);
  });

  testWidgets('Cmd+Z and Ctrl+Z undo, with Shift they redo', (tester) async {
    final c = await withLine(tester);
    await click(tester, const Offset(400, 200));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(c.drawings.value.drawings.length, 1);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(c.drawings.value.drawings, isEmpty);
  });

  testWidgets('Esc cancels the tool, then clears the selection',
      (tester) async {
    final c = await withLine(tester);
    await click(tester, const Offset(400, 200));
    await tester.pump();
    c.startDrawing('polyline');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(c.activeTool, isNull);
    c.select('line');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(c.selectedDrawing, isNull);
  });

  testWidgets('Enter finishes a polyline', (tester) async {
    final c = await pump(tester);
    c.startDrawing('polyline');
    for (final p in const [
      Offset(300, 150),
      Offset(400, 100),
      Offset(500, 200)
    ]) {
      await click(tester, p);
    }
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(c.drawings.value.drawings.single.anchors.length, 3);
  });

  Future<TestGesture> grab(WidgetTester tester) async {
    final g = await tester.startGesture(const Offset(400, 200),
        kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(40, 0));
    return g;
  }

  for (final moved in [false, true]) {
    testWidgets(
        'loading another symbol ${moved ? 'mid-drag' : 'after the press'} '
        'stops the drag', (tester) async {
      final c = await withLine(tester);
      final g = await tester.startGesture(const Offset(400, 200),
          kind: PointerDeviceKind.mouse);
      if (moved) await g.moveBy(const Offset(40, 0));
      final other = DrawingSet([line('line')]);
      c.setDrawings(other);
      await g.moveBy(const Offset(40, 0));
      await g.up();
      expect(c.drawings.value, same(other));
      expect(c.canUndo, isFalse);
    });
  }

  testWidgets('removing the drawing mid-drag: undo goes back in order',
      (tester) async {
    final c = await withLine(tester);
    final before = c.drawings.value.byId('line')!.anchors;
    final g = await grab(tester);
    final dragged = c.drawings.value.byId('line')!.anchors;
    expect(dragged, isNot(before));
    c.removeDrawing('line');
    await g.moveBy(const Offset(16, 0));
    await g.up();
    c.undo();
    expect(c.drawings.value.byId('line')!.anchors, dragged);
    c.undo();
    expect(c.drawings.value.byId('line')!.anchors, before);
  });

  testWidgets('undo mid-drag undoes the drag, and redo brings it back',
      (tester) async {
    final c = await withLine(tester);
    final before = c.drawings.value.byId('line')!.anchors;
    final g = await grab(tester);
    final dragged = c.drawings.value.byId('line')!.anchors;
    c.undo();
    await g.moveBy(const Offset(16, 0));
    await g.up();
    expect(c.drawings.value.byId('line')!.anchors, before);
    expect(c.canRedo, isTrue);
    c.redo();
    expect(c.drawings.value.byId('line')!.anchors, dragged);
  });

  /// Two fingers spread by 80 px, then lifted.
  Future<void> pinch(WidgetTester tester) async {
    final a = await tester.startGesture(const Offset(300, 200), pointer: 11);
    final b = await tester.startGesture(const Offset(400, 200), pointer: 12);
    await b.moveBy(const Offset(40, 0));
    await b.moveBy(const Offset(40, 0));
    await b.up();
    await a.up();
    await tester.pumpAndSettle();
  }

  testWidgets('a pinch before the first anchor zooms and places nothing',
      (tester) async {
    final c = await pump(tester);
    c.startDrawing('horizontalLine');
    final before = c.viewport.value.barSpacing;
    await pinch(tester);
    expect(c.viewport.value.barSpacing, greaterThan(before));
    expect(c.drawings.value.drawings, isEmpty);
    expect(c.activeTool, 'horizontalLine');
  });

  for (final tool in ['trendLine', 'polyline']) {
    testWidgets('a pinch between anchors of a $tool zooms and places nothing',
        (tester) async {
      final c = await pump(tester);
      c.startDrawing(tool);
      await tester.tapAt(const Offset(200, 150));
      final before = c.viewport.value.barSpacing;
      await pinch(tester);
      expect(c.viewport.value.barSpacing, greaterThan(before));
      expect(c.placedAnchors, 1);
      expect(c.drawings.value.drawings, isEmpty);
    });
  }

  testWidgets('a pinch that starts on a drawing zooms', (tester) async {
    final c = await withLine(tester);
    final anchors = c.drawings.value.byId('line')!.anchors;
    final before = c.viewport.value.barSpacing;
    final a = await tester.startGesture(const Offset(400, 200), pointer: 11);
    final b = await tester.startGesture(const Offset(500, 100), pointer: 12);
    await b.moveBy(const Offset(80, 0));
    await b.up();
    await a.up();
    await tester.pumpAndSettle();
    expect(c.viewport.value.barSpacing, greaterThan(before));
    expect(c.drawings.value.byId('line')!.anchors, anchors);
  });

  testWidgets('a second finger during a drawing drag is not a tap',
      (tester) async {
    final c = await withLine(tester);
    final a = await tester.startGesture(const Offset(400, 200), pointer: 11);
    await a.moveBy(const Offset(40, 0));
    final b = await tester.startGesture(const Offset(600, 60), pointer: 12);
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(c.selectedDrawing, 'line');
  });

  testWidgets('moving a drawing keeps the spacing of anchors between bars',
      (tester) async {
    final c = await pump(tester);
    final t = c.bars.time(450);
    final y = c.bars.close(450);
    c.addDrawing(Drawing(id: 'r', tool: 'rectangle', anchors: [
      (time: t + 0.6 * 60000, price: y + 0.5),
      (time: t + 1.4 * 60000, price: y - 0.5),
    ]));
    final from = pixelOf(c, (time: t + 60000, price: y));
    await mouseDrag(tester, from, const Offset(0, 30));
    final a = c.drawings.value.byId('r')!.anchors;
    expect([a[0].time, a[1].time], [t + 0.6 * 60000, t + 1.4 * 60000]);
    expect(a[0].price, lessThan(y + 0.5));
    // Two bars to the right.
    await mouseDrag(tester, from + const Offset(0, 30), const Offset(16, 0));
    final b = c.drawings.value.byId('r')!.anchors;
    expect(b[0].time, closeTo(t + 2.6 * 60000, 1));
    expect(b[1].time, closeTo(t + 3.4 * 60000, 1));
  });

  testWidgets('a mouse can move a handle by one bar', (tester) async {
    final c = await withLine(tester);
    c.select('line');
    await mouseDrag(tester, const Offset(300, 150), const Offset(8, 0));
    expectAt(
        c, c.drawings.value.byId('line')!.anchors[0], const Offset(308, 150));
  });

  testWidgets('swapping the controller mid-drag ends the drag on the old one',
      (tester) async {
    final a = await withLine(tester);
    final before = a.drawings.value.byId('line')!.anchors;
    final b = TradingChartController()..setBars(sampleBars(500));
    final view = b.viewport.value;
    final g = await grab(tester);
    await tester.pumpWidget(host(TradingChart(controller: b)));
    await g.moveBy(const Offset(60, 0));
    await g.up();
    await tester.pumpAndSettle();
    expect(b.viewport.value, view);
    a.undo();
    expect(a.drawings.value.byId('line')!.anchors, before);
    expect(a.canRedo, isTrue);
  });

  testWidgets('removing the chart mid-drag ends the drag', (tester) async {
    final c = await withLine(tester);
    final before = c.drawings.value.byId('line')!.anchors;
    final g = await grab(tester);
    await tester.pumpWidget(host(const SizedBox()));
    // A new drag on a new chart is its own undo step.
    c.beginDrag();
    c.dragDrawing(line('line'));
    c.endDrag();
    c.undo();
    expect(c.drawings.value.byId('line')!.anchors, isNot(before));
    await g.up();
  });

  testWidgets('removing the chart and its controller mid-drag: no throw',
      (tester) async {
    final c = await withLine(tester);
    await tester.pumpWidget(host(_Owner(c)));
    final g = await grab(tester);
    await tester.pumpWidget(host(const SizedBox()));
    await g.moveBy(const Offset(16, 0));
    await g.up();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a handle outside its pane is not grabbed', (tester) async {
    final c = await pump(tester);
    c.moveIndicator('volume', newPane: true);
    await tester.pump();
    const inVolume = Offset(300, 340);
    final d = Drawing(id: 'line', tool: 'trendLine', anchors: [
      anchorAt(c, inVolume), // on the main pane's scale, so below that pane
      anchorAt(c, const Offset(500, 100)),
    ]);
    c.addDrawing(d);
    c.select('line');
    await mouseDrag(tester, inVolume, const Offset(40, 0));
    expect(c.drawings.value.byId('line')!.anchors, d.anchors);
  });

  testWidgets('handles of a drawing not shown on this interval are not hit',
      (tester) async {
    final c = await withLine(tester);
    final d = c.drawings.value
        .byId('line')!
        .copyWith(visibleOn: const [TimeframeRange(TimeframeUnit.days, 1, 5)]);
    c.updateDrawing(d);
    c.select('line');
    await mouseDrag(tester, const Offset(300, 150), const Offset(40, 0));
    expect(c.drawings.value.byId('line')!.anchors, d.anchors);
  });

  testWidgets('a double click does not place two anchors on one spot',
      (tester) async {
    final c = await pump(tester);
    c.startDrawing('trendLine');
    await click(tester, const Offset(300, 150));
    await click(tester, const Offset(301, 151));
    expect(c.placedAnchors, 1);
    expect(c.drawings.value.drawings, isEmpty);
    await click(tester, const Offset(400, 200));
    expect(c.drawings.value.drawings.length, 1);
  });

  testWidgets('a pane-fixed drawing stays put and can be dragged',
      (tester) async {
    final c = await pump(tester);
    c.drawingTools.register(const PinnedTool());
    c.magnet = MagnetMode.strong;
    c.startDrawing('pinned');
    await click(tester, const Offset(101, 50));
    final plot = ChartScene.compute(c, const Size(800, 400)).main.plot;
    Offset place() {
      final a = c.drawings.value.drawings.single.anchors.single;
      return Offset(a.time * plot.width, a.price * plot.height + plot.top);
    }

    expect(
        place(), within<Offset>(distance: 0.01, from: const Offset(101, 50)));
    c.viewport.value = const ChartViewport(barSpacing: 20, rightIndex: 200);
    c.setScale('main', const PriceScaleSettings().manual(1, 2));
    await tester.pump();
    c.select(null);
    await mouseDrag(tester, const Offset(101, 50), const Offset(33, 30));
    expect(
        place(), within<Offset>(distance: 0.01, from: const Offset(134, 80)));
  });

  testWidgets('a tool can store more anchors than it takes clicks',
      (tester) async {
    final c = await pump(tester);
    c.drawingTools.register(const OneClickTool());
    c.startDrawing('oneClick');
    await click(tester, const Offset(300, 150));
    final d = c.drawings.value.drawings.single;
    expect(d.anchors.length, 3);
    expectAt(c, d.anchors[2], const Offset(380, 150));
    c.undo();
    expect(c.drawings.value.drawings, isEmpty);
    c.startDrawing('oneClick');
    expect(
        () => c.placeAnchor((time: 0, price: 1), 'main'), throwsArgumentError);
    expect(c.placing.value, isNull);
    expect(c.activeTool, 'oneClick');
  });

  testWidgets('a tool without handles only moves as a whole', (tester) async {
    final c = await pump(tester);
    c.drawingTools.register(const PlainTool());
    c.addDrawing(Drawing(id: 'p', tool: 'plain', anchors: [
      anchorAt(c, const Offset(300, 150)),
      anchorAt(c, const Offset(500, 250)),
    ]));
    c.select('p');
    await mouseDrag(tester, const Offset(300, 150), const Offset(40, 0));
    final a = c.drawings.value.byId('p')!.anchors;
    expectAt(c, a[0], const Offset(340, 150));
    expectAt(c, a[1], const Offset(540, 250));
  });

  testWidgets('tools format prices like the chart does', (tester) async {
    final c = TradingChartController()..setBars(sampleBars(500));
    final seen = <String>{};
    c.drawingTools.register(PriceProbe(seen));
    c.addDrawing(
        const Drawing(id: 'p', tool: 'probe', anchors: [(time: 0, price: 1)]));
    c.select('p');
    await tester.pumpWidget(
        host(TradingChart(controller: c, priceFormatter: (p) => 'P$p')));
    await click(tester, const Offset(300, 150));
    c.startDrawing('probe');
    c.movePendingAnchor((time: 0, price: 1));
    await tester.pump();
    expect(seen, {'P1.0'});
  });

  Future<TradingChartController> scribbling(WidgetTester tester) async {
    final c = await pump(tester);
    c.drawingTools.register(const ScribbleTool());
    c.startDrawing('scribble');
    return c;
  }

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('freehand (${kind.name}): press, drag, lift is one drawing',
        (tester) async {
      final c = await scribbling(tester);
      c.magnet = MagnetMode.strong;
      final view = c.viewport.value;
      final g = await tester.startGesture(const Offset(300, 150), kind: kind);
      await g.moveBy(const Offset(1, 1)); // under 3 px: no point
      await g.moveBy(const Offset(9, 4));
      await g.moveBy(const Offset(1, 0));
      await g.moveBy(const Offset(30, 20));
      await g.up();
      await tester.pumpAndSettle();
      final d = c.drawings.value.drawings.single;
      expect(d.anchors.length, 3);
      expectAt(c, d.anchors[0], const Offset(300, 150));
      expectAt(c, d.anchors[1], const Offset(310, 155)); // between two bars
      expectAt(c, d.anchors[2], const Offset(341, 175));
      expect(c.viewport.value, view);
      expect(c.activeTool, isNull);
      c.undo();
      expect(c.drawings.value.drawings, isEmpty);
    });
  }

  testWidgets('freehand: a tap makes nothing and keeps the tool',
      (tester) async {
    final c = await scribbling(tester);
    await tester.tapAt(const Offset(300, 150));
    expect(c.placing.value, isNull);
    expect(c.drawings.value.drawings, isEmpty);
    expect(c.activeTool, 'scribble');
  });

  testWidgets('freehand: a second finger drops the stroke and zooms',
      (tester) async {
    final c = await scribbling(tester);
    final before = c.viewport.value.barSpacing;
    final a = await tester.startGesture(const Offset(300, 200), pointer: 11);
    await a.moveBy(const Offset(20, 0));
    expect(c.placing.value, isNotNull);
    final b = await tester.startGesture(const Offset(420, 200), pointer: 12);
    await b.moveBy(const Offset(80, 0));
    await b.up();
    await a.up();
    await tester.pumpAndSettle();
    expect(c.viewport.value.barSpacing, greaterThan(before));
    expect(c.drawings.value.drawings, isEmpty);
    expect(c.placing.value, isNull);
    expect(c.activeTool, 'scribble');
  });

  testWidgets('freehand: Esc mid-stroke drops it', (tester) async {
    final c = await scribbling(tester);
    final g = await tester.startGesture(const Offset(300, 150),
        kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(20, 0));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await g.moveBy(const Offset(20, 0));
    await g.up();
    expect(c.drawings.value.drawings, isEmpty);
    expect(c.placing.value, isNull);
  });

  testWidgets('freehand: at most 2000 points, the last one keeps moving',
      (tester) async {
    final c = await scribbling(tester);
    final g = await tester.startGesture(const Offset(300, 150),
        kind: PointerDeviceKind.mouse);
    for (var i = 1; i <= 2100; i++) {
      await g.moveTo(Offset(300.0 + (i.isOdd ? 5 : 0), 150));
    }
    await g.moveTo(const Offset(400, 200));
    await g.up();
    final anchors = c.drawings.value.drawings.single.anchors;
    expect(anchors.length, 2000);
    expectAt(c, anchors.last, const Offset(400, 200));
  });

  testWidgets('complete runs for open-ended tools: double tap, Enter, stroke',
      (tester) async {
    final c = await pump(tester);
    c.drawingTools.register(const EndsTool());
    Future<void> clicks() async {
      c.startDrawing('ends');
      for (final x in [100.0, 200.0, 300.0]) {
        await click(tester, Offset(x, 100 + x / 4));
        await tester.pump(const Duration(seconds: 1));
      }
    }

    await clicks();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await clicks();
    await click(tester, const Offset(400, 150));
    await click(tester, const Offset(400, 150));
    c.drawingTools.register(const EndsTool(placement: ToolPlacement.freehand));
    c.startDrawing('ends');
    final g = await tester.startGesture(const Offset(300, 150),
        kind: PointerDeviceKind.mouse);
    for (var k = 0; k < 5; k++) {
      await g.moveBy(const Offset(10, 4));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect([for (final d in c.drawings.value.drawings) d.anchors.length],
        [2, 2, 2]);
  });

  testWidgets('right click: tells where, pans and places nothing',
      (tester) async {
    final c = TradingChartController()..setBars(sampleBars(500));
    const size = Size(700, 380);
    final calls = <(Offset, String?)>[];
    await tester.pumpWidget(Padding(
      padding: const EdgeInsets.only(left: 20, top: 10),
      child: host(
          TradingChart(
              controller: c, onContextMenu: (p, id) => calls.add((p, id))),
          size: size),
    ));
    c.addDrawing(Drawing(id: 'line', tool: 'trendLine', locked: true, anchors: [
      anchorAt(c, const Offset(300, 150), size: size),
      anchorAt(c, const Offset(500, 250), size: size),
    ]));
    final view = c.viewport.value;
    Future<void> right(Offset p, [Offset by = Offset.zero]) async {
      final g = await tester.startGesture(p,
          kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
      await g.moveBy(by);
      await g.up();
      await tester.pumpAndSettle();
    }

    await right(const Offset(420, 210), const Offset(80, 0));
    await right(const Offset(420, 310));
    expect(calls,
        [(const Offset(420, 210), 'line'), (const Offset(420, 310), null)]);
    c.startDrawing('trendLine');
    await right(const Offset(420, 310));
    expect(c.placing.value, isNull);
    expect(c.viewport.value, view);
  });

  testWidgets('the crosshair follows a mouse that drags a drawing',
      (tester) async {
    final c = await withLine(tester);
    final g = await tester.startGesture(const Offset(400, 200),
        kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(40, 30));
    expect(c.crosshair.value, const Offset(440, 230));
    await g.up();
  });

  testWidgets('every tool paints its icon', (tester) async {
    final tools = DrawingToolRegistry.standard();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Wrap(children: [
        for (final t in tools.types)
          DrawingToolIcon(tool: tools[t]!, color: 0xFFFFFFFF),
      ]),
    ));
    expect(tester.takeException(), isNull);
    expect(
        tester.getSize(find.byType(DrawingToolIcon).first), const Size(24, 24));
  });

  testWidgets('a line from a high is on that high on smaller bars too',
      (tester) async {
    final small = sampleBars(480);
    List<Bar> joined(int n) => [
          for (var i = 0; i < small.length; i += n)
            Bar(
                time: small[i].time,
                open: small[i].open,
                high: [for (final b in small.skip(i).take(n)) b.high]
                    .reduce(math.max),
                low: [for (final b in small.skip(i).take(n)) b.low]
                    .reduce(math.min),
                close: small[i + n - 1].close)
        ];
    final c = TradingChartController()
      ..interval = const Duration(hours: 1)
      ..setBars(joined(60));
    await tester.pumpWidget(host(TradingChart(controller: c)));
    c.magnet = MagnetMode.strong;
    Offset on(int i) {
      final x = c.viewport.value
          .indexToX(i.toDouble(), 800 - ChartFrame.priceAxisWidth);
      return Offset(x, c.priceToY(c.bars.high(i))!);
    }

    c.startDrawing('trendLine');
    for (final i in [2, 5]) {
      await tester.tapAt(on(i));
      await tester.pump(const Duration(seconds: 1));
    }
    final d = c.drawings.value.drawings.single;
    expect([for (final b in d.anchorBars) b!.high], [true, true]);
    expect(c.drawnAt(d), same(d));

    c
      ..setBars(small)
      ..interval = const Duration(minutes: 1);
    await tester.pump();
    final there = c.drawnAt(d);
    for (final (k, a) in there.anchors.indexed) {
      final i = small.indexWhere((b) => b.time == a.time);
      expect(small[i].high, d.anchors[k].price);
      expect(i ~/ 60, [2, 5][k]);
    }
    expect(c.drawings.value.drawings.single, same(d), reason: 'not changed');
  });
}

final class PriceProbe extends DrawingTool {
  const PriceProbe(this.seen);
  final Set<String> seen;
  @override
  String get type => 'probe';
  @override
  int get anchorCount => 1;
  @override
  List<Shape> build(Drawing d, PaneSpace space) {
    seen.add(space.formatPrice(d.anchors[0].price));
    return const [];
  }
}

/// Shows a chart and disposes its controller when removed.
class _Owner extends StatefulWidget {
  const _Owner(this.c);
  final TradingChartController c;

  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState extends State<_Owner> {
  @override
  void dispose() {
    widget.c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TradingChart(controller: widget.c);
}
