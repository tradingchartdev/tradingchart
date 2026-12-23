import 'dart:math';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

Bar bar(int t, [double c = 1]) =>
    Bar(time: t, open: c, high: c + 1, low: c - 1, close: c, volume: 10);

void main() {
  test('setAll stores bars in order', () {
    final s = BarSeries()..setAll([bar(1, 5), bar(2, 6)]);
    expect(s.length, 2);
    expect(s[0], bar(1, 5));
    expect(s.close(1), 6);
    expect(s.time(1), 2);
  });

  test('prepend puts older bars first, many times', () {
    final s = BarSeries()..setAll([bar(100000)]);
    for (var k = 1; k <= 1000; k++) {
      s.prepend([bar(100000 - 2 * k), bar(100000 - 2 * k + 1)]);
    }
    expect(s.length, 2001);
    for (var i = 1; i < s.length; i++) {
      expect(s.time(i), greaterThan(s.time(i - 1)));
    }
    expect(s[2000], bar(100000));
  });

  test('append grows past capacity', () {
    final s = BarSeries();
    for (var t = 0; t < 10000; t++) {
      s.append(bar(t));
    }
    expect(s.length, 10000);
    expect(s.time(0), 0);
    expect(s.time(9999), 9999);
  });

  test('updateLast replaces the last bar', () {
    final s = BarSeries()..setAll([bar(1), bar(2)]);
    s.updateLast(bar(2, 9));
    expect(s.length, 2);
    expect(s.close(1), 9);
  });

  test('rejects bad input', () {
    expect(() => BarSeries().setAll([bar(2), bar(1)]), throwsArgumentError);
    expect(() => BarSeries().setAll([bar(1), bar(1)]), throwsArgumentError);
    expect(
        () => BarSeries().setAll(
            [Bar(time: 1, open: double.nan, high: 1, low: 0, close: 1)]),
        throwsArgumentError);
    expect(
        () => BarSeries()
            .setAll([Bar(time: 1, open: 1, high: 0, low: 1, close: 1)]),
        throwsArgumentError);
    expect(
        () => BarSeries().setAll(
            [Bar(time: 1, open: 1, high: 1, low: 1, close: 1, volume: -1)]),
        throwsArgumentError);
    final s = BarSeries()..setAll([bar(5)]);
    expect(() => s.prepend([bar(5)]), throwsArgumentError);
    expect(() => s.append(bar(5)), throwsArgumentError);
    expect(() => s.updateLast(bar(6)), throwsArgumentError);
    expect(() => BarSeries().updateLast(bar(1)), throwsArgumentError);
    expect(s.length, 1);
  });

  test('operator [] checks the range', () {
    expect(() => BarSeries()[0], throwsRangeError);
  });

  test('countUntil is right in any order, with gaps and after changes', () {
    final rng = Random(4);
    final all = <int>[];
    for (var t = 0; all.length < 300;) {
      all.add(t += 1 + rng.nextInt(rng.nextInt(10) == 0 ? 500 : 5));
    }
    Bar bar(int t) => Bar(time: t, open: 1, high: 1, low: 1, close: 1);
    final b = BarSeries();
    var time = 0;
    for (final (from, to) in [(0, 0), (100, 101), (100, 200), (0, 300)]) {
      b.setAll([for (final t in all.sublist(from, to)) bar(t)]);
      for (var k = 0; k < 3000; k++) {
        time = rng.nextInt(8) == 0 ? rng.nextInt(all.last + 9) : time + 1;
        expect(b.countUntil(time),
            all.sublist(from, to).where((t) => t <= time).length);
      }
    }
    b.setAll([bar(all[50])]);
    b.countUntil(all[50]);
    b.prepend([for (final t in all.take(50)) bar(t)]);
    b.append(bar(all[51]));
    expect(b.countUntil(all[1]), 2);
    expect(b.countUntil(all[50]), 51);
  });
}
