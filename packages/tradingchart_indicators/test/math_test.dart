import 'dart:math' as math;
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:tradingchart_indicators/src/base.dart';
import 'package:tradingchart_indicators/src/math.dart' as m;

import 'checks.dart';
import 'simple.dart' as simple;

void main() {
  final rng = math.Random(3);
  final data = [for (var i = 0; i < 60; i++) (rng.nextInt(20) - 10).toDouble()];

  /// Runs [fill] in two parts split at every bar, with values from [first].
  void check(
      String name,
      void Function(m.Values v, Float64List o, int from, int n, int first) fill,
      List<double> Function(List<double> v) want) {
    test(name, () {
      for (final first in [0, 4]) {
        final input = [
          for (var i = 0; i < 60; i++) i < first ? double.nan : data[i]
        ];
        for (var split = 0; split <= 60; split++) {
          final o = Float64List(60);
          fill((i) => input[i], o, 0, split, first);
          fill((i) => input[i], o, split, 60, first);
          expectPlots([o], [want(input)], '$name first $first split $split');
        }
      }
    });
  }

  for (final p in [1, 2, 7]) {
    check('ema $p', (v, o, a, n, f) => m.smooth(v, o, a, n, p, 2 / (p + 1), f),
        (v) => simple.ema(v, p));
    check('rma $p', (v, o, a, n, f) => m.smooth(v, o, a, n, p, 1 / p, f),
        (v) => simple.rma(v, p));
    check('mean $p', (v, o, a, n, f) => m.average(v, o, a, n, p, f),
        (v) => simple.sma(v, p));
    check('weighted $p', (v, o, a, n, f) => m.weighted(v, o, a, n, p, f),
        (v) => simple.wma(v, p));
    check('highest $p', (v, o, a, n, f) => m.extreme(v, o, a, n, p, 1, f),
        (v) => simple.highest(v, p));
    check('lowest $p', (v, o, a, n, f) => m.extreme(v, o, a, n, p, -1, f),
        (v) => simple.lowest(v, p));
  }

  test('true range uses the close before', () {
    final s = closes([10, 20]);
    expect(m.trueRange(s, 0), 2);
    expect(m.trueRange(s, 1), 11);
  });

  test('deviation of the whole window', () {
    final v = <double>[2, 4, 4, 4, 5, 5, 7, 9];
    expect(m.deviation((i) => v[i], 7, 8, 5), 2);
  });

  test('ids read the same on every platform', () {
    expect(idText(2.0), '2');
    expect(idText(2), '2');
    expect(idText(2.5), '2.5');
    expect(idText('day'), 'day');
  });

  test('checked settings', () {
    expect(() => checkPeriod(0, 'p'), throwsArgumentError);
    expect(() => checkPeriod(5001, 'p'), throwsArgumentError);
    expect(checkPeriod(5000, 'p'), 5000);
    for (final bad in [0.0, -1.0, double.nan, double.infinity]) {
      expect(() => positive(bad, 'm'), throwsArgumentError);
    }
    expect(() => finite(double.nan, 'l'), throwsArgumentError);
    expect(finite(-5, 'l'), -5);
  });
}
