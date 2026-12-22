import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

/// Random bars of one minute each.
List<Bar> bars(int n, Random rng) {
  var close = 100.0;
  return List.generate(n, (i) {
    final open = close;
    close = max(1, open + (rng.nextDouble() - 0.5) * 3);
    return Bar(
        time: i * 60000,
        open: open,
        high: max(open, close) + rng.nextDouble(),
        low: min(open, close) - rng.nextDouble() / 2,
        close: close,
        volume: rng.nextDouble() * 100);
  });
}

void main() {
  test('every indicator of the catalogue is the same with later bars hidden',
      () {
    final rng = Random(3);
    TradingChartController make(int k) => TradingChartController(volume: false)
      ..interval = const Duration(minutes: 1)
      ..addIndicator(indicatorCatalog[k].create());
    for (var k = 0; k < indicatorCatalog.length; k++) {
      final all = bars(300, rng);
      final c = make(k)..setBars(all.sublist(0, 200));
      var to = 200;
      for (var step = 0; step < 40; step++) {
        switch (rng.nextInt(6)) {
          case 0:
            c.updateLast(all[to++]);
          case 1:
            c.setReplayTime(c.previousReplayTime);
          case 2:
            c.setReplayTime(rng.nextInt(260) * 60000);
          default:
            c.setReplayTime(c.nextReplayTime);
        }
        final n = c.bars.length;
        final other = make(k)..setBars(all.sublist(0, n));
        for (final (p, v) in other.plotValues(0).indexed) {
          final mine = c.plotValues(0)[p];
          expect(mine.length, n);
          for (var i = 0; i < n; i++) {
            if (v[i].isNaN && mine[i].isNaN) continue;
            expect(mine[i], closeTo(v[i], 1e-9 * max(1, v[i].abs())),
                reason: '${indicatorCatalog[k].id} plot $p bar $i of $n');
          }
        }
      }
    }
  });
}
