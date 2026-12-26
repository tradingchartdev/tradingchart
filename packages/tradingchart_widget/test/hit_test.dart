import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/scene.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

void main() {
  late TradingChartController c;
  late List<String> opened;

  Future<void> pump(WidgetTester tester, {bool callbacks = true}) async {
    opened = [];
    c = TradingChartController()
      ..setBars([
        for (var i = 0; i < 200; i++)
          Bar(
              time: i * 60000,
              open: 100,
              high: 101,
              low: 99,
              close: 100.0 + (i.isEven ? 0.5 : -0.5),
              volume: 10)
      ]);
    // Room above and below the bars.
    c.setScale('main', c.panes.panes.first.scale.manual(90, 110));
    await tester.pumpWidget(host(TradingChart(
        controller: c,
        onSeriesSettings: callbacks ? () => opened.add('bars') : null,
        onIndicatorSettings: callbacks ? opened.add : null,
        onComparedSettings: callbacks ? opened.add : null,
        onDrawingSettings: callbacks ? opened.add : null)));
  }

  Offset at(WidgetTester tester, int bar, double price, [int pane = 0]) {
    final box = tester.renderObject<RenderBox>(find.byType(TradingChart));
    final scene = ChartScene.compute(c, box.size);
    return box.localToGlobal(
        Offset(scene.xOf(bar), scene.panes[pane].price.priceToY(price)));
  }

  Future<List<String>> twice(WidgetTester tester, Offset p) async {
    opened.clear();
    await tester.tapAt(p);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(p);
    await tester.pump(const Duration(milliseconds: 400));
    return [...opened];
  }

  testWidgets('bars of every type', (tester) async {
    await pump(tester);
    for (final type in ChartType.values.where((t) => !t.isBricks)) {
      c.chartType = type;
      await tester.pump();
      expect(await twice(tester, at(tester, 180, 100.5)), ['bars'],
          reason: '$type');
      expect(await twice(tester, at(tester, 180, 106)), isEmpty,
          reason: '$type');
    }
    c.chartType = ChartType.columns;
    await tester.pump();
    expect(await twice(tester, at(tester, 180, 93)), ['bars']);
  });

  testWidgets('elsewhere it goes to the last bar; one tap does nothing',
      (tester) async {
    await pump(tester);
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 150);
    await tester.pump();
    expect(await twice(tester, at(tester, 120, 100)), ['bars']);
    expect(c.viewport.value.rightIndex, 150);
    await tester.tapAt(at(tester, 120, 100));
    await tester.pump(const Duration(milliseconds: 400));
    expect(opened, ['bars'], reason: 'only the double tap');
    expect(await twice(tester, at(tester, 120, 107)), isEmpty);
    expect(c.viewport.value.rightIndex, greaterThan(199));
  });

  testWidgets('without callbacks it always goes to the last bar',
      (tester) async {
    await pump(tester, callbacks: false);
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 150);
    await tester.pump();
    await twice(tester, at(tester, 120, 100));
    expect(c.viewport.value.rightIndex, greaterThan(199));
  });

  testWidgets('indicators: over the bars, in a pane, volume', (tester) async {
    await pump(tester);
    final sma = Sma(5), rsi = Osc(), volume = Volume();
    c
      ..addIndicator(sma)
      ..addIndicator(rsi);
    c.setScale('main', c.panes.panes.first.scale.manual(90, 110));
    await tester.pump();
    expect(await twice(tester, at(tester, 180, 100.1)), [sma.id]);
    final j = c.panes.panes.indexWhere((p) => p.indicatorIds.contains(rsi.id));
    final k = c.indexOfIndicator(rsi.id);
    expect(await twice(tester, at(tester, 180, c.plotValues(k)[0][180], j)),
        [rsi.id]);
    final box = tester.renderObject<RenderBox>(find.byType(TradingChart));
    final plot = ChartScene.compute(c, box.size).main.plot;
    expect(
        await twice(
            tester,
            Offset(at(tester, 180, 100).dx,
                box.localToGlobal(plot.bottomLeft).dy - 10)),
        [volume.id]);
    c.setIndicatorHidden(volume.id, true);
    await tester.pump();
    expect(
        await twice(
            tester,
            Offset(at(tester, 180, 100).dx,
                box.localToGlobal(plot.bottomLeft).dy - 10)),
        isEmpty);
  });

  testWidgets('right click: an indicator, a drawing over it, or the chart',
      (tester) async {
    await pump(tester);
    final sma = Sma(5), menus = <String>[];
    c.addIndicator(sma);
    c.setScale('main', c.panes.panes.first.scale.manual(90, 110));
    await tester.pumpWidget(host(TradingChart(
        controller: c,
        onIndicatorMenu: (_, id) => menus.add(id),
        onContextMenu: (_, id) => menus.add(id ?? 'chart'))));
    Future<void> click(Offset p) => tester.tapAt(p,
        buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await click(at(tester, 180, 100.1));
    await click(at(tester, 180, 107));
    await click(tester.getCenter(find.text(sma.title)));
    c.addDrawing(Drawing(
        id: 'line',
        tool: 'horizontalLine',
        anchors: [(time: c.bars.time(180), price: 100.1)]));
    await click(at(tester, 180, 100.1));
    expect(menus, [sma.id, 'chart', sma.id, 'line']);
  });

  testWidgets('shapes of an indicator: inside a box, under its lines',
      (tester) async {
    await pump(tester);
    final sma = Sma(5);
    c
      ..addIndicator(sma)
      ..addIndicator(Zone(170, 190, 98, 107));
    c.setScale('main', c.panes.panes.first.scale.manual(90, 110));
    await tester.pump();
    expect(await twice(tester, at(tester, 173, 106)), ['zone']);
    expect(await twice(tester, at(tester, 160, 106)), isEmpty);
    expect(await twice(tester, at(tester, 180, 100.1)), [sma.id],
        reason: 'a line in a zone is easier to miss than the zone');
    c.setIndicatorHidden('zone', true);
    await tester.pump();
    expect(await twice(tester, at(tester, 173, 106)), isEmpty);
  });

  testWidgets('what an indicator of another pane draws on the main one',
      (tester) async {
    await pump(tester);
    final zone = Zone(170, 190, 98, 107,
        placement: IndicatorPlacement.pane, drawsOnMain: true);
    c.addIndicator(zone);
    c.setScale('main', c.panes.panes.first.scale.manual(90, 110));
    await tester.pump();
    expect(zone.asked, isNotNull);
    final box = tester.renderObject<RenderBox>(find.byType(TradingChart));
    final scene = ChartScene.compute(c, box.size);
    expect(scene.panes.first.guests, [c.indexOfIndicator('zone')]);
    expect(scene.panes.last.guests, isEmpty);
    final p = Offset(scene.xOf(173), scene.main.price.priceToY(106));
    expect(await twice(tester, p), ['zone']);
    c.setIndicatorHidden('zone', true);
    await tester.pump();
    expect(await twice(tester, p), isEmpty);
  });

  testWidgets('it follows the main pane: below others, alone, or away',
      (tester) async {
    await pump(tester);
    final zone = Zone(170, 190, 98, 107,
        placement: IndicatorPlacement.pane, drawsOnMain: true);
    c.addIndicator(zone);
    c.setScale('main', c.panes.panes.first.scale.manual(90, 110));
    final own = c.panes.panes.last.id;
    ChartScene scene() => ChartScene.compute(
        c, tester.renderObject<RenderBox>(find.byType(TradingChart)).size);
    Offset inZone() =>
        Offset(scene().xOf(173), scene().main.price.priceToY(106));

    c.movePane('main', 1);
    await tester.pump();
    expect(scene().panes.last.pane.id, 'main');
    expect(scene().main.guests, [c.indexOfIndicator('zone')]);
    expect(await twice(tester, inZone()), ['zone']);

    c.maximizePane('main');
    await tester.pump();
    expect(await twice(tester, inZone()), ['zone']);

    c.maximizePane(own);
    zone.asked = null;
    await tester.pump();
    expect(tester.takeException(), isNull);
    final alone = scene().panes.firstWhere((p) => p.pane.id == own);
    expect(await twice(tester, alone.plot.center), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drawings; a double click that ends one opens nothing',
      (tester) async {
    await pump(tester);
    c.startDrawing('horizontalLine');
    expect(await twice(tester, at(tester, 150, 105)), isEmpty);
    final id = c.drawings.value.drawings.single.id;
    expect(await twice(tester, at(tester, 180, 105)), [id]);
  });
}
