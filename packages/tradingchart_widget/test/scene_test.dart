import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/frame.dart';
import 'package:tradingchart_widget/src/render/scene.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

void main() {
  const size = Size(300, 200); // plot width 236; 176 tall without dividers

  test('paneHeights follows weights and keeps the minimum', () {
    expect(paneHeights(100, [1, 1]), [50, 50]);
    final h = paneHeights(170, [1, 0.05]);
    expect(h[1], 40);
    expect(h[0], closeTo(130, 1e-9));
    // Too short for the minimum: plain shares, never negative.
    expect(paneHeights(60, [1, 1, 1]), [20, 20, 20]);
    expect(paneHeights(0, [1, 1]), [0, 0]);
  });

  test('one pane matches v0.1', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    final s = ChartScene.compute(c, size);
    expect(s.panes.single.plot, const Rect.fromLTWH(0, 0, 236, 176));
    expect(s.frame.timeAxis.top, 176);
    expect(s.main.isMain, isTrue);
  });

  test('second pane: rects, divider, hit tests', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    c.addIndicator(Osc());
    final f = ChartScene.compute(c, size).frame;
    final h = 170 / 1.35;
    expect(f.panes[0].height, closeTo(h, 1e-9));
    expect(f.panes[1].top, closeTo(h + 6, 1e-9));
    expect(f.dividers.single, closeTo(h + 3, 1e-9));
    expect(f.dividerAt(h + 4), 0);
    expect(f.dividerAt(h - 10), isNull);
    expect(f.paneAt(Offset(10, h + 20)), 1);
    expect(f.paneAt(Offset(10, h + 3)), isNull);
  });

  test('volume uses its own scale on main, the pane scale when alone', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    final main = ChartScene.compute(c, size).main;
    expect(main.own.keys, [0]);
    expect(main.own[0]!.min, 0);
    expect(main.own[0]!.top, closeTo(176 - 176 * 0.2, 1e-9));
    expect(main.price.min, greaterThan(50)); // prices, not volume
    c.moveIndicator('volume', newPane: true);
    final s = ChartScene.compute(c, size);
    expect(s.panes[1].own, isEmpty);
    expect(s.panes[1].price.min, lessThan(0)); // histogram includes 0
  });

  test('levels and hidden indicators', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    c.addIndicator(Osc());
    var p = ChartScene.compute(c, size).panes[1];
    expect(p.price.max, greaterThan(1)); // level +1 is in range
    expect(p.price.min, lessThan(-1));
    c.setIndicatorHidden('osc', true);
    p = ChartScene.compute(c, size).panes[1];
    expect(p.indicators, isEmpty);
    expect(p.price.min, lessThan(0)); // 0..1 fallback, padded
    expect(p.price.max, greaterThan(1));
  });

  test('all-NaN indicator alone falls back to 0..1', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    c.addIndicator(Blank());
    final p = ChartScene.compute(c, size).panes[1];
    expect(p.price.min, closeTo(-0.1, 1e-9));
    expect(p.price.max, closeTo(1.1, 1e-9));
  });

  test('five panes in a tiny chart: no negative rects', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    for (var i = 0; i < 4; i++) {
      c.addIndicator(Ema(i + 2), newPane: true);
    }
    final s = ChartScene.compute(c, const Size(300, 60));
    expect(s.panes.length, 5);
    expect(s.panes.every((p) => p.plot.height >= 0), isTrue);
  });

  test('percent: base is the first visible close; labels in percent', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    c.setScale('main', const PriceScaleSettings(mode: ScaleMode.percent));
    final s = ChartScene.compute(c, size);
    // rightIndex 54, spacing 8, width 236: xToIndex(0) = 25.
    final base = c.bars.close(25);
    expect(s.main.price.base, base);
    expect(s.main.label(base, (p) => 'x'), '0.00%');
    expect(s.main.label(base * 1.1, (p) => 'x'), '10.00%');
  });

  test('indexed labels; other panes keep plain labels', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    c.setScale('main', const PriceScaleSettings(mode: ScaleMode.indexed));
    c.addIndicator(Osc());
    c.setScale('pane_1', const PriceScaleSettings(mode: ScaleMode.percent));
    final s = ChartScene.compute(c, size);
    expect(s.main.label(c.bars.close(25) * 1.5, (p) => 'x'), '150.00');
    expect(s.panes[1].price.base.isNaN, isTrue);
    expect(s.panes[1].label(1.5, (p) => 'x'), '1.50');
  });

  test('log and manual scales reach the pane scale', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    c.setScale('main', const PriceScaleSettings(mode: ScaleMode.log));
    expect(ChartScene.compute(c, size).main.price.mode, ScaleMode.log);
    c.setScale('main', const PriceScaleSettings().manual(50, 150));
    final p = ChartScene.compute(c, size).main.price;
    expect((p.min, p.max), (50.0, 150.0));
  });

  FakeIndicator shifted(int shift) =>
      FakeIndicator([LinePlot(name: 'a', color: 1, shift: shift)],
          values: (p, i) => i.toDouble());

  test('autoscale follows shifted plots', () {
    final c = TradingChartController()
      ..setBars(sampleBars(100))
      ..addIndicator(shifted(25));
    c.viewport.value = const ChartViewport(barSpacing: 10, rightIndex: 104);
    final p = ChartScene.compute(c, size).panes[1].price;
    // Bars 79..106 on screen show values 54..81, plus 10% room.
    expect(p.min, inInclusiveRange(48, 56));
    expect(p.max, inInclusiveRange(79, 86));
  });

  test('no bar on screen: shifted plots still scale the pane', () {
    final c = TradingChartController()
      ..setBars(sampleBars(100))
      ..addIndicator(shifted(60));
    c.viewport.value = const ChartViewport(barSpacing: 10, rightIndex: 140);
    final s = ChartScene.compute(c, size);
    expect(s.range, isNull);
    expect(s.rangeOf(60), isNotNull);
    expect(s.panes[1].price.min, greaterThan(40));
  });

  test('pane format: the bottom-most visible one not on its own scale', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    FakeIndicator f(String id, ValueFormat format) =>
        FakeIndicator(const [LinePlot(name: 'a', color: 1)],
            values: (p, i) => 0.00012, id: id, format: format);
    c
      ..addIndicator(f('one', ValueFormat.fine))
      ..addIndicator(f('two', ValueFormat.price), pane: c.panes.panes.last.id);
    PaneScene pane() => ChartScene.compute(c, size).panes[1];
    String price(double v) => v.toStringAsFixed(3);
    expect(pane().format, ValueFormat.fine);
    expect(pane().label(0.00012, price), '0.00012');
    c.setIndicatorHidden('one', true);
    expect(pane().format, ValueFormat.price);
    expect(pane().label(0.00012, price), '0.000');
    c
      ..removeIndicator('one')
      ..removeIndicator('two')
      ..moveIndicator('volume', newPane: true);
    expect(pane().format, ValueFormat.compact);
    expect(ChartScene.compute(c, size).main.format, ValueFormat.price);
  });

  test('one scene for all who ask, until something changes', () {
    final bars = sampleBars(50);
    final c = TradingChartController()..setBars(bars.sublist(0, 49));
    ChartScene now() => ChartScene.compute(c, size);
    var last = now();
    expect(identical(now(), last), isTrue);
    c.crosshair.value = const Offset(10, 10);
    expect(identical(now(), last), isTrue);
    expect(
        identical(ChartScene.compute(c, const Size(400, 200)), last), isFalse);

    void changes(String what, void Function() f) {
      last = now();
      f();
      expect(identical(now(), last), isFalse, reason: what);
    }

    final b = bars[48];
    changes('a price, the view stays', () {
      c.updateLast(Bar(
          time: b.time, open: b.open, high: 900, low: b.low, close: b.close));
    });
    expect(now().main.price.max, greaterThan(900));
    changes('view', () => c.viewport.value = c.viewport.value.pan(5));
    changes(
        'scale',
        () => c.setScale(PaneLayout.mainId,
            const PriceScaleSettings(auto: false, min: 1, max: 2)));
    changes('type', () => c.chartType = ChartType.line);
    changes('compare',
        () => c.addCompared(const ComparedSeries(id: 'B', color: 1)));
    changes('its bars', () => c.setComparedBars('B', bars));
    changes('its price', () => c.updateCompared('B', bars[49]));
    changes('replay', () => c.setReplayTime(bars[20].time, keepView: true));
    changes('indicator', () => c.removeIndicator('volume'));
  });

  test('who hears of a moved view while bars change gets the new scene', () {
    final bars = sampleBars(50);
    final c = TradingChartController()..setBars(bars.sublist(0, 49));
    final before = c.viewport.value;
    ChartScene.compute(c, size);
    var heard = 0.0;
    c.viewport.addListener(() {
      if (c.viewport.value != before) c.viewport.value = before;
      heard = ChartScene.compute(c, size).main.price.max;
    });
    c.updateLast(
        Bar(time: bars[49].time, open: 100, high: 900, low: 100, close: 100));
    expect(heard, greaterThan(900));
  });
}
