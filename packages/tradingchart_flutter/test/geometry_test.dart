import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_flutter/src/render/geometry.dart';
import 'package:tradingchart_flutter/src/render/scene.dart';
import 'package:tradingchart_flutter/tradingchart_flutter.dart';

import 'helpers.dart';

void main() {
  const size = Size(300, 200); // plot is 236 x 176

  TradingChartController three() => TradingChartController()
    ..setBars(const [
      Bar(time: 0, open: 1, high: 2.5, low: 0.5, close: 2, volume: 1), // up
      Bar(
          time: 60000,
          open: 2,
          high: 2.5,
          low: 0.5,
          close: 1,
          volume: 1), // down
      Bar(
          time: 120000,
          open: 1.5,
          high: 2,
          low: 1,
          close: 1.5,
          volume: 1), // doji
    ]);

  test('candles split by colour, positioned by the viewport', () {
    final c = three();
    final g = SeriesGeometry()..build(c.bars, ChartScene.compute(c, size));
    expect(g.upBodies.length, 24); // up bar + doji, 12 floats per rect
    expect(g.downBodies.length, 12);
    expect(g.upWicks.length, 8);
    expect(g.downWicks.length, 4);
    // rightIndex 7, spacing 8: bar 0 centred at 236 - 7.5 * 8 = 176; half body 3.
    expect(g.upBodies.view[0], 173);
    // Doji body is 1 px tall: floats are l,t,r,t,r,b,l,t,r,b,l,b.
    expect(g.upBodies.view[17] - g.upBodies.view[13], 1);
    expect(g.upVolume.length + g.downVolume.length, 36);
  });

  test('flat market draws 1 px bodies', () {
    final c = TradingChartController()
      ..setBars([
        for (var i = 0; i < 3; i++)
          Bar(time: i, open: 1, high: 1, low: 1, close: 1),
      ]);
    final g = SeriesGeometry()..build(c.bars, ChartScene.compute(c, size));
    final v = g.upBodies.view;
    expect(v.length, 36);
    expect(v[5] - v[1], 1);
    expect(v.every((x) => x.isFinite), isTrue);
  });

  test('compressed mode draws one line per pixel column', () {
    final c = TradingChartController()..setBars(sampleBars(1000));
    c.viewport.value = const ChartViewport(barSpacing: 0.5, rightIndex: 999);
    final g = SeriesGeometry()..build(c.bars, ChartScene.compute(c, size));
    expect(g.upBodies.isEmpty && g.downBodies.isEmpty, isTrue);
    final columns = (g.upWicks.length + g.downWicks.length) ~/ 4;
    expect(columns, inInclusiveRange(200, 238));
  });

  test('lines skip NaN gaps', () {
    final c = TradingChartController()..setBars(sampleBars(4));
    final out = FloatBuffer();
    buildLine(out, Float64List.fromList([1, double.nan, 3, 4]),
        ChartScene.compute(c, size));
    expect(out.length, 4);
  });

  test('zero size gives no geometry', () {
    final c = three();
    final scene = ChartScene.compute(c, Size.zero);
    expect(scene.range, isNull);
    final g = SeriesGeometry()..build(c.bars, scene);
    expect(g.upBodies.isEmpty, isTrue);
    expect(barIndexAt(c, 10, Size.zero), isNull);
  });

  test('barIndexAt clamps to the data', () {
    final c = three();
    expect(barIndexAt(c, 176, size), 0);
    expect(barIndexAt(c, -1000, size), 0);
    expect(barIndexAt(c, 235, size), 2);
  });
}
