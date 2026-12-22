import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/overlay_painter.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

void main() {
  Future<TradingChartController> pump(WidgetTester tester,
      {ChartTheme theme = ChartTheme.dark,
      int bars = 120,
      Size size = const Size(600, 300)}) async {
    final c = TradingChartController(theme: theme);
    if (bars > 0) c.setBars(sampleBars(bars));
    await tester.pumpWidget(host(TradingChart(controller: c), size: size));
    return c;
  }

  testWidgets('dark', (tester) async {
    await pump(tester);
    await expectLater(
        find.byType(TradingChart), matchesGoldenFile('goldens/dark.png'));
  });

  testWidgets('light with EMA and crosshair', (tester) async {
    final c = await pump(tester, theme: ChartTheme.light);
    c.addIndicator(Ema(20));
    c.crosshair.value = const Offset(300, 150);
    await tester.pump();
    await expectLater(find.byType(TradingChart),
        matchesGoldenFile('goldens/light_ema_crosshair.png'));
  });

  testWidgets('compressed', (tester) async {
    final c = await pump(tester, bars: 2000);
    c.viewport.value = const ChartViewport(barSpacing: 1, rightIndex: 1999);
    await tester.pump();
    await expectLater(
        find.byType(TradingChart), matchesGoldenFile('goldens/compressed.png'));
  });

  testWidgets('empty', (tester) async {
    await pump(tester, bars: 0);
    await expectLater(
        find.byType(TradingChart), matchesGoldenFile('goldens/empty.png'));
  });

  testWidgets('zero and tiny sizes do not throw', (tester) async {
    for (final s in [Size.zero, const Size(10, 10), const Size(70, 30)]) {
      final c = await pump(tester, size: s);
      c.crosshair.value = const Offset(5, 5);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('legend shows the hovered bar, else the last bar',
      (tester) async {
    final c = await pump(tester);
    final last = c.bars[c.bars.length - 1];
    expect(find.textContaining('C ${last.close.toStringAsFixed(2)}'),
        findsOneWidget);
    c.crosshair.value = const Offset(10, 100);
    await tester.pump();
    expect(find.textContaining('C ${last.close.toStringAsFixed(2)}'),
        findsNothing);
  });

  testWidgets('custom legend and price formatter', (tester) async {
    final c = TradingChartController()..setBars(sampleBars(10));
    await tester.pumpWidget(host(TradingChart(
      controller: c,
      priceFormatter: (p) => '\$${p.round()}',
      legendBuilder: (context, bar) => Text('custom ${bar!.time}'),
    )));
    expect(find.text('custom ${c.bars[9].time}'), findsOneWidget);
  });

  test('formatCompact', () {
    expect(formatCompact(12.345), '12.35');
    expect(formatCompact(1234), '1.23K');
    expect(formatCompact(-4500000), '-4.50M');
    expect(formatCompact(7e9), '7.00B');
  });

  testWidgets('three panes with crosshair', (tester) async {
    final c = await pump(tester, size: const Size(600, 400));
    c.addIndicator(Osc());
    c.addIndicator(Hist());
    c.crosshair.value = const Offset(300, 260);
    await tester.pump();
    await expectLater(find.byType(TradingChart),
        matchesGoldenFile('goldens/three_panes.png'));
  });

  testWidgets('removing a pane under the crosshair does not throw',
      (tester) async {
    final c = await pump(tester, size: const Size(600, 400));
    c.addIndicator(Osc());
    c.crosshair.value = const Offset(300, 330);
    await tester.pump();
    c.removeIndicator('osc');
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(c.panes.panes.length, 1);
  });

  testWidgets('five panes in a tiny chart do not throw', (tester) async {
    final c = await pump(tester, size: const Size(300, 150));
    for (var i = 0; i < 4; i++) {
      c.addIndicator(Ema(i + 2), newPane: true);
    }
    c.crosshair.value = const Offset(100, 100);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('indicator legend shows values at the hovered bar',
      (tester) async {
    final c = await pump(tester);
    c.addIndicator(Ema(5));
    await tester.pump();
    final last = c.plotValues(1)[0][c.bars.length - 1];
    expect(find.text(last.toStringAsFixed(2)), findsOneWidget);
    expect(find.text('EMA 5'), findsOneWidget);
    expect(find.text('Vol'), findsOneWidget);
  });

  for (final (name, s) in [
    ('log', const PriceScaleSettings(mode: ScaleMode.log)),
    ('percent', const PriceScaleSettings(mode: ScaleMode.percent)),
    ('indexed', const PriceScaleSettings(mode: ScaleMode.indexed)),
    ('inverted', const PriceScaleSettings(inverted: true)),
  ]) {
    testWidgets('scale $name', (tester) async {
      final c = await pump(tester);
      c.setScale('main', s);
      c.crosshair.value = const Offset(300, 150);
      await tester.pump();
      await expectLater(find.byType(TradingChart),
          matchesGoldenFile('goldens/scale_$name.png'));
    });
  }

  for (final type in [
    ChartType.bars,
    ChartType.hollowCandles,
    ChartType.heikinAshi,
    ChartType.columns,
    ChartType.highLow,
  ]) {
    testWidgets('chart type ${type.name}', (tester) async {
      final c = await pump(tester);
      c.chartType = type;
      await tester.pump();
      await expectLater(find.byType(TradingChart),
          matchesGoldenFile('goldens/type_${type.name}.png'));
    });
  }

  testWidgets('heikinAshi legend shows Heikin Ashi values', (tester) async {
    final c = await pump(tester);
    c.chartType = ChartType.heikinAshi;
    await tester.pump();
    final n = c.bars.length - 1;
    expect(find.textContaining('C ${c.seriesBars.close(n).toStringAsFixed(2)}'),
        findsOneWidget);
  });

  for (final type in [
    ChartType.line,
    ChartType.lineWithMarkers,
    ChartType.stepLine,
    ChartType.area,
    ChartType.hlcArea,
    ChartType.baseline,
  ]) {
    testWidgets('chart type ${type.name}', (tester) async {
      final c = await pump(tester);
      c.chartType = type;
      await tester.pump();
      await expectLater(find.byType(TradingChart),
          matchesGoldenFile('goldens/type_${type.name}.png'));
    });
  }

  test('countdownText', () {
    const m = Duration(minutes: 1);
    expect(countdownText(0, m, 23000), '00:37');
    expect(countdownText(0, const Duration(hours: 1), 1000), '59:59');
    expect(countdownText(0, const Duration(days: 1), 1000), '23:59:59');
    expect(countdownText(0, null, 1000), isNull); // interval unknown
    expect(countdownText(0, m, 60000), isNull); // bar is over
    expect(countdownText(0, m, 90000), isNull); // stale data
    expect(countdownText(5000, m, 0), isNull); // bar in the future
  });

  testWidgets('countdown under the last price', (tester) async {
    final c = TradingChartController()..setBars(sampleBars(120));
    final last = c.bars.time(119).toInt();
    await tester.pumpWidget(host(
        TradingChart(
            controller: c,
            clock: () =>
                DateTime.fromMillisecondsSinceEpoch(last + 23000, isUtc: true)),
        size: const Size(600, 300)));
    await expectLater(
        find.byType(TradingChart), matchesGoldenFile('goldens/countdown.png'));
  });

  testWidgets('the countdown ticks without rebuilding or blocking settle',
      (tester) async {
    final c = TradingChartController()..setBars(sampleBars(120));
    var now = c.bars.time(119).toInt() + 1000;
    await tester.pumpWidget(host(TradingChart(
        controller: c,
        clock: () => DateTime.fromMillisecondsSinceEpoch(now, isUtc: true))));
    now += 1000;
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('drawings', (tester) async {
    final c = await pump(tester);
    c.drawingTools.register(const Gizmo());
    c.moveIndicator('volume', newPane: true);
    Anchor at(int i, [double dp = 0]) =>
        (time: c.bars.time(i), price: c.bars.close(i) + dp);
    c.setDrawings(DrawingSet([
      Drawing(
          id: 'trend',
          tool: 'trendLine',
          anchors: [at(65), at(85)],
          style: const DrawingStyle(extendEnd: true)),
      Drawing(
          id: 'h',
          tool: 'horizontalLine',
          anchors: [at(100)],
          style:
              const DrawingStyle(lineColor: 0xFFF2A93B, dash: LineDash.dashed)),
      Drawing(id: 'rect', tool: 'rectangle', anchors: [at(70, 1), at(80, -1)]),
      Drawing(
          id: 'poly',
          tool: 'polyline',
          anchors: [at(88), at(95, 1), at(105)],
          style:
              const DrawingStyle(lineColor: 0xFF1DB98A, dash: LineDash.dotted)),
      Drawing(id: 'gizmo', tool: 'gizmo', anchors: [at(112)]),
      Drawing(
          id: 'vol',
          tool: 'horizontalLine',
          paneId: c.panes.panes[1].id,
          anchors: [(time: c.bars.time(90), price: 500)]),
      Drawing(
          id: 'orphan',
          tool: 'trendLine',
          paneId: 'gone',
          anchors: [at(100, -2), at(115, -2)]),
      Drawing(
          id: 'hidden',
          tool: 'trendLine',
          hidden: true,
          anchors: [at(60, 3), at(119, 3)]),
    ]));
    await tester.pump();
    await expectLater(
        find.byType(TradingChart), matchesGoldenFile('goldens/drawings.png'));
  });

  testWidgets('drawing being placed and selection handles', (tester) async {
    final c = await pump(tester);
    Anchor at(int i, [double dp = 0]) =>
        (time: c.bars.time(i), price: c.bars.close(i) + dp);
    c.addDrawing(Drawing(
        id: 'rect', tool: 'rectangle', anchors: [at(70, 1), at(80, -1)]));
    c.startDrawing('trendLine');
    c.placeAnchor(at(90), 'main');
    c.movePendingAnchor(at(110, 2));
    c.select('rect');
    await tester.pump();
    await expectLater(find.byType(TradingChart),
        matchesGoldenFile('goldens/drawing_overlay.png'));
  });
}
