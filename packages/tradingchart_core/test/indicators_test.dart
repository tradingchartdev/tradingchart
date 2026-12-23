import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

BarSeries closes(List<double> cs) => BarSeries()
  ..setAll([
    for (var i = 0; i < cs.length; i++)
      Bar(time: i, open: cs[i], high: cs[i] + 1, low: cs[i] - 1, close: cs[i]),
  ]);

List<double> run(Indicator ind, BarSeries s) {
  final o = [Float64List(256)];
  ind.compute(s, 0, o);
  return o[0].sublist(0, s.length);
}

/// A box over the bodies of the bars asked for.
final class _Box extends Indicator {
  @override
  String get id => 'box';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;
  @override
  List<PlotSpec> get plots => const [];
  @override
  int get hiddenCount => 1;
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    for (var i = fromIndex; i < bars.length; i++) {
      out[0][i] = bars.close(i);
    }
  }

  @override
  List<Shape> shapes(PaneSpace space, BarData bars, List<Float64List> values,
      int from, int to) {
    Pt at(int i) =>
        space.toPixel((time: bars.time(i).toDouble(), price: values[0][i]));
    return [Segment(at(from), at(to))];
  }

  @override
  Map<String, Object?> toJson() => {'type': 'box'};
}

void main() {
  // Expected values use KLineChart's formulas: SMA seed, then 2/(n+1).
  test('SMA', () {
    final v = run(Sma(3), closes([1, 2, 3, 4, 5]));
    expect(v[0].isNaN && v[1].isNaN, isTrue);
    expect(v.sublist(2), [2, 3, 4]);
  });

  test('EMA', () {
    final v = run(Ema(3), closes([1, 2, 3, 10, 5]));
    expect(v[1].isNaN, isTrue);
    expect(v.sublist(2), [2, 6, 5.5]);
  });

  test('incremental compute matches full compute', () {
    for (final ind in [Sma(3), Ema(3)]) {
      final s = closes([1, 2, 3, 10, 5]);
      final out = [Float64List(256)];
      ind.compute(s, 0, out);
      s.updateLast(const Bar(time: 4, open: 8, high: 9, low: 7, close: 8));
      ind.compute(s, 4, out);
      expect(out[0][4], run(ind, s)[4], reason: ind.id);
    }
  });

  test('period longer than the data gives NaN, no crash', () {
    expect(run(Sma(50), closes([1, 2])).every((x) => x.isNaN), isTrue);
    expect(run(Ema(50), closes([1, 2])).every((x) => x.isNaN), isTrue);
  });

  test('price sources', () {
    final s = closes([4]);
    expect(PriceSource.hl2.of(s, 0), 4);
    expect(PriceSource.high.of(s, 0), 5);
    expect(PriceSource.hlc3.of(s, 0), 4);
  });

  test('bad period throws ArgumentError', () {
    expect(() => Sma(0), throwsArgumentError);
    expect(() => Ema(-1), throwsArgumentError);
  });

  test('JSON round trip through the registry', () {
    final r = IndicatorRegistry();
    final e =
        r.fromJson(Ema(20, source: PriceSource.hl2, color: 0xFF112233).toJson())
            as Ema;
    expect((e.period, e.source, e.color), (20, PriceSource.hl2, 0xFF112233));
    expect(r.fromJson(Sma(5).toJson()).id, 'sma_5_close');
  });

  test('hostile JSON throws FormatException', () {
    final r = IndicatorRegistry();
    expect(() => r.fromJson({'type': 'nope'}), throwsFormatException);
    expect(
        () => r.fromJson(
            {'type': 'sma', 'period': 0, 'source': 'close', 'color': 1}),
        throwsFormatException);
    expect(
        () => r.fromJson(
            {'type': 'sma', 'period': '5', 'source': 'close', 'color': 1}),
        throwsFormatException);
    expect(
        () =>
            r.fromJson({'type': 'sma', 'period': 5, 'source': 'x', 'color': 1}),
        throwsFormatException);
  });

  test('users can register their own types', () {
    final r = IndicatorRegistry()
      ..register('sma2', (j) => Sma(readInt(j, 'p')));
    expect(r.fromJson({'type': 'sma2', 'p': 7}).id, 'sma_7_close');
  });

  test('Volume copies bar volume, sits on its own scale', () {
    final s = BarSeries()
      ..setAll([
        const Bar(time: 0, open: 1, high: 2, low: 0, close: 2, volume: 5),
        const Bar(time: 1, open: 2, high: 3, low: 1, close: 1, volume: 7),
      ]);
    final v = Volume();
    expect(run(v, s), [5, 7]);
    expect((v.id, v.ownScale, v.placement),
        ('volume', true, IndicatorPlacement.overlay));
    expect(v.title, 'Vol');
    final plot = v.plots.single as HistogramPlot;
    expect(plot.colorBy, HistogramColorBy.bar);
    expect(plot.up, isNull);
  });

  test('histogram colours: sign, fading, bar direction', () {
    const h =
        HistogramPlot(name: 'h', up: 1, down: 2, upFading: 3, downFading: 4);
    expect(h.colorOf(2, 1, false), 1);
    expect(h.colorOf(1, 2, false), 3);
    expect(h.colorOf(-2, -1, true), 2);
    expect(h.colorOf(-1, -2, true), 4);
    expect(h.colorOf(1, double.nan, false), 1);
    const b =
        HistogramPlot(name: 'b', up: 1, down: 2, colorBy: HistogramColorBy.bar);
    expect(b.colorOf(5, 1, false), 2);
    expect(b.colorOf(5, 1, true), 1);
    const plain = HistogramPlot(name: 'p');
    expect(plain.colorOf(1, 0, true), isNull);
  });

  test('defaults: no levels, no fills, not own scale, title from first plot',
      () {
    final e = Ema(20);
    expect(e.levels, isEmpty);
    expect(e.fills, isEmpty);
    expect(e.ownScale, isFalse);
    expect(e.title, 'EMA 20');
    expect(e.plots.single, isA<LinePlot>());
  });

  test('PlotFill targets a plot or a level', () {
    const a = PlotFill.plots(0, 1, color: 9);
    const b = PlotFill.level(0, 2, color: 9);
    expect((a.plotB, a.levelB), (1, null));
    expect((b.plotB, b.levelB), (null, 2));
  });

  test('registry rebuilds Volume, rejects bad colours', () {
    final r = IndicatorRegistry();
    final v = r.fromJson(Volume(up: 1).toJson()) as Volume;
    expect((v.up, v.down), (1, null));
    expect(() => r.fromJson({'type': 'volume', 'up': 'red'}),
        throwsFormatException);
  });

  test('histogram by change compares with the value before', () {
    const h = HistogramPlot(
        name: 'h', up: 1, down: 2, colorBy: HistogramColorBy.change);
    expect(h.colorOf(-1, -2, false), 1);
    expect(h.colorOf(1, 2, true), 2);
    expect(h.colorOf(1, double.nan, false), 1);
  });

  test('defaults: format, hidden arrays, shift, dots', () {
    expect(Ema(20).format, ValueFormat.price);
    expect(Volume().format, ValueFormat.compact);
    expect(Ema(20).hiddenCount, 0);
    expect(Ema(20).choices, isEmpty);
    const line = LinePlot(name: 'l', color: 1);
    expect((line.shift, line.dots), (0, false));
    expect(const PlotFill.plots(0, 1, color: 1).colorBelow, isNull);
  });

  test('ohlc4', () {
    final s = BarSeries()
      ..setAll([const Bar(time: 0, open: 1, high: 6, low: 1, close: 4)]);
    expect(PriceSource.ohlc4.of(s, 0), 3);
  });

  group('shapes', () {
    final bars = closes([1, 2, 3, 4, 5]);
    final space = PaneSpace(
        bars: bars,
        viewport: const ChartViewport(barSpacing: 10, rightIndex: 4),
        width: 100,
        scale: const PriceScale(min: 0, max: 10, top: 0, bottom: 200));

    test('none unless an indicator has them', () {
      expect(Sma(3).shapes(space, bars, [Float64List(8)], 0, 4), isEmpty);
      expect(Sma(3).shapeStyle, const DrawingStyle());
    });

    test('are placed at the bars and the prices of the values', () {
      final ind = _Box();
      final out = [Float64List(8)];
      ind.compute(bars, 0, out);
      final line = ind.shapes(space, bars, out, 1, 3).single as Segment;
      expect(line.a.y, 160);
      expect(line.b.y, 120);
      expect(line.b.x - line.a.x, closeTo(20, 1e-9));
    });
  });
}
