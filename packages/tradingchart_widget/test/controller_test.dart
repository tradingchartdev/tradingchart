import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

Bar at(int t, double c) =>
    Bar(time: t, open: c, high: c, low: c, close: c, volume: 1);

void main() {
  test('setBars follows the last bar and bumps epoch', () {
    final c = TradingChartController()..setBars(sampleBars(100));
    expect(c.viewport.value.rightIndex, 104);
    expect(c.epoch, 1);
  });

  test('updateLast replaces same time, appends newer and follows', () {
    final c = TradingChartController()..setBars([at(0, 1), at(60, 2)]);
    c.updateLast(at(60, 3));
    expect((c.bars.length, c.bars.close(1)), (2, 3.0));
    final r = c.viewport.value.rightIndex;
    c.updateLast(at(120, 4));
    expect(c.bars.length, 3);
    expect(c.viewport.value.rightIndex, r + 1);
  });

  test('updateLast does not move a view scrolled into history', () {
    final c = TradingChartController()..setBars(sampleBars(100));
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 10);
    c.updateLast(at(sampleBars(100).last.time + 60000, 1));
    expect(c.viewport.value.rightIndex, 10);
  });

  test('updateLast on empty chart starts and follows', () {
    final c = TradingChartController();
    c.updateLast(at(0, 5));
    expect(c.bars.length, 1);
    expect(c.viewport.value.rightIndex, 5);
    expect(c.priceRange.query(0, 0), (low: 5.0, high: 5.0));
  });

  test('updateLast with an older time throws and changes nothing', () {
    final c = TradingChartController()..setBars([at(0, 1), at(60, 2)]);
    expect(() => c.updateLast(at(30, 9)), throwsArgumentError);
    expect(c.bars.length, 2);
  });

  test('prependBars keeps the same bars on screen', () {
    final all = sampleBars(300);
    final c = TradingChartController()..setBars(all.sublist(100));
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 50);
    final timeAtRight = c.bars.time(50);
    c.prependBars(all.sublist(0, 100));
    expect(c.viewport.value.rightIndex, 150);
    expect(c.bars.time(150), timeAtRight);
  });

  test('indicators compute, update live and can be removed', () {
    final c = TradingChartController(volume: false)
      ..setBars([at(0, 1), at(60, 2), at(120, 3)]);
    c.addIndicator(Sma(2));
    expect(c.indicatorCount, 1);
    expect(c.plotValues(0)[0][2], 2.5);
    c.updateLast(at(120, 5));
    expect(c.plotValues(0)[0][2], 3.5);
    c.updateLast(at(180, 7));
    expect(c.plotValues(0)[0][3], 6);
    expect(c.plotRange(0, 0).query(0, 3).high, 6);
    expect(() => c.addIndicator(Sma(2)), throwsArgumentError);
    c.removeIndicator('sma_2_close');
    expect(c.indicatorCount, 0);
  });

  test('indicator buffers grow with many live bars', () {
    final c = TradingChartController(volume: false)..setBars([at(0, 1)]);
    c.addIndicator(Ema(3));
    for (var t = 1; t < 1000; t++) {
      c.updateLast(at(t * 60, t.toDouble()));
    }
    expect(c.plotValues(0)[0][999], closeTo(998, 1e-6));
  });

  test('plotValues has one value per bar', () {
    final c = TradingChartController(volume: false)
      ..setBars([at(0, 1), at(60, 2), at(120, 3)]);
    c.addIndicator(Sma(2));
    expect(c.plotValues(0)[0].length, 3);
    c.updateLast(at(180, 4));
    expect(c.plotValues(0)[0].length, 4);
  });

  test('template round trip', () {
    final c = TradingChartController(volume: false)..setBars(sampleBars(50));
    c.addIndicator(Ema(20));
    c.theme = ChartTheme.light;
    final other = TradingChartController(volume: false)
      ..setBars(sampleBars(50));
    other.applyTemplate(c.template);
    expect(other.theme, ChartTheme.light);
    expect(other.indicatorAt(0).id, 'ema_20_close');
    expect(
        () => other.applyTemplate(ChartTemplate(
            theme: ChartTheme.dark, indicators: [Sma(2), Sma(2)])),
        throwsArgumentError);
    expect(other.indicatorAt(0).id, 'ema_20_close');
  });

  test('notifies listeners on data changes', () {
    final c = TradingChartController();
    var n = 0;
    c.addListener(() => n++);
    c.setBars([at(0, 1)]);
    c.updateLast(at(0, 2));
    c.theme = ChartTheme.light;
    expect(n, 3);
  });

  test('bad precision throws', () {
    expect(
        () => TradingChartController(pricePrecision: -1), throwsArgumentError);
  });

  List<List<String>> layout(TradingChartController c) =>
      [for (final p in c.panes.panes) p.indicatorIds];

  test('volume is on the main pane by default', () {
    final c = TradingChartController()..setBars(sampleBars(10));
    expect(layout(c), [
      ['volume']
    ]);
    expect(c.plotValues(0)[0][3], c.bars.volume(3));
    expect(TradingChartController(volume: false).indicatorCount, 0);
  });

  test('pane indicators open panes, stack, move and close', () {
    final c = TradingChartController()..setBars(sampleBars(10));
    c.addIndicator(Osc());
    c.addIndicator(Hist(), pane: 'pane_1');
    c.addIndicator(Ema(5), newPane: true);
    expect(layout(c), [
      ['volume'],
      ['osc', 'hist'],
      ['ema_5_close']
    ]);
    c.moveIndicator('ema_5_close', toPane: 'main');
    c.moveIndicator('volume', newPane: true);
    expect(layout(c), [
      ['ema_5_close'],
      ['osc', 'hist'],
      ['volume']
    ]);
    c.removeIndicator('osc');
    c.removeIndicator('hist');
    expect(layout(c), [
      ['ema_5_close'],
      ['volume']
    ]);
    c.movePane('main', 1);
    expect(c.panes.panes.last.id, 'main');
    c.resizePanes({'main': 3});
    expect(c.panes.main.weight, 3);
    c.setIndicatorHidden('volume', true);
    expect(c.panes.panes.first.hidden, {'volume'});
  });

  test('bad pane arguments throw and change nothing', () {
    final c = TradingChartController()..setBars(sampleBars(10));
    expect(() => c.addIndicator(Osc(), pane: 'nope'), throwsArgumentError);
    expect(c.indicatorCount, 1);
    expect(() => c.moveIndicator('volume'), throwsArgumentError);
    expect(() => c.moveIndicator('ghost', newPane: true), throwsArgumentError);
    expect(() => c.resizePanes({'main': -1}), throwsArgumentError);
    expect(layout(c), [
      ['volume']
    ]);
  });

  test('template keeps panes; mismatched panes are rejected', () {
    final c = TradingChartController()..setBars(sampleBars(10));
    c.addIndicator(Ema(5));
    c.moveIndicator('volume', newPane: true);
    final other = TradingChartController()..setBars(sampleBars(10));
    other.applyTemplate(c.template);
    expect(layout(other), [
      ['ema_5_close'],
      ['volume']
    ]);
    final bad = ChartTemplate(
        theme: ChartTheme.dark,
        indicators: [Ema(5)],
        panes: const PaneLayout().withIndicator('ema_9_close', pane: 'main'));
    expect(() => other.applyTemplate(bad), throwsArgumentError);
    expect(layout(other), [
      ['ema_5_close'],
      ['volume']
    ]);
  });

  test('fills and levels pointing outside the indicator are rejected', () {
    final c = TradingChartController()..setBars(sampleBars(10));
    expect(() => c.addIndicator(BadFill()), throwsArgumentError);
    expect(c.indicatorCount, 1);
    expect(
        () => c.applyTemplate(
            ChartTemplate(theme: ChartTheme.dark, indicators: [BadFill()])),
        throwsArgumentError);
    expect(c.indicatorAt(0).id, 'volume');
  });

  test('heikinAshi: drawn bars and autoscale follow it, live too', () {
    final c = TradingChartController()..setBars(sampleBars(30));
    expect(identical(c.seriesBars, c.bars), isTrue);
    c.chartType = ChartType.heikinAshi;
    expect(c.seriesBars.close(29), HeikinAshi(c.bars).close(29));
    c.updateLast(Bar(
        time: c.bars[29].time + 60000, open: 1, high: 300, low: 1, close: 2));
    expect(c.seriesBars.length, 31);
    expect(c.seriesBars.close(30), HeikinAshi(c.bars).close(30));
    expect(c.priceRange.query(0, 30).high, 300);
    c.prependBars([
      Bar(time: c.bars[0].time - 60000, open: 1, high: 1, low: 1, close: 1)
    ]);
    expect(c.seriesBars.length, 32);
    expect(c.seriesBars.open(1), HeikinAshi(c.bars).open(1));
    c.chartType = ChartType.candles;
    expect(identical(c.seriesBars, c.bars), isTrue);
  });

  test('line types autoscale on closes', () {
    final c = TradingChartController()..setBars(sampleBars(30));
    final closes = [for (var i = 0; i < 30; i++) c.bars.close(i)];
    c.chartType = ChartType.line;
    expect(c.priceRange.query(0, 29), (
      low: closes.reduce((a, b) => a < b ? a : b),
      high: closes.reduce((a, b) => a > b ? a : b),
    ));
    c.updateLast(at(c.bars[29].time + 60000, 500));
    expect(c.priceRange.query(0, 30).high, 500);
    c.chartType = ChartType.candles;
    expect(c.priceRange.query(0, 29).high,
        greaterThan(closes.reduce((a, b) => a > b ? a : b)));
  });

  test('interval: guessed from the last bars, settable, validated', () {
    final c = TradingChartController();
    expect(c.interval, isNull);
    c.setBars([at(0, 1)]);
    expect(c.interval, isNull);
    c.setBars([at(0, 1), at(120000, 1), at(180000, 1)]);
    expect(c.interval, const Duration(minutes: 1));
    c.interval = const Duration(hours: 1);
    expect(c.interval, const Duration(hours: 1));
    expect(() => c.interval = Duration.zero, throwsArgumentError);
    c.interval = null;
    expect(c.interval, const Duration(minutes: 1));
  });

  test('setScale stores per pane and rejects bad input unchanged', () {
    final c = TradingChartController();
    c.setScale('main', const PriceScaleSettings(mode: ScaleMode.log));
    expect(c.panes.main.scale.mode, ScaleMode.log);
    expect(() => c.setScale('main', const PriceScaleSettings(auto: false)),
        throwsArgumentError);
    expect(() => c.setScale('nope', const PriceScaleSettings()),
        throwsArgumentError);
    expect(c.panes.main.scale.mode, ScaleMode.log);
  });

  test('template carries chartType and pane scales', () {
    final c = TradingChartController()..setBars(sampleBars(10));
    c.chartType = ChartType.heikinAshi;
    c.setScale('main', const PriceScaleSettings(mode: ScaleMode.percent));
    final d = TradingChartController()..setBars(sampleBars(10));
    d.applyTemplate(c.template);
    expect(d.chartType, ChartType.heikinAshi);
    expect(d.panes.main.scale.mode, ScaleMode.percent);
    expect(d.seriesBars.close(9), HeikinAshi(d.bars).close(9));
    final bad = ChartTemplate(
        theme: ChartTheme.dark,
        panes: const PaneLayout(
            [Pane(id: 'main', scale: PriceScaleSettings(auto: false))]));
    expect(() => d.applyTemplate(bad), throwsArgumentError);
    expect(d.chartType, ChartType.heikinAshi);
  });

  test('replaceIndicator keeps pane, place and hidden state', () {
    final c = TradingChartController()..setBars(sampleBars(80));
    c
      ..addIndicator(Ema(20))
      ..addIndicator(Sma(50))
      ..setIndicatorHidden('ema_20_close', true)
      ..replaceIndicator('ema_20_close', Ema(50));
    expect(layout(c), [
      ['volume', 'ema_50_close', 'sma_50_close']
    ]);
    expect(c.panes.main.hidden, {'ema_50_close'});
    final k = c.indexOfIndicator('ema_50_close');
    expect(c.plotValues(k)[0][79].isFinite, isTrue);
    c.replaceIndicator('ema_50_close', Ema(50, color: 0xFF00FF00)); // same id
    expect((c.indicatorAt(k) as Ema).color, 0xFF00FF00);
    final before = c.panes;
    expect(
        () => c.replaceIndicator('ema_50_close', Sma(50)), throwsArgumentError);
    expect(() => c.replaceIndicator('nope', Ema(3)), throwsArgumentError);
    expect(c.panes, same(before));
    c.moveIndicator('sma_50_close', toPane: 'main', index: 0);
    expect(layout(c).first.first, 'sma_50_close');
  });

  test('hidden arrays survive ticks, new bars and growth', () {
    final all = sampleBars(700);
    final x = FakeIndicator(const [LinePlot(name: 'a', color: 1)],
        values: (p, i) => i.toDouble(), hiddenCount: 2);
    final c = TradingChartController()
      ..setBars(all.sublist(0, 100))
      ..addIndicator(x);
    expect(x.hidden, [100, 100]);
    c.updateLast(all[99]);
    expect(x.hidden, [100, 100]);
    for (final b in all.skip(100)) {
      c.updateLast(b);
    }
    expect(x.hidden, [700, 700]);
    final k = c.indexOfIndicator('fake');
    expect(c.plotValues(k).length, 1);
    expect(c.plotRange(k, 0).query(0, 699), (low: 0, high: 699));
  });

  test('a fill between plots of different shift is refused', () {
    final c = TradingChartController()..setBars(sampleBars(10));
    final bad = FakeIndicator(
        const [
          LinePlot(name: 'a', color: 1, shift: 5),
          LinePlot(name: 'b', color: 1),
        ],
        values: (p, i) => 1,
        fills: const [PlotFill.plots(0, 1, color: 1)]);
    expect(() => c.addIndicator(bad), throwsArgumentError);
    expect(c.indexOfIndicator('fake'), -1);
  });

  group('undo of indicators', () {
    late TradingChartController c;
    setUp(() => c = TradingChartController(volume: false));
    tearDown(() => c.dispose());
    List<String> on() =>
        [for (var k = 0; k < c.indicatorCount; k++) c.indicatorAt(k).id];

    test('a removed one comes back where it was, as it was', () {
      c
        ..setBars(sampleBars(5))
        ..addIndicator(Sma(3), newPane: true)
        ..addIndicator(Ema(3), pane: c.panes.panes.last.id)
        ..addIndicator(Sma(2), newPane: true)
        ..setIndicatorHidden('sma_3_close', true)
        ..resizePanes({c.panes.panes[1].id: 0.7});
      final before = jsonEncode(c.template.toJson()), order = on();
      c.removeIndicator('sma_3_close');
      c.undo();
      expect(jsonEncode(c.template.toJson()), before);
      expect(on(), order);
      // Its pane closes, and comes back under its own id for its drawings.
      c
        ..removeIndicator('ema_3_close')
        ..removeIndicator('sma_3_close');
      expect(c.panes.panes, hasLength(2));
      c
        ..undo()
        ..undo();
      expect(jsonEncode(c.template.toJson()), before);
      expect(c.plotValues(0).single.last, isNot(isNaN));
      c
        ..redo()
        ..redo();
      expect(on(), ['sma_2_close']);
      expect(c.canRedo, isFalse);
    });

    test('one line with drawings; another symbol keeps those of indicators',
        () {
      final d = Drawing(
          id: 'a',
          tool: 'horizontalLine',
          paneId: PaneLayout.mainId,
          anchors: const [(time: 1, price: 2)]);
      c
        ..addIndicator(Sma(3))
        ..addDrawing(d)
        ..removeIndicator('sma_3_close')
        ..undo();
      expect(on(), ['sma_3_close']);
      expect(c.drawings.value.drawings, [d]);
      c.undo();
      expect(on(), ['sma_3_close']);
      expect(c.drawings.value.drawings, isEmpty);
      c
        ..redo()
        ..setDrawings(const DrawingSet());
      c.undo();
      expect(on(), isEmpty);
      expect(c.canUndo, isFalse);
    });

    test('settings that changed since stay; another look starts anew', () {
      c
        ..addIndicator(Sma(3))
        ..replaceIndicator('sma_3_close', Sma(9))
        ..undo();
      expect(on(), isEmpty);
      c.redo();
      expect(on(), ['sma_9_close']);
      c
        ..removeIndicator('sma_9_close')
        ..addIndicator(Ema(4))
        ..replaceIndicator('ema_4_close', Sma(9))
        ..undo()
        ..undo();
      expect(on(), ['sma_9_close']);
      c.applyTemplate(c.template);
      expect((c.canUndo, c.canRedo), (false, false));
      expect(TradingChartController().canUndo, isFalse, reason: 'volume');
    });
  });
}
