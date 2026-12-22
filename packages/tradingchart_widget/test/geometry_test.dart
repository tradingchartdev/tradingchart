import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/geometry.dart';
import 'package:tradingchart_widget/src/render/scene.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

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
    final scene = ChartScene.compute(c, size);
    buildLine(out, Float64List.fromList([1, double.nan, 3, 4]), scene,
        scene.main.price);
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

  test('volume histogram: by bar direction, bottom 20%, theme colours', () {
    final c = three();
    final scene = ChartScene.compute(c, size);
    final out = <int, FloatBuffer>{};
    final plot = c.indicatorAt(0).plots.single as HistogramPlot;
    buildHistogram(out, c.plotValues(0)[0], plot, c.bars, scene,
        scene.main.scaleOf(0), ChartTheme.dark);
    expect(out[ChartTheme.dark.volumeUpColor]!.length, 24); // up + doji
    expect(out[ChartTheme.dark.volumeDownColor]!.length, 12);
    final v = out[ChartTheme.dark.volumeUpColor]!.view;
    expect(v[1], closeTo(176 - 176 * 0.2, 1e-3)); // top of a full bar
    expect(v[5], closeTo(176, 1e-3)); // bottom
  });

  test('histogram reuses buffers and clears them', () {
    final c = three();
    final scene = ChartScene.compute(c, size);
    final out = <int, FloatBuffer>{};
    final plot = c.indicatorAt(0).plots.single as HistogramPlot;
    for (var n = 0; n < 2; n++) {
      buildHistogram(out, c.plotValues(0)[0], plot, c.bars, scene,
          scene.main.scaleOf(0), ChartTheme.dark);
    }
    expect(out[ChartTheme.dark.volumeDownColor]!.length, 12);
  });

  test('fill to a level skips NaN', () {
    final c = TradingChartController()..setBars(sampleBars(4));
    final scene = ChartScene.compute(c, size);
    final out = FloatBuffer();
    buildFill(out, Float64List.fromList([1, 2, 3, 4]), scene, scene.main.price,
        level: 2.5);
    expect(out.length, 36); // 3 quads x 2 triangles x 6 floats
    buildFill(out, Float64List.fromList([1, double.nan, 3, 4]), scene,
        scene.main.price,
        level: 2.5);
    expect(out.length, 12);
  });

  test('dashLine makes 4 px dashes every 8 px', () {
    final out = FloatBuffer();
    dashLine(out, 0, 0, 16, 0);
    expect(out.view.toList(), [0, 0, 4, 0, 8, 0, 12, 0]);
  });

  void near(Iterable<double> actual, List<double> expected) {
    expect(actual.length, expected.length);
    for (final (k, v) in actual.indexed) {
      expect(v, closeTo(expected[k], 1e-3));
    }
  }

  test('OHLC bars: a high-low line and two ticks per bar', () {
    final c = three();
    final scene = ChartScene.compute(c, size);
    final g = SeriesGeometry()..build(c.bars, scene, type: ChartType.bars);
    expect(g.upBodies.isEmpty && g.downBodies.isEmpty, isTrue);
    expect(g.upWicks.length, 24); // up bar + doji, 3 lines each
    expect(g.downWicks.length, 12);
    final s = scene.main.price, w = g.upWicks.view;
    // bar 0 at x 176, half 3: open tick left, close tick right.
    near(w.sublist(4, 8), [173, s.priceToY(1), 176, s.priceToY(1)]);
    near(w.sublist(8, 12), [176, s.priceToY(2), 179, s.priceToY(2)]);
  });

  test('hollow candles: colour from previous close, hollow when rising', () {
    final c = three();
    final g = SeriesGeometry()
      ..build(c.bars, ChartScene.compute(c, size),
          type: ChartType.hollowCandles);
    // bar 0 hollow up: 2 wick lines + 4 outline lines; doji filled up.
    expect(g.upWicks.length, 24 + 8);
    expect(g.upBodies.length, 12);
    // bar 1 down: filled, 2 wick lines.
    expect(g.downBodies.length, 12);
    expect(g.downWicks.length, 8);
  });

  test('columns from the bottom, coloured by previous close', () {
    final c = three();
    final scene = ChartScene.compute(c, size);
    final up = FloatBuffer(), down = FloatBuffer();
    buildColumns(up, down, c.bars, scene, scene.main.price, 176);
    expect(up.length, 24); // bar 0 (vs open) and the doji (1.5 >= 1)
    expect(down.length, 12);
    final y = scene.main.price.priceToY(2);
    near(up.view.sublist(0, 6), [173, y, 179, y, 179, 176]);
  });

  test('high-low: one body per bar', () {
    final c = three();
    final scene = ChartScene.compute(c, size);
    final out = FloatBuffer();
    buildHighLow(out, c.bars, scene, scene.main.price);
    expect(out.length, 36);
    final s = scene.main.price;
    near(out.view.sublist(0, 2), [173, s.priceToY(2.5)]);
    expect(out.view[5], closeTo(s.priceToY(0.5), 1e-3));
  });

  test('polyline, steps, points and band over closes', () {
    final c = three();
    final scene = ChartScene.compute(c, size);
    final s = scene.main.price, out = FloatBuffer();
    final x0 = scene.xOf(0), x1 = scene.xOf(1);
    buildPolyline(out, c.bars.close, scene, s);
    expect(out.length, 8);
    near(out.view.sublist(0, 4), [x0, s.priceToY(2), x1, s.priceToY(1)]);
    buildSteps(out, c.bars.close, scene, s);
    expect(out.length, 16);
    near(out.view.sublist(0, 8), [
      x0, s.priceToY(2), x1, s.priceToY(2), //
      x1, s.priceToY(2), x1, s.priceToY(1),
    ]);
    buildPoints(out, c.bars.close, scene, s);
    near(out.view, [
      x0,
      s.priceToY(2),
      x1,
      s.priceToY(1),
      scene.xOf(2),
      s.priceToY(1.5),
    ]);
    buildBand(out, c.bars.close, (_) => 1, scene, s);
    expect(out.length, 24); // 2 segments x 2 triangles
  });

  test('band splits a segment where the lines cross', () {
    final c = three(); // closes 2, 1, 1.5
    final scene = ChartScene.compute(c, size);
    final s = scene.main.price, out = FloatBuffer();
    buildBand(out, c.bars.close, (_) => 1.75, scene, s);
    // Segment 0 crosses 1.75 a quarter of the way: 2 triangles there,
    // and segment 1 (1 -> 1.5) stays below: 2 triangles.
    expect(out.length, 24);
    final xc = scene.xOf(0) + (scene.xOf(1) - scene.xOf(0)) * 0.25;
    final v = out.view;
    // First triangle (above the base) never reaches past the crossing.
    for (var k = 0; k < 6; k += 2) {
      expect(v[k], lessThanOrEqualTo(xc + 1e-3));
    }
    // Second triangle starts at the crossing.
    expect(v[6], closeTo(xc, 1e-3));
  });

  test('a shifted line starts further right', () {
    final c = three();
    final scene = ChartScene.compute(c, size);
    final out = FloatBuffer();
    buildLine(out, Float64List.fromList([1, 2, 1]), scene, scene.main.price, 2);
    expect(out.length, 8);
    expect(out.view[0], scene.xOf(2));
    expect(out.view[6], scene.xOf(4));
  });

  test('a two-colour fill splits at the crossing, by value', () {
    final c = three();
    for (final inverted in [false, true]) {
      c.setScale('main', PriceScaleSettings(inverted: inverted));
      final scene = ChartScene.compute(c, size);
      final above = FloatBuffer(), below = FloatBuffer();
      final a = Float64List.fromList([2, 2, 1]);
      final b = Float64List.fromList([1, 1, 2]);
      buildFill(above, a, scene, scene.main.price, b: b, below: below);
      expect((above.length, below.length), (12 + 6, 6), reason: '$inverted');
      buildFill(above, a, scene, scene.main.price, b: b);
      expect(above.length, 12 + 12);
    }
  });

  test('a line is one path, with a new part after each gap', () {
    final b = FloatBuffer()
      ..line(0, 0, 3, 4)
      ..line(3, 4, 3, 10)
      ..line(20, 0, 25, 0); // starts elsewhere
    final parts = linePath(b).computeMetrics().toList();
    expect([for (final m in parts) m.length], [11, 5]);
    expect(linePath(FloatBuffer()).computeMetrics(), isEmpty);
  });
}
