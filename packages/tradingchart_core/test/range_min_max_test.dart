import 'dart:math';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  test('query matches brute force on random data', () {
    final rng = Random(1);
    final lows = List.generate(500, (_) => rng.nextDouble() * 100);
    final highs = [for (final l in lows) l + rng.nextDouble() * 10];
    final r = RangeMinMax()..build(500, (i) => lows[i], (i) => highs[i]);
    for (var k = 0; k < 200; k++) {
      final a = rng.nextInt(500), b = rng.nextInt(500);
      final first = min(a, b), last = max(a, b);
      final q = r.query(first, last);
      expect(q.low, lows.sublist(first, last + 1).reduce(min));
      expect(q.high, highs.sublist(first, last + 1).reduce(max));
    }
  });

  test('set updates a point and grows past capacity', () {
    final r = RangeMinMax()..build(3, (i) => i.toDouble(), (i) => i + 1.0);
    r.set(1, -5, 50);
    expect(r.query(0, 2), (low: -5.0, high: 50.0));
    for (var i = 3; i < 100; i++) {
      r.set(i, i.toDouble(), i + 1.0);
    }
    expect(r.query(50, 99), (low: 50.0, high: 100.0));
    expect(r.query(0, 99).low, -5);
  });

  test('built again with fewer bars it forgets the others', () {
    final r = RangeMinMax();
    for (final n in [100, 70, 64, 1, 0, 65]) {
      r.build(n, (i) => -i.toDouble(), (i) => i.toDouble());
      for (var i = 0; i < n; i++) {
        expect(r.query(i ~/ 2, i), (low: -i.toDouble(), high: i.toDouble()));
      }
      r.set(n, 5, 7);
      expect(r.query(n, n), (low: 5.0, high: 7.0));
      expect(r.query(0, n).high, max(7, n - 1));
    }
  });

  test('non-finite values are ignored', () {
    final r = RangeMinMax()
      ..build(
          3, (i) => i == 1 ? 7 : double.nan, (i) => i == 1 ? 8 : double.nan);
    expect(r.query(0, 2), (low: 7.0, high: 8.0));
    expect(
        r.query(0, 0), (low: double.infinity, high: double.negativeInfinity));
  });
}
