import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

import 'checks.dart';
import 'simple.dart';

/// The rest of MetaTrader's standard set, against its formulas.
void main() {
  wellBehaved(() => AdaptiveAverage(9), [8]);
  wellBehaved(() => Vidya(12), [20]);
  wellBehaved(() => FractalAverage(14), [27]);
  wellBehaved(() => Envelopes(14), [13, 13, 13]);
  wellBehaved(() => StandardDeviation(20), [19]);
  wellBehaved(() => BullsPower(13), [12]);
  wellBehaved(() => BearsPower(13), [12]);
  wellBehaved(() => DeMarker(14), [14]);
  wellBehaved(() => RelativeVigor(10), [12, 15]);
  wellBehaved(Osma.new, [33]);
  wellBehaved(() => ForceIndex(13), [13]);
  wellBehaved(ChaikinOscillator.new, [9]);
  wellBehaved(Alligator.new, [12, 7, 4]);
  wellBehaved(Gator.new, [15, 9]);
  wellBehaved(Fractals.new, [-1, -1]);
  wellBehaved(AcceleratorOscillator.new, [37]);
  wellBehaved(MarketFacilitation.new, [-1, -1, -1, -1]);

  final bars = oracleBars, s = series(bars), n = bars.length;
  final c = column(bars, (b) => b.close), o = column(bars, (b) => b.open);
  final h = column(bars, (b) => b.high), l = column(bars, (b) => b.low);
  final volume = column(bars, (b) => b.volume);
  final middle = both(h, l, (a, b) => (a + b) / 2);
  Row minus(Row a, Row b) => both(a, b, (x, y) => x - y);
  Row back(Row v, int k) =>
      [for (var i = 0; i < n; i++) i < k ? double.nan : v[i - k]];
  Row rising(Row v) =>
      [for (final d in minus(v, back(v, 1))) d.isNaN ? d : math.max(d, 0)];

  /// Follows [v] with weight [k] of each bar, from bar [first] on; the bar
  /// before counts as the price.
  Row follow(Row v, int first, double Function(int i) k) {
    final out = <double>[];
    for (var i = 0; i < n; i++) {
      final before = i == 0 || out[i - 1].isNaN
          ? (i == 0 ? double.nan : v[i - 1])
          : out[i - 1];
      out.add(i < first ? double.nan : before + k(i) * (v[i] - before));
    }
    return out;
  }

  double change(int i) => c[i] - c[i - 1];

  test('AMA', () {
    final want = follow(c, 9, (i) {
      var way = 0.0;
      for (var j = i - 8; j <= i; j++) {
        way += change(j).abs();
      }
      final speed = way == 0 ? 0 : (c[i] - c[i - 9]).abs() / way;
      return math.pow(speed * (2 / 3 - 2 / 31) + 2 / 31, 2).toDouble();
    });
    want[8] = c[8];
    expectPlots(run(AdaptiveAverage(9), s), [want], 'AMA');
  });

  test('VIDYA', () {
    final want = follow(c, 20, (i) {
      var up = 0.0, down = 0.0;
      for (var j = i - 8; j <= i; j++) {
        up += math.max(change(j), 0);
        down += math.max(-change(j), 0);
      }
      return 2 / 13 * ((up - down) / (up + down)).abs();
    });
    expectPlots(run(Vidya(12), s), [want], 'VIDYA');
  });

  test('FRAMA', () {
    double range(int from, int to) =>
        h.sublist(from, to + 1).reduce(math.max) -
        l.sublist(from, to + 1).reduce(math.min);
    final want = follow(c, 27, (i) {
      final a = range(i - 13, i) / 14, b = range(i - 27, i - 14) / 14;
      final d = (math.log(a + b) - math.log(range(i - 27, i) / 28)) / math.ln2;
      return math.min(1, math.exp(-4.6 * (d - 1)));
    });
    expectPlots(run(FractalAverage(14), s), [want], 'FRAMA');
  });

  test('Envelopes', () {
    for (final (kind, average) in [
      (AverageKind.simple, sma(c, 14)),
      (AverageKind.exponential, ema(c, 14)),
      (AverageKind.smoothed, rma(c, 14)),
      (AverageKind.weighted, wma(c, 14)),
    ]) {
      expectPlots(
          run(Envelopes(14, percent: 0.2, average: kind), s),
          [
            [for (final v in average) v * 1.002],
            average,
            [for (final v in average) v * 0.998],
          ],
          kind.name);
    }
  });

  test('Standard deviation', () {
    final want = windows(c, 20, (w) {
      final m = mean(w);
      return math.sqrt(sum([for (final v in w) (v - m) * (v - m)]) / 20);
    });
    expectPlots(run(StandardDeviation(20), s), [want], 'StdDev');
  });

  test('Bulls and Bears power', () {
    expectPlots(run(BullsPower(13), s), [minus(h, ema(c, 13))], 'bulls');
    expectPlots(run(BearsPower(13), s), [minus(l, ema(c, 13))], 'bears');
  });

  test('DeMarker', () {
    final up = sma(rising(h), 14),
        down = sma(rising([for (final v in l) -v]), 14);
    expectPlots(run(DeMarker(14), s), [both(up, down, (a, b) => a / (a + b))],
        'DeMarker');
  });

  Row weighted(Row v) => [
        for (var i = 0; i < n; i++)
          i < 3
              ? double.nan
              : (v[i] + 2 * v[i - 1] + 2 * v[i - 2] + v[i - 3]) / 6,
      ];

  test('Relative vigor index', () {
    final top = windows(weighted(minus(c, o)), 10, sum);
    final bottom = windows(weighted(minus(h, l)), 10, sum);
    final main = both(top, bottom, (a, b) => a / b);
    expectPlots(run(RelativeVigor(10), s), [main, weighted(main)], 'RVI');
  });

  test('OsMA: MACD less its plain average', () {
    final macd = minus(ema(c, 12), ema(c, 26));
    expectPlots(run(Osma(), s), [minus(macd, sma(macd, 9))], 'OsMA');
  });

  test('Force index', () {
    final average = sma(c, 13);
    expectPlots(
        run(ForceIndex(13), s),
        [both(minus(average, back(average, 1)), volume, (a, b) => a * b)],
        'force');
  });

  test('Chaikin oscillator', () {
    final total = <double>[];
    for (final b in bars) {
      final size = b.high - b.low;
      total.add((total.isEmpty ? 0 : total.last) +
          (size == 0
              ? 0
              : (b.close - b.low - (b.high - b.close)) / size * b.volume));
    }
    expectPlots(run(ChaikinOscillator(), s),
        [minus(ema(total, 3), ema(total, 10))], 'Chaikin');
  });

  test('Alligator and Gator', () {
    final jaw = rma(middle, 13), teeth = rma(middle, 8), lips = rma(middle, 5);
    expectPlots(run(Alligator(), s), [jaw, teeth, lips], 'alligator');
    expect([for (final p in Alligator().plots) p.shift], [8, 5, 3]);
    // Drawn at bar t: the jaw of t - 8, the teeth of t - 5, the lips of t - 3.
    expectPlots(
        run(Gator(), s),
        [
          [for (final v in minus(back(jaw, 3), teeth)) v.abs()],
          [for (final v in minus(back(teeth, 2), lips)) -v.abs()],
        ],
        'gator');
    expect([for (final p in Gator().plots) p.shift], [5, 3]);
    // Both sides are green while the jaws open.
    final [up as HistogramPlot, down as HistogramPlot] = Gator().plots;
    expect(up.colorOf(2, 1, true), down.colorOf(-2, -1, true));
    expect(up.colorOf(1, 2, true), down.colorOf(-1, -2, true));
    expect(up.colorOf(1, 2, true), isNot(up.colorOf(2, 1, true)));
    // The teeth may also be drawn further right than the jaw.
    final x = Gator(jawShift: 1, teethShift: 4);
    expect(x.plots.first.shift, 1);
    expectPlots([
      run(x, s)[0]
    ], [
      [for (final v in minus(jaw, back(teeth, 3))) v.abs()]
    ], 'other way');
  });

  test('Fractals: two lower highs on each side', () {
    final x = Fractals();
    expect([for (final p in x.plots) p.shift], [-2, -2]);
    BarSeries made(List<double> highs) => series([
          for (final (i, v) in highs.indexed)
            Bar(time: i, open: 0, high: v, low: -v, close: 0),
        ]);
    List<int> at(List<double> highs) => [
          for (final (i, v) in run(x, made(highs))[0].indexed)
            if (v.isFinite) i - 2,
        ];
    expect(at([1, 2, 5, 3, 4]), [2]);
    expect(at([1, 2, 5, 3, 5]), isEmpty);
    expect(at([1, 5, 5, 3, 4]), [2], reason: 'the last of two the same');
    expect(at([5, 2, 1]), isEmpty);
    expect(run(x, made([1, 2, 5, 3, 4]))[1].last, -5);
  });

  test('Accelerator', () {
    final ao = minus(sma(middle, 5), sma(middle, 34));
    expectPlots(run(AcceleratorOscillator(), s), [minus(ao, sma(ao, 5))], 'AC');
  });

  test('Market facilitation: each bar has one of four colours', () {
    final got = run(MarketFacilitation(), s);
    for (var i = 1; i < n; i++) {
      double size(int i) => (h[i] - l[i]) / volume[i] * 100000;
      final more = size(i) > size(i - 1), busier = volume[i] > volume[i - 1];
      final want = more ? (busier ? 0 : 2) : (busier ? 3 : 1);
      for (final (p, plot) in got.indexed) {
        expectClose(plot[i], p == want ? size(i) : double.nan, 'bar $i $p');
      }
    }
  });

  test('flat prices and no volume give calm values', () {
    final flat = series([
      for (var i = 0; i < 100; i++)
        Bar(time: i, open: 1.1, high: 1.1, low: 1.1, close: 1.1),
    ]);
    for (final x in [AdaptiveAverage(9), Vidya(12), FractalAverage(14)]) {
      expect(run(x, flat)[0].last, closeTo(1.1, 1e-9), reason: x.id);
    }
    expect(run(DeMarker(14), flat)[0].last, 0.5);
    expect(run(RelativeVigor(10), flat)[0].last, 0);
    for (final x in [
      StandardDeviation(20), Osma(), ForceIndex(13), ChaikinOscillator(), //
      BullsPower(13), AcceleratorOscillator(), Gator(),
    ]) {
      expect(run(x, flat)[0].last, closeTo(0, 1e-9), reason: x.id);
    }
  });

  test('periods of 1', () {
    for (final x in [
      AdaptiveAverage(1), Vidya(1, cmoPeriod: 1), FractalAverage(1), //
      Envelopes(1), StandardDeviation(1), BullsPower(1), BearsPower(1),
      DeMarker(1), RelativeVigor(1), Osma(fast: 1, slow: 1, signal: 1),
      ForceIndex(1), ChaikinOscillator(fast: 1, slow: 1),
    ]) {
      for (final plot in run(x, s)) {
        expect(plot.skip(8).every((v) => v.isFinite), isTrue, reason: x.id);
      }
    }
  });
}
