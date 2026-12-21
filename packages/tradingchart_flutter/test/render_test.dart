import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_flutter/tradingchart_flutter.dart';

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
}
