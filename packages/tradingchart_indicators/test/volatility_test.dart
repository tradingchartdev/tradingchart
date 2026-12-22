import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

import 'checks.dart';
import 'simple.dart';

void main() {
  wellBehaved(() => Atr(14), [13]);
  wellBehaved(() => BollingerPercentB(20), [19]);
  wellBehaved(() => BollingerWidth(20), [19]);

  final s = series(oracleBars);
  final c = column(oracleBars, (b) => b.close);

  test('ATR', () {
    expectPlots(run(Atr(14), s), [rma(trueRange(oracleBars), 14)], 'atr');
    // Bar 1 gaps up: from the close at 10 to the high at 21.
    expect(run(Atr(1), closes([10, 20]))[0], [2, 11]);
  });

  test('%B and width from the KLineChart bands', () {
    final [up, mid, down] = oracle('BOLL');
    expectPlots(
        run(BollingerPercentB(20), s),
        [
          [
            for (var i = 0; i < c.length; i++)
              (c[i] - down[i]) / (up[i] - down[i])
          ]
        ],
        '%B');
    expectPlots(
        run(BollingerWidth(20), s),
        [
          [for (var i = 0; i < c.length; i++) (up[i] - down[i]) / mid[i] * 100]
        ],
        'width');
  });

  test('flat prices', () {
    for (final price in [1.1, 0.0]) {
      final flat = series([
        for (var i = 0; i < 60; i++)
          Bar(time: i, open: price, high: price, low: price, close: price),
      ]);
      expect(run(BollingerPercentB(20), flat)[0].last, 0.5);
      expect(run(BollingerWidth(20), flat)[0].last, closeTo(0, 1e-9));
      expect(run(Atr(14), flat)[0].last, 0);
    }
  });

  test('panes, formats, levels', () {
    expect(Atr(14).format, ValueFormat.price);
    expect(BollingerWidth(20).format, ValueFormat.fine);
    expect(BollingerPercentB(20).format, ValueFormat.compact);
    expect([for (final l in BollingerPercentB(20).levels) l.value], [1, 0]);
    for (final x in [Atr(14), BollingerWidth(20), BollingerPercentB(20)]) {
      expect(x.placement, IndicatorPlacement.pane);
    }
  });
}
