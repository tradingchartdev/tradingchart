import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_flutter/tradingchart_flutter.dart';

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

  testWidgets('long press shows the crosshair until release', (tester) async {
    final c = await pump(tester);
    final g = await tester.startGesture(const Offset(300, 120));
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.crosshair.value, const Offset(300, 120));
    await g.moveTo(const Offset(320, 130));
    expect(c.crosshair.value, const Offset(320, 130));
    final right = c.viewport.value.rightIndex;
    await g.up();
    expect(c.crosshair.value, isNull);
    expect(c.viewport.value.rightIndex, right); // no pan while scrubbing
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
}
