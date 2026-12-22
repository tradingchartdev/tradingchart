import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

import 'checks.dart';
import 'simple.dart';

void main() {
  wellBehaved(Obv.new, [0]);
  wellBehaved(() => Mfi(14), [14]);
  wellBehaved(() => ChaikinMoneyFlow(20), [19]);
  wellBehaved(Pvt.new, [0]);
  wellBehaved(AccumulationDistribution.new, [0]);

  final s = series(oracleBars);
  final bars = oracleBars;
  // Close at the high: all of the volume; at the low: less all of it.
  final flow = column(
      bars,
      (b) =>
          ((b.close - b.low) - (b.high - b.close)) /
          (b.high - b.low) *
          b.volume);

  test('OBV and PVT equal KLineChart', () {
    expectPlots(run(Obv(), s), oracle('OBV'), 'OBV');
    expectPlots(run(Pvt(), s), oracle('PVT'), 'PVT');
  });

  test('MFI', () {
    final typical = column(bars, (b) => (b.high + b.low + b.close) / 3);
    Row side(int sign) => [
          double.nan,
          for (var i = 1; i < bars.length; i++)
            (typical[i] - typical[i - 1]) * sign > 0
                ? typical[i] * bars[i].volume
                : 0,
        ];
    expectPlots(
        run(Mfi(14), s),
        [
          both(windows(side(1), 14, sum), windows(side(-1), 14, sum),
              (up, down) => 100 * up / (up + down))
        ],
        'mfi');
  });

  test('MFI when flows cancel out below zero', () {
    expect(run(Mfi(2), closes([0, 1, -1]))[0].last, 50);
  });

  test('Chaikin money flow', () {
    expectPlots(
        run(ChaikinMoneyFlow(20), s),
        [
          both(windows(flow, 20, sum),
              windows(column(bars, (b) => b.volume), 20, sum), (a, b) => a / b)
        ],
        'cmf');
  });

  test('accumulation/distribution', () {
    var total = 0.0;
    expectPlots(
        run(AccumulationDistribution(), s),
        [
          [for (final f in flow) total += f]
        ],
        'ad');
  });

  test('flat prices and no volume', () {
    for (final volume in [0.0, 5.0]) {
      final flat = series([
        for (var i = 0; i < 60; i++)
          Bar(
              time: i,
              open: 1.1,
              high: 1.1,
              low: 1.1,
              close: 1.1,
              volume: volume),
      ]);
      expect(run(Mfi(14), flat)[0].last, 100);
      for (final x in [
        Obv(),
        ChaikinMoneyFlow(20),
        Pvt(),
        AccumulationDistribution()
      ]) {
        expect(run(x, flat)[0].last, 0, reason: x.id);
      }
    }
  });

  test('panes and levels', () {
    expect([for (final l in Mfi(14).levels) l.value], [80, 20]);
    expect([for (final l in ChaikinMoneyFlow(20).levels) l.value], [0]);
    for (final x in [Obv(), Mfi(14), Pvt(), ChaikinMoneyFlow(20)]) {
      expect(x.placement, IndicatorPlacement.pane);
      expect(x.format, ValueFormat.compact);
    }
  });
}
