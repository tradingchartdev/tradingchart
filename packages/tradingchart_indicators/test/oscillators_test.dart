import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

import 'checks.dart';
import 'simple.dart';

void main() {
  wellBehaved(() => Rsi(14), [14]);
  wellBehaved(Macd.new, [33, 25, 33]);
  wellBehaved(Stochastic.new, [15, 17]);
  wellBehaved(StochRsi.new, [29, 31]);
  wellBehaved(Kdj.new, [8, 8, 8]);
  wellBehaved(() => Cci(20), [19]);
  wellBehaved(() => WilliamsR(14), [13]);
  wellBehaved(() => Roc(9), [9]);
  wellBehaved(() => Momentum(10), [10]);
  wellBehaved(AwesomeOscillator.new, [33]);
  wellBehaved(() => Trix(18), [52]);

  final s = series(oracleBars);
  final c = column(oracleBars, (b) => b.close);
  final h = column(oracleBars, (b) => b.high);
  final l = column(oracleBars, (b) => b.low);
  final all = <Indicator>[
    Rsi(14),
    Macd(),
    Stochastic(),
    StochRsi(),
    Kdj(),
    Cci(20),
    WilliamsR(14),
    Roc(9),
    Momentum(10),
    AwesomeOscillator(),
    Trix(18),
  ];

  group('equals KLineChart', () {
    for (final (x, name) in [
      (Rsi(14), 'RSI'),
      (Macd(), 'MACD'),
      (Kdj(), 'KDJ'),
      (Cci(20), 'CCI'),
      (WilliamsR(14), 'WR'),
      (Roc(9), 'ROC'),
      (Momentum(10), 'MTM'),
      (AwesomeOscillator(), 'AO'),
    ]) {
      test(name, () => expectPlots(run(x, s), oracle(name), name));
    }

    test('TRIX, whose first value there is a made-up 0', () {
      expectPlots(run(Trix(18), s), oracle('TRIX'), 'TRIX', from: 52);
    });
  });

  Row place(Row v, Row high, Row low, int p) {
    final top = highest(high, p), bottom = lowest(low, p);
    return [
      for (var i = 0; i < v.length; i++)
        100 * (v[i] - bottom[i]) / (top[i] - bottom[i]),
    ];
  }

  test('Stochastic', () {
    for (final (p, k, d) in [(14, 3, 3), (5, 1, 2)]) {
      final slow = sma(place(c, h, l, p), k);
      expectPlots(run(Stochastic(period: p, smooth: k, dPeriod: d), s),
          [slow, sma(slow, d)], 'stoch $p');
    }
  });

  test('StochRSI', () {
    final rsi = run(Rsi(14), s)[0];
    final k = sma(place(rsi, rsi, rsi, 10), 3);
    expectPlots(run(StochRsi(stochPeriod: 10), s), [k, sma(k, 3)], 'stochrsi');
  });

  test('flat prices', () {
    // 1.1 added 20 times and divided by 20 is not exactly 1.1.
    for (final price in [1.1, 0.0]) {
      final flat = series([
        for (var i = 0; i < 100; i++)
          Bar(time: i, open: price, high: price, low: price, close: price),
      ]);
      double last(Indicator x, [int plot = 0]) => run(x, flat)[plot].last;
      expect(last(Rsi(14)), 100);
      for (final x in [Stochastic(), StochRsi(), Kdj()]) {
        expect(last(x), closeTo(50, 1e-9), reason: x.id);
        expect(last(x, 1), closeTo(50, 1e-9), reason: x.id);
      }
      expect(last(WilliamsR(14)), -50);
      expect(last(Cci(20)), 0);
      expect(last(Roc(9)), 0);
      expect(last(Trix(18)), closeTo(0, 1e-9));
    }
  });

  test('MACD with fast above slow, periods of 1', () {
    final x = run(Macd(fast: 26, slow: 12), s);
    expect(x[1].indexWhere((v) => v.isFinite), 25);
    for (final x in [
      Macd(fast: 1, slow: 1, signal: 1),
      Stochastic(period: 1, smooth: 1, dPeriod: 1),
      StochRsi(rsiPeriod: 1, stochPeriod: 1, smooth: 1, dPeriod: 1),
      Kdj(period: 1, kPeriod: 1, dPeriod: 1),
      AwesomeOscillator(fast: 1, slow: 1),
      Rsi(1),
      Cci(1),
      WilliamsR(1),
      Trix(1),
      Roc(1),
      Momentum(1),
    ]) {
      for (final plot in run(x, s)) {
        expect(plot.skip(5).every((v) => v.isFinite), isTrue, reason: x.id);
      }
    }
  });

  test('levels follow the settings, in any order', () {
    List<double> levels(Indicator x) => [for (final l in x.levels) l.value];
    expect(levels(Rsi(14)), [70, 30]);
    expect(levels(Rsi(14, upper: 20, lower: 80)), [20, 80]);
    expect(levels(Stochastic()), [80, 20]);
    expect(levels(StochRsi()), [80, 20]);
    expect(levels(Kdj()), [80, 20]);
    expect(levels(Cci(20)), [100, -100]);
    expect(levels(WilliamsR(14)), [-20, -80]);
    for (final x in [Roc(9), Momentum(10), Trix(18)]) {
      expect(levels(x), [0]);
    }
    expect(() => Rsi(14, upper: double.nan), throwsArgumentError);
  });

  test('all open their own pane, with fitting number formats', () {
    for (final x in all) {
      expect(x.placement, IndicatorPlacement.pane, reason: x.id);
      expect(
          x.format,
          switch (x) {
            Macd() || Momentum() || AwesomeOscillator() => ValueFormat.price,
            Trix() => ValueFormat.fine,
            _ => ValueFormat.compact,
          },
          reason: x.id);
    }
    expect(Macd().title, 'MACD 12 26 9');
    expect((AwesomeOscillator().plots.single as HistogramPlot).colorBy,
        HistogramColorBy.change);
  });

  test('StochRSI rests at 50 when prices stop moving', () {
    for (var seed = 0; seed < 20; seed++) {
      final rng = math.Random(seed);
      var price = 100.0;
      final s = closes([
        for (var i = 0; i < 200; i++)
          i < 100 ? price += rng.nextDouble() - 0.5 : price,
      ]);
      for (final plot in run(StochRsi(), s)) {
        expect(plot.skip(120), everyElement(closeTo(50, 1e-6)),
            reason: 'seed $seed');
      }
    }
  });
}
