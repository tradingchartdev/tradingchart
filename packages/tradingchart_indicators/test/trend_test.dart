import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

import 'checks.dart';
import 'simple.dart';

void main() {
  wellBehaved(() => Bollinger(20), [19, 19, 19]);
  wellBehaved(() => Keltner(20), [19, 19, 19]);
  wellBehaved(() => Donchian(20), [19, 19, 19]);
  wellBehaved(ParabolicSar.new, [1]);
  wellBehaved(() => Supertrend(10), [-1, -1]);
  wellBehaved(Ichimoku.new, [8, 25, 25, 51, 0]);
  wellBehaved(Vwap.new, [0]);
  wellBehaved(Adx.new, [14, 14, 27]);

  final s = series(oracleBars);
  final bars = oracleBars;
  final c = column(bars, (b) => b.close);
  final h = column(bars, (b) => b.high);
  final l = column(bars, (b) => b.low);
  final nan = double.nan;

  group('Bollinger', () {
    test('equals KLineChart', () {
      final [up, mid, down] = oracle('BOLL');
      expectPlots(run(Bollinger(20), s), [up, mid, down], 'BOLL');
    });

    test('same id for whole and decimal multipliers', () {
      final want = Bollinger(20).id;
      for (final mult in [2, 2.0]) {
        final x = registry.fromJson({'type': 'boll', 'multiplier': mult});
        expect(x.id, want);
      }
      expect(Bollinger(20, multiplier: 2.5).id, isNot(want));
    });
  });

  test('Keltner', () {
    final mid = ema(c, 20), atr = rma(trueRange(bars), 10);
    expectPlots(
        run(Keltner(20), s),
        [
          both(mid, atr, (m, a) => m + 2 * a),
          mid,
          both(mid, atr, (m, a) => m - 2 * a),
        ],
        'keltner');
    expect(
        run(Keltner(5, atrPeriod: 30), s)[0].indexWhere((v) => v.isFinite), 29);
  });

  test('Donchian', () {
    final up = highest(h, 20), down = lowest(l, 20);
    expectPlots(run(Donchian(20), s),
        [up, both(up, down, (a, b) => (a + b) / 2), down], 'donchian');
  });

  group('Parabolic SAR', () {
    test('by hand: up, then a flip', () {
      final got = run(
          ParabolicSar(),
          series(const [
            Bar(time: 0, open: 10, high: 11, low: 9, close: 10),
            Bar(time: 1, open: 11, high: 13, low: 10, close: 12),
            Bar(time: 2, open: 12, high: 15, low: 12, close: 14),
            Bar(time: 3, open: 14, high: 16, low: 13, close: 15),
            Bar(time: 4, open: 9, high: 9, low: 5, close: 6),
            Bar(time: 5, open: 6, high: 7, low: 4, close: 5),
          ]))[0];
      expect(got[0].isNaN, isTrue);
      expect(got[1], 9); // 9 + 0.02 * 4 = 9.08, held at the low of bar 0
      expect(got[2], 9); // 9.08.. held again at the low of bar 0
      // Extreme 15, step 0.04: 9 + 0.04 * 6 = 9.24, below lows 10 and 12.
      expect(got[3], closeTo(9.24, 1e-12));
      // Touched: jumps to the extreme, 16.
      expect(got[4], 16);
      // Down from 16, extreme 5: 16 - 0.02 * 11 = 15.78, but not below the
      // highs of the two bars before (16 and 9).
      expect(got[5], 16);
    });

    test('never inside the two bars before', () {
      for (final x in [ParabolicSar(), ParabolicSar(start: 0.5, max: 0.1)]) {
        final got = run(x, s)[0];
        for (var i = 2; i < bars.length; i++) {
          final hi = math.max(h[i - 1], h[i - 2]);
          final lo = math.min(l[i - 1], l[i - 2]);
          expect(got[i] >= hi || got[i] <= lo, isTrue, reason: 'bar $i');
        }
      }
    });
  });

  test('Supertrend', () {
    final atr = rma(trueRange(bars), 10);
    final up = <double>[], down = <double>[];
    var hi = nan, lo = nan, rising = false;
    for (final (i, b) in bars.indexed) {
      if (atr[i].isNaN) {
        up.add(nan);
        down.add(nan);
        continue;
      }
      final mid = (b.high + b.low) / 2;
      final newHi = mid + 3 * atr[i], newLo = mid - 3 * atr[i];
      if (hi.isNaN) {
        hi = newHi;
        lo = newLo;
      } else {
        final before = c[i - 1];
        hi = newHi < hi || before > hi ? newHi : hi;
        lo = newLo > lo || before < lo ? newLo : lo;
        rising = rising ? !(b.close < lo) : b.close > hi;
      }
      up.add(rising ? lo : nan);
      down.add(rising ? nan : hi);
    }
    final got = run(Supertrend(10), s);
    expectPlots(got, [up, down], 'supertrend');
    expect(up.any((v) => v.isFinite) && down.any((v) => v.isFinite), isTrue);
    for (var i = 9; i < bars.length; i++) {
      expect(got[0][i].isFinite, isNot(got[1][i].isFinite));
    }
  });

  group('Ichimoku', () {
    Row mid(int p) => both(highest(h, p), lowest(l, p), (a, b) => (a + b) / 2);

    test('values', () {
      final conversion = mid(9), base = mid(26);
      expectPlots(
          run(Ichimoku(), s),
          [
            conversion,
            base,
            both(conversion, base, (a, b) => (a + b) / 2),
            mid(52),
            c,
          ],
          'ichimoku');
    });

    test('shifts and cloud', () {
      final x = Ichimoku();
      expect([for (final p in x.plots) p.shift], [0, 0, 25, 25, -25]);
      expect((x.fills.single.plotA, x.fills.single.plotB), (2, 3));
      expect(x.fills.single.colorBelow, isNotNull);
      expect([for (final p in Ichimoku(displacement: 1).plots) p.shift],
          everyElement(0));
    });
  });

  group('VWAP', () {
    BarSeries at(List<DateTime> times, {double volume = 1}) => series([
          for (final (i, t) in times.indexed)
            Bar(
                time: t.millisecondsSinceEpoch,
                open: i + 1,
                high: i + 1,
                low: i + 1,
                close: i + 1,
                volume: volume),
        ]);

    test('restarts at midnight UTC, moved by the hour offset', () {
      final d = at([
        for (final h in [22, 23, 24, 25]) DateTime.utc(2026, 3, 3, h)
      ]);
      expect(run(Vwap(), d)[0], [1, 1.5, 3, 3.5]);
      expect(run(Vwap(hourOffset: 1), d)[0], [1, 2, 2.5, 3]);
      expect(run(Vwap(hourOffset: 7), d)[0], [1, 1.5, 2, 2.5]);
    });

    test('weeks start on Monday, also across a new year', () {
      final d = at([
        DateTime.utc(2026, 12, 31), // Thursday
        DateTime.utc(2027, 1, 3), // Sunday
        DateTime.utc(2027, 1, 4), // Monday
        DateTime.utc(2027, 1, 8),
      ]);
      expect(run(Vwap(anchor: VwapAnchor.week), d)[0], [1, 1.5, 3, 3.5]);
      expect(run(Vwap(anchor: VwapAnchor.month), d)[0], [1, 2, 2.5, 3]);
    });

    test('weighs by volume; none without it, and comes back', () {
      final got = run(
          Vwap(),
          series(const [
            Bar(time: 0, open: 1, high: 1, low: 1, close: 1, volume: 0),
            Bar(time: 1, open: 2, high: 2, low: 2, close: 2, volume: 1),
            Bar(time: 2, open: 6, high: 6, low: 6, close: 6, volume: 3),
          ]))[0];
      expect(got[0].isNaN, isTrue);
      expect(got.sublist(1), [2, 5]);
    });

    test('settings', () {
      expect(() => Vwap(hourOffset: 15), throwsArgumentError);
      expect(() => Vwap(hourOffset: -13), throwsArgumentError);
      expect(Vwap().choices, {
        'anchor': ['day', 'week', 'month']
      });
    });
  });

  test('ADX: equals KLineChart once the start has died out', () {
    // KLineChart also counts bar 0, which has no bar before it.
    expectPlots(run(Adx(), s), oracle('DMI'), 'DMI', from: 480);
    final x = Adx();
    expect(x.placement, IndicatorPlacement.pane);
  });

  test('ADX from bar 1 on', () {
    final up = <double>[nan], down = <double>[nan];
    for (var i = 1; i < bars.length; i++) {
      final u = h[i] - h[i - 1], d = l[i - 1] - l[i];
      up.add(u > d && u > 0 ? u : 0);
      down.add(d > u && d > 0 ? d : 0);
    }
    final tr = rma([nan, ...trueRange(bars).skip(1)], 5);
    final plus = both(rma(up, 5), tr, (a, b) => 100 * a / b);
    final minus = both(rma(down, 5), tr, (a, b) => 100 * a / b);
    final dx = both(plus, minus, (a, b) => 100 * (a - b).abs() / (a + b));
    expectPlots(run(Adx(diPeriod: 5, adxPeriod: 3), s),
        [plus, minus, rma(dx, 3)], 'adx');
  });
}
