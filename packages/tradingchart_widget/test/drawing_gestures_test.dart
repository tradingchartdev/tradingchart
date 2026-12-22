import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
