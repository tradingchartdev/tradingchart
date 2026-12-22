import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

import 'checks.dart';
import 'simple.dart';

void main() {
  wellBehaved(() => Wma(9), [8]);
  wellBehaved(() => Hma(9), [10]);
  wellBehaved(() => Rma(7), [6]);
  wellBehaved(() => Dema(9), [16]);
  wellBehaved(() => Tema(9), [24]);
  wellBehaved(() => Vwma(20), [19]);

  final s = series(oracleBars);
  final c = column(oracleBars, (b) => b.close);

  test('core averages equal KLineChart', () {
    expectPlots(run(Sma(20), s), oracle('MA'), 'MA');
    expectPlots(run(Ema(20), s), oracle('EMA'), 'EMA');
  });

  test('equal the simple versions', () {
    void same(Indicator x, Row want) => expectPlots(run(x, s), [want], x.id);
    for (final p in [1, 2, 9, 16, 50]) {
      same(Wma(p), wma(c, p));
      same(Rma(p), rma(c, p));
      final e1 = ema(c, p), e2 = ema(e1, p), e3 = ema(e2, p);
      same(Dema(p), both(e1, e2, (a, b) => 2 * a - b));
      same(Tema(p),
          both(both(e1, e2, (a, b) => 3 * a - 3 * b), e3, (a, b) => a + b));
      final half = math.max(1, p ~/ 2), root = math.sqrt(p).floor();
      same(Hma(p),
          wma(both(wma(c, half), wma(c, p), (a, b) => 2 * a - b), root));
      final v = column(oracleBars, (b) => b.volume);
      same(
          Vwma(p),
          both(windows(both(c, v, (a, b) => a * b), p, sum), windows(v, p, sum),
              (a, b) => a / b));
    }
  });

  test('by hand', () {
    expect(run(Wma(3), closes([1, 2, 3]))[0][2], closeTo(14 / 6, 1e-12));
    expect(run(Rma(2), closes([1, 3, 6]))[0].sublist(1), [2, 4]);
  });

  test('source, title, place', () {
    final x = Wma(1, source: PriceSource.high);
    expect(run(x, closes([1, 2]))[0], [2, 3]);
    expect((x.id, x.title), ('wma_1_high', 'WMA 1'));
    expect(x.placement, IndicatorPlacement.overlay);
    expect(x.format, ValueFormat.price);
  });

  test('VWMA has no value without volume and comes back', () {
    final bars = [
      for (var i = 0; i < 12; i++)
        Bar(
            time: i,
            open: 1,
            high: 1,
            low: 1,
            close: 1,
            volume: i >= 3 && i < 8 ? 0 : 0.1 + i / 7),
    ];
    final v = run(Vwma(3), series(bars))[0];
    expect([
      for (final (i, x) in v.indexed)
        if (x.isNaN) i
    ], [
      0,
      1,
      5,
      6,
      7
    ]);
    expect(v[8], closeTo(1, 1e-12));
  });
}
