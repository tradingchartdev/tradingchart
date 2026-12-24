import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/scene.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

const plotWidth = 800 - 64.0;

void main() {
  Future<TradingChartController> pump(WidgetTester tester,
      {Future<void> Function(int)? onNeedHistory}) async {
    final c = TradingChartController()..setBars(sampleBars(500));
    await tester.pumpWidget(
        host(TradingChart(controller: c, onNeedHistory: onNeedHistory)));
    return c;
  }

  Future<void> scroll(WidgetTester tester, Offset delta) async {
    await tester.sendEventToBinding(PointerScrollEvent(
        position: const Offset(400, 200), scrollDelta: delta));
    await tester.pump();
  }

  testWidgets('drag right pans into history', (tester) async {
    final c = await pump(tester);
    final before = c.viewport.value.rightIndex;
    await tester.timedDragFrom(const Offset(400, 200), const Offset(100, 0),
        const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(c.viewport.value.rightIndex, lessThan(before - 9));
  });

  testWidgets('mouse wheel zooms around the pointer', (tester) async {
    final c = await pump(tester);
    final v = c.viewport.value;
    final before = v.xToIndex(400, plotWidth);
    await scroll(tester, const Offset(0, -100));
    final after = c.viewport.value;
    expect(after.barSpacing, greaterThan(v.barSpacing));
    expect(after.xToIndex(400, plotWidth), closeTo(before, 1e-6));
  });

  testWidgets('hover shows the crosshair, leaving hides it', (tester) async {
    final c = await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(100, 100));
    await mouse.moveTo(const Offset(200, 150));
    await tester.pump();
    expect(c.crosshair.value, const Offset(200, 150));
    await mouse.moveTo(const Offset(790, 590)); // outside the chart
    await tester.pump();
    expect(c.crosshair.value, isNull);
    await mouse.removePointer();
  });

  testWidgets('a finger that scrolls or taps leaves no crosshair',
      (tester) async {
    final c = await pump(tester);
    // Browsers report a finger that lifts as one that hovers.
    Future<void> leaves(Offset at) async {
      await tester.sendEventToBinding(
          PointerHoverEvent(kind: PointerDeviceKind.touch, position: at));
      await tester.pumpAndSettle();
      expect(c.crosshair.value, isNull);
    }

    await tester.dragFrom(const Offset(400, 200), const Offset(100, 0));
    await leaves(const Offset(500, 200));
    await tester.tapAt(const Offset(300, 200));
    await leaves(const Offset(300, 200));
  });

  testWidgets('touch: a long press shows the crosshair until the next tap',
      (tester) async {
    final c = await pump(tester);
    var g = await tester.startGesture(const Offset(300, 120));
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.crosshair.value, const Offset(300, 120));
    await g.moveTo(const Offset(320, 130));
    expect(c.crosshair.value, const Offset(320, 130));
    final view = c.viewport.value;
    await g.up();
    expect(c.crosshair.value, const Offset(320, 130));

    // A drag anywhere moves it, so the finger is not over the bar.
    g = await tester.startGesture(const Offset(500, 300));
    await g.moveBy(const Offset(-30, 0));
    await g.moveBy(const Offset(-20, 10));
    await g.up();
    await tester.pumpAndSettle();
    expect(c.crosshair.value, const Offset(270, 140));
    expect(c.viewport.value, view, reason: 'no pan, no fling');
    g = await tester.startGesture(const Offset(300, 300));
    await g.moveBy(const Offset(600, 0));
    await g.up();
    expect(c.crosshair.value!.dx, inInclusiveRange(plotWidth - 1, plotWidth),
        reason: 'it stays on the chart');

    await tester.tapAt(const Offset(500, 300));
    expect(c.crosshair.value, isNull);
    // That was not the first of two taps.
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 100);
    await tester.tapAt(const Offset(500, 300));
    await tester.pump();
    expect(c.viewport.value.rightIndex, 100);
    // And a drag pans again.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.dragFrom(const Offset(300, 200), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(c.viewport.value.rightIndex, lessThan(100));
    expect(c.crosshair.value, isNull);
  });

  testWidgets('touch: two fingers zoom while the crosshair shows',
      (tester) async {
    final c = await pump(tester);
    await tester.longPressAt(const Offset(300, 120));
    final a = await tester.startGesture(const Offset(300, 100), pointer: 11);
    final b = await tester.startGesture(const Offset(400, 100), pointer: 12);
    await b.moveTo(const Offset(500, 100));
    await a.up();
    await b.up();
    expect(c.viewport.value.barSpacing, greaterThan(8));
    expect(c.crosshair.value, const Offset(300, 120));
    c.startDrawing('trendLine');
    await tester.tapAt(const Offset(300, 200));
    expect(c.crosshair.value, isNull, reason: 'now it is about the drawing');
    expect(c.placedAnchors, 1);
  });

  testWidgets('double tap scrolls to the last bar', (tester) async {
    final c = await pump(tester);
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 100);
    await tester.tapAt(const Offset(300, 200));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(300, 200));
    await tester.pump();
    expect(c.viewport.value.rightIndex, 504);
  });

  testWidgets('a pane that takes the whole chart', (tester) async {
    final c = await pump(tester);
    c.addIndicator(Osc());
    await tester.pump();
    final id = c.panes.panes.last.id;
    c.maximizePane(id);
    await tester.pump();
    final chart = tester.getSize(find.byType(TradingChart));
    expect(c.paneAt(const Offset(50, 1)), id);
    expect(c.paneAt(Offset(50, chart.height - 30)), id);
    expect(find.text('↑'), findsNothing);
    c.crosshair.value = const Offset(50, 50);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(() => c.maximizePane('nope'), throwsArgumentError);

    c.undo(); // its pane closes
    await tester.pump();
    expect(c.maximizedPane, isNull);
    c.maximizePane(PaneLayout.mainId);
    c.addIndicator(Osc()); // a new pane has to be seen
    expect(c.maximizedPane, isNull);
  });

  testWidgets('scrolling near the oldest bar loads history once at a time',
      (tester) async {
    var calls = 0;
    late TradingChartController c;
    final older = sampleBars(600)
        .sublist(0, 100)
        .map((b) => Bar(
            time: b.time - 600 * 60000,
            open: b.open,
            high: b.high,
            low: b.low,
            close: b.close,
            volume: b.volume))
        .toList();
    c = await pump(tester, onNeedHistory: (oldest) async {
      calls++;
      expect(oldest, c.bars.time(0).toInt());
      c.prependBars(older);
    });
    await scroll(tester, const Offset(-4000, 0));
    expect(calls, 1);
    expect(c.bars.length, 600);
  });

  testWidgets('empty history stops calls until setBars', (tester) async {
    var calls = 0;
    final c = await pump(tester, onNeedHistory: (_) async => calls++);
    await scroll(tester, const Offset(-4000, 0));
    await scroll(tester, const Offset(-10, 0));
    expect(calls, 1);
    c.setBars(sampleBars(500));
    await tester.pump();
    await scroll(tester, const Offset(-4000, 0));
    expect(calls, 2);
  });

  testWidgets('a failing history call is reported and retried after a pause',
      (tester) async {
    var calls = 0;
    await pump(tester, onNeedHistory: (_) async {
      calls++;
      throw StateError('offline');
    });
    await scroll(tester, const Offset(-4000, 0));
    expect(tester.takeException(), isA<StateError>());
    await scroll(tester, const Offset(-10, 0));
    expect(calls, 1); // no retry on every move
    await tester.pump(const Duration(seconds: 3));
    await scroll(tester, const Offset(-10, 0));
    expect(tester.takeException(), isA<StateError>());
    expect(calls, 2);
  });

  testWidgets('history works again after swapping in a new controller',
      (tester) async {
    var calls = 0;
    Future<void> none(int oldest) async => calls++;
    final a = TradingChartController()..setBars(sampleBars(500));
    await tester
        .pumpWidget(host(TradingChart(controller: a, onNeedHistory: none)));
    await scroll(tester, const Offset(-4000, 0));
    expect(calls, 1);
    final b = TradingChartController()..setBars(sampleBars(500));
    await tester
        .pumpWidget(host(TradingChart(controller: b, onNeedHistory: none)));
    await scroll(tester, const Offset(-4000, 0));
    expect(calls, 2);
  });

  testWidgets('empty history during live ticks still counts as exhausted',
      (tester) async {
    var calls = 0;
    late TradingChartController c;
    c = await pump(tester, onNeedHistory: (_) async {
      calls++;
      final last = c.bars[c.bars.length - 1];
      c.updateLast(
          Bar(time: last.time + 60000, open: 1, high: 1, low: 1, close: 1));
    });
    await scroll(tester, const Offset(-4000, 0));
    await scroll(tester, const Offset(-10, 0));
    expect(calls, 1);
  });

  testWidgets('panning does not rebuild the legend', (tester) async {
    var builds = 0;
    final c = TradingChartController()..setBars(sampleBars(500));
    await tester.pumpWidget(host(TradingChart(
      controller: c,
      legendBuilder: (context, bar) {
        builds++;
        return const SizedBox();
      },
    )));
    final before = builds;
    await scroll(tester, const Offset(-50, 0));
    await scroll(tester, const Offset(-50, 0));
    expect(builds, before);
  });

  testWidgets('mouse wheel over the chart does not scroll the page',
      (tester) async {
    final c = TradingChartController()..setBars(sampleBars(500));
    final page = ScrollController();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: SingleChildScrollView(
        controller: page,
        child: Column(children: [
          SizedBox(width: 800, height: 400, child: TradingChart(controller: c)),
          const SizedBox(height: 2000),
        ]),
      ),
    ));
    final spacing = c.viewport.value.barSpacing;
    await scroll(tester, const Offset(0, 100));
    expect(page.offset, 0);
    expect(c.viewport.value.barSpacing, isNot(spacing));
  });

  testWidgets('dragging a divider resizes the two panes, not the view',
      (tester) async {
    final c = await pump(tester);
    c.moveIndicator('volume', newPane: true);
    await tester.pump();
    final v = c.viewport.value;
    // 800 x 400: 370 px of panes split 1 : 0.35, divider centre below main.
    const y = 370 / 1.35 + 3;
    await tester.timedDragFrom(const Offset(300, y), const Offset(0, -50),
        const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final w = [for (final p in c.panes.panes) p.weight];
    expect(w[0] / (w[0] + w[1]) * 370, closeTo(370 / 1.35 - 50, 2));
    expect(c.viewport.value, v);
  });

  testWidgets('a divider can be grabbed next to it, by a finger further away',
      (tester) async {
    final c = await pump(tester);
    c.moveIndicator('volume', newPane: true);
    await tester.pump();
    const y = 370 / 1.35 + 3;
    Future<bool> moves(double away, PointerDeviceKind kind) async {
      final before = c.panes.main.weight;
      final g = await tester.startGesture(Offset(300, y - away), kind: kind);
      await g.moveBy(const Offset(0, -20));
      final moved = c.panes.main.weight != before;
      await g.up();
      await tester.pumpAndSettle();
      c.resizePanes({'main': 1, c.panes.panes.last.id: 0.35});
      await tester.pump();
      return moved;
    }

    expect(await moves(5, PointerDeviceKind.mouse), isTrue);
    expect(await moves(11, PointerDeviceKind.mouse), isFalse);
    expect(await moves(11, PointerDeviceKind.touch), isTrue);
    expect(await moves(16, PointerDeviceKind.touch), isFalse);
  });

  testWidgets('only an indicator with something to edit has the button',
      (tester) async {
    final c = TradingChartController()
      ..setBars(sampleBars(100))
      ..addIndicator(Osc());
    addTearDown(c.dispose);
    final edited = <String>[];
    await tester.pumpWidget(host(TradingChart(
        controller: c,
        onIndicatorEdit: (i) => i is Osc ? () => edited.add(i.id) : null)));
    await tester.tap(find.text('{ }'));
    expect(edited, ['osc']);
    await tester.pumpWidget(host(TradingChart(controller: c)));
    expect(find.text('{ }'), findsNothing);
  });

  testWidgets('legend buttons hide, remove, open settings and move panes',
      (tester) async {
    final c = TradingChartController()..setBars(sampleBars(100));
    String? settings;
    await tester.pumpWidget(host(TradingChart(
        controller: c, onIndicatorSettings: (id) => settings = id)));
    await tester.tap(find.text('◉'));
    await tester.pump();
    expect(c.panes.main.hidden, {'volume'});
    await tester.tap(find.text('⚙'));
    expect(settings, 'volume');
    c.addIndicator(Osc());
    await tester.pump();
    await tester.tap(find.text('↑'));
    await tester.pump();
    expect(c.panes.panes.first.id, 'pane_1');
    await tester.tap(find.text('✕').first);
    await tester.pump();
    expect(c.indexOfIndicator('osc'), -1);
    expect(c.panes.panes.length, 1);
  });

  testWidgets('a second finger does not move a divider being dragged',
      (tester) async {
    final c = await pump(tester);
    c.moveIndicator('volume', newPane: true);
    await tester.pump();
    const y = 370 / 1.35 + 3;
    final a = await tester.startGesture(const Offset(300, y));
    await a.moveBy(const Offset(0, -20));
    final w = c.panes.main.weight;
    final b = await tester.startGesture(const Offset(500, 50));
    await b.moveBy(const Offset(0, 30));
    expect(c.panes.main.weight, w);
    await a.up();
    await b.up();
  });

  testWidgets('panes closing during a divider drag do not throw',
      (tester) async {
    final c = await pump(tester);
    c.moveIndicator('volume', newPane: true);
    await tester.pump();
    const y = 370 / 1.35 + 3;
    final a = await tester.startGesture(const Offset(300, y));
    c.removeIndicator('volume');
    await tester.pump();
    await a.moveBy(const Offset(0, -20));
    await a.up();
    expect(tester.takeException(), isNull);
  });

  testWidgets('double tap on a legend button does not jump to the last bar',
      (tester) async {
    final c = TradingChartController()..setBars(sampleBars(500));
    var opened = 0;
    await tester.pumpWidget(host(
        TradingChart(controller: c, onIndicatorSettings: (_) => opened++)));
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 100);
    await tester.pump();
    await tester.tap(find.text('⚙'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('⚙'));
    await tester.pump();
    expect(opened, 2);
    expect(c.viewport.value.rightIndex, 100);
  });

  testWidgets('a drag moves the chart freely, up and down too', (tester) async {
    final c = await pump(tester);
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 300);
    double y(double price) =>
        ChartScene.compute(c, const Size(800, 400)).main.price.priceToY(price);
    final price = c.bars.close(290);
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      c.setScale('main', c.panes.main.scale.automatic);
      final g = await tester.startGesture(const Offset(400, 150), kind: kind);
      await g.moveBy(const Offset(10, 30));
      expect(c.panes.main.scale.auto, isTrue, reason: 'no jump at the start');
      await g.moveBy(const Offset(0, 1));
      final from = y(price), right = c.viewport.value.rightIndex;
      await g.moveBy(const Offset(16, 40));
      expect(y(price), closeTo(from + 40, 1e-6), reason: '$kind');
      expect(c.viewport.value.rightIndex, closeTo(right - 2, 1e-9));
      await g.moveBy(const Offset(0, -90));
      expect(y(price), closeTo(from - 50, 1e-6));
      await g.up();
      await tester.pumpAndSettle();
      expect(c.panes.main.scale.auto, isFalse);
    }
  });

  testWidgets('a scroll that is not quite level keeps the scale automatic',
      (tester) async {
    final c = await pump(tester);
    final g = await tester.startGesture(const Offset(200, 150));
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(15, 2));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(c.panes.main.scale.auto, isTrue);
    // Nor does one finger that stays after a pinch.
    final a = await tester.startGesture(const Offset(300, 100), pointer: 11);
    final b = await tester.startGesture(const Offset(400, 100), pointer: 12);
    await b.moveTo(const Offset(500, 160));
    await a.up();
    await b.moveBy(const Offset(4, 4));
    await b.up();
    await tester.pumpAndSettle();
    expect(c.panes.main.scale.auto, isTrue);
  });

  testWidgets('dragging the price axis stretches it; double tap resets',
      (tester) async {
    final c = await pump(tester);
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 100);
    await tester.pump();
    final v = c.viewport.value;
    final before = ChartScene.compute(c, const Size(800, 400)).main.price;
    await tester.dragFrom(const Offset(770, 150), const Offset(0, 100));
    await tester.pump();
    final s = c.panes.main.scale;
    expect(s.auto, isFalse);
    expect(s.max! - s.min!, greaterThan(before.max - before.min));
    expect(c.viewport.value, v); // the drag did not pan
    await tester.dragFrom(const Offset(770, 150), const Offset(0, -200));
    await tester.pump();
    final t = c.panes.main.scale;
    expect(t.max! - t.min!, lessThan(before.max - before.min));
    await tester.tapAt(const Offset(770, 150));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(770, 150));
    await tester.pump();
    expect(c.panes.main.scale.auto, isTrue);
    expect(c.viewport.value, v); // no jump to the last bar
  });

  testWidgets('a locked scale stays through every gesture and other bars',
      (tester) async {
    final c = await pump(tester);
    c.addIndicator(Sma(14), newPane: true);
    await tester.pump();
    final id = c.panes.panes.last.id;
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 100);
    await tester.pump();
    PriceScaleSettings scale() => c.panes.panes.last.scale;
    final shown = ChartScene.compute(c, const Size(800, 400)).panes.last.price;
    await tester
        .tap(find.byWidgetPredicate((w) => w is LegendPadlock && !w.locked));
    await tester.pump();
    expect((scale().locked, scale().min, scale().max),
        (true, shown.min, shown.max));

    await tester.dragFrom(const Offset(770, 340), const Offset(0, 40));
    await tester.timedDragFrom(const Offset(400, 320), const Offset(30, 60),
        const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(c.viewport.value.rightIndex, lessThan(100), reason: 'it still pans');
    await tester.tapAt(const Offset(770, 340));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(770, 340));
    c
      ..setBars(sampleBars(50, seed: 5))
      ..fitScales();
    await tester.pump();
    expect((scale().locked, scale().min, scale().max),
        (true, shown.min, shown.max));

    await tester
        .tap(find.byWidgetPredicate((w) => w is LegendPadlock && w.locked));
    await tester.pump();
    expect(
        (scale().locked, scale().auto, scale().min), (false, false, shown.min));
    c.fitScales();
    expect(c.panes.panes.last.id, id);
    expect(scale().auto, isTrue);
  });

  testWidgets('locked prices stay for the same symbol only', (tester) async {
    final c = await pump(tester);
    expect(find.byType(LegendPadlock), findsNothing);
    c.lockScale(PaneLayout.mainId, true);
    await tester.pump();
    c.fitScales(sameSymbol: true);
    expect(c.panes.main.scale.locked, isTrue);
    expect(find.byType(LegendPadlock), findsOneWidget);
    c.fitScales();
    expect(c.panes.main.scale.auto, isTrue);
    // Each compared symbol needs room, not only the first.
    for (final id in ['a', 'b']) {
      c.lockScale(PaneLayout.mainId, true);
      expect(c.panes.main.scale.locked, isTrue);
      c.addCompared(ComparedSeries(id: id, color: 0xFFE8710A));
      expect(c.panes.main.scale.auto, isTrue);
      await tester.pump();
    }
  });

  testWidgets('paneAt, and a lock without a chart does nothing',
      (tester) async {
    final c = await pump(tester);
    c.addIndicator(Sma(14), newPane: true);
    await tester.pump();
    expect(c.paneAt(const Offset(100, 50)), PaneLayout.mainId);
    expect(c.paneAt(const Offset(770, 340)), c.panes.panes.last.id);
    expect(c.paneAt(const Offset(100, 398)), isNull, reason: 'the time axis');
    final alone = TradingChartController();
    alone.lockScale(PaneLayout.mainId, true);
    expect(alone.panes.main.scale.auto, isTrue);
    expect(alone.paneAt(Offset.zero), isNull);
  });

  testWidgets('a pane closing during an axis drag does not throw',
      (tester) async {
    final c = await pump(tester);
    c.moveIndicator('volume', newPane: true);
    await tester.pump();
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 100);
    final a = await tester.startGesture(const Offset(770, 330));
    c.removeIndicator('volume');
    await tester.pump();
    await a.moveBy(const Offset(0, 40));
    await a.moveBy(const Offset(-60, 40));
    await a.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(c.panes.main.scale.auto, isTrue);
    expect(c.viewport.value.rightIndex, 100); // the orphaned drag never pans
  });

  test('axisAt finds the pane whose price axis holds a point', () {
    final c = TradingChartController()..moveIndicator('volume', newPane: true);
    final f = ChartScene.compute(c, const Size(800, 400)).frame;
    expect(f.axisAt(const Offset(770, 10)), 0);
    expect(f.axisAt(const Offset(770, 330)), 1);
    expect(f.axisAt(const Offset(300, 10)), isNull);
    expect(f.axisAt(const Offset(770, 390)), isNull); // time axis
  });

  testWidgets('panes closing during a divider drag do not pan the chart',
      (tester) async {
    final c = await pump(tester);
    c.moveIndicator('volume', newPane: true);
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 100);
    await tester.pump();
    const y = 370 / 1.35 + 3;
    final a = await tester.startGesture(const Offset(300, y));
    c.removeIndicator('volume');
    await tester.pump();
    await a.moveBy(const Offset(0, -20));
    await a.moveBy(const Offset(-60, 0));
    await a.up();
    await tester.pumpAndSettle();
    expect(c.viewport.value.rightIndex, 100);
  });
}
