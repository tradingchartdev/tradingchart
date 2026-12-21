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
}
