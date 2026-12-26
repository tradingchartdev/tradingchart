import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

const minute = 60000;

Bar bar(int i, double c, {double? h, double? l, int step = minute}) => Bar(
    time: i * step, open: c, high: h ?? c, low: l ?? c, close: c, volume: 1);

BarSeries series(List<double> closes) =>
    BarSeries()..setAll([for (final (i, c) in closes.indexed) bar(i, c)]);

List<List<num>> all(BarData b) => [
      for (var i = 0; i < b.length; i++)
        [b.time(i), b.open(i), b.high(i), b.low(i), b.close(i), b.volume(i)]
    ];

List<(double, double)> bodies(BarData b) =>
    [for (var i = 0; i < b.length; i++) (b.open(i), b.close(i))];

/// A walk that is the same each time.
List<Bar> walk(int n, {int seed = 1, int step = minute}) {
  final r = math.Random(seed);
  var c = 100.0;
  return [
    for (var i = 0; i < n; i++)
      () {
        final o = c;
        c = math.max(1, c + (r.nextDouble() - 0.5) * 4);
        return Bar(
            time: i * step,
            open: o,
            high: math.max(o, c) + r.nextDouble(),
            low: math.min(o, c) - r.nextDouble(),
            close: c,
            volume: 1);
      }()
  ];
}

void main() {
  group('renko', () {
    Bricks renko(List<double> closes, [double size = 10]) =>
        Bricks(series(closes), ChartType.renko, size: size);

    test('a brick for each full step, and the one that forms', () {
      expect(bodies(renko([100, 105, 111, 135, 137])),
          [(100, 110), (110, 120), (120, 130), (130, 137)]);
    });

    test('to turn around the price must go two bricks', () {
      expect(bodies(renko([100, 120, 111, 101, 100])),
          [(100, 110), (110, 120), (110, 100), (100, 100)]);
      expect(
          bodies(renko([100, 120, 101])), [(100, 110), (110, 120), (120, 101)]);
    });

    test('bricks start on multiples of the size', () {
      expect(bodies(renko([103, 112])).first, (100, 110));
    });

    test('each has a later time than the one before', () {
      final b = renko([100, 135, 136, 141]);
      expect([for (var i = 0; i < b.length; i++) b.time(i)],
          [0, minute + 1, minute + 2, minute + 3, 3 * minute + 1]);
    });

    test('the wick is how far the price went the other way', () {
      final b = Bricks(
          BarSeries()..setAll([bar(0, 100), bar(1, 104, l: 96), bar(2, 110)]),
          ChartType.renko,
          size: 10);
      expect((b.low(0), b.high(0)), (96, 110));
    });

    test('bricks of the running bar are not settled', () {
      final s = series([100, 110, 131]);
      final b = Bricks(s, ChartType.renko, size: 10);
      expect((b.settled, b.length), (1, 4));
      s.updateLast(bar(2, 115));
      expect(b.update(), 1);
      expect(bodies(b), [(100, 110), (110, 115)]);
    });

    test('update says what changed', () {
      final s = series([100, 110, 121]);
      final b = Bricks(s, ChartType.renko, size: 10);
      s.updateLast(bar(2, 122)); // only the one that forms
      expect(b.update(), 2);
      s.updateLast(bar(2, 131)); // it is full, another one forms
      expect(b.update(), 2);
      s.append(bar(3, 131));
      expect(b.update(), 3);
      expect(b.settled, 3);
    });
  });

  group('range', () {
    Bricks range(List<double> closes) =>
        Bricks(series(closes), ChartType.range, size: 10);

    test('every full bar has the size from low to high', () {
      final b = range([100, 104, 96, 108, 95]);
      expect(all(b).map((x) => x.sublist(1, 5)), [
        [100, 106, 96, 106],
        [106, 108, 98, 98],
        [98, 98, 95, 95],
      ]);
    });

    test('a new week starts a new bar', () {
      const day = 86400000;
      final s = BarSeries()
        ..setAll([
          bar(0, 100, step: day), // Thursday
          for (final (i, c) in [101.0, 102.0].indexed)
            Bar(
                time: 2 * day + i * day,
                open: c,
                high: c,
                low: c,
                close: c), // Saturday, Sunday
        ]);
      expect(bodies(Bricks(s, ChartType.range, size: 10)),
          [(100, 101), (102, 102)]);
      expect(bodies(Bricks(s, ChartType.range, size: 10, days: true)),
          [(100, 102)]);
    });
  });

  for (final type in [ChartType.renko, ChartType.range]) {
    test('$type: live is the same as loaded, each price of a bar too', () {
      final bars = walk(400), r = math.Random(7);
      final s = BarSeries()..setAll(bars.sublist(0, 50));
      final live = Bricks(s, type, size: 3);
      for (final b in bars.skip(50)) {
        for (var k = 0; k < 4; k++) {
          final c =
              k == 3 ? b.close : b.low + r.nextDouble() * (b.high - b.low);
          final now = Bar(
              time: b.time,
              open: b.open,
              high: math.max(c, k == 3 ? b.high : b.open),
              low: math.min(c, k == 3 ? b.low : b.open),
              close: c,
              volume: 1);
          final before = all(live);
          k == 0 ? s.append(now) : s.updateLast(now);
          final from = live.update(), after = all(live);
          expect(after.sublist(0, from), before.sublist(0, from));
        }
        expect(live.close(live.length - 1), b.close);
      }
      expect(all(live), all(Bricks(BarSeries()..setAll(bars), type, size: 3)));
    });

    test('$type: times go up, prices fit', () {
      final b = Bricks(BarSeries()..setAll(walk(2000)), type, size: 0.7);
      for (var i = 0; i < b.length; i++) {
        if (i > 0) expect(b.time(i), greaterThan(b.time(i - 1)));
        expect(b.low(i), lessThanOrEqualTo(math.min(b.open(i), b.close(i))));
        expect(
            b.high(i), greaterThanOrEqualTo(math.max(b.open(i), b.close(i))));
      }
    });

    test('$type: older bars in front do not change the later bricks', () {
      final bars = walk(3000, step: 3600000);
      final whole = all(Bricks(BarSeries()..setAll(bars), type, size: 3));
      final part =
          all(Bricks(BarSeries()..setAll(bars.sublist(1000)), type, size: 3));
      expect(
          whole.sublist(whole.length - 100), part.sublist(part.length - 100));
    });

    test('$type: no bars, one bar', () {
      final s = BarSeries(), b = Bricks(s, type, size: 1);
      expect(b.isEmpty, isTrue);
      s.append(bar(0, 5));
      b.update();
      expect(bodies(b), [(5, 5)]);
    });

    test(
        '$type: a size that is too small grows, a wrong price does not stop it',
        () {
      final b = Bricks(BarSeries()..setAll(walk(3000)), type, size: 0.001);
      expect(b.size, greaterThan(0.001));
      expect(b.length, lessThanOrEqualTo(Bricks.most + Bricks.mostInBar));
      final glitch = Bricks(series([100, 101, 1e6, 101, 102]), type, size: 1);
      expect(glitch.size, 1);
      expect(glitch.close(glitch.length - 1), 102);
    });
  }

  test('the automatic size is the usual move of 14 bars, two digits', () {
    final s = BarSeries()
      ..setAll([
        for (var i = 0; i < 20; i++) bar(i, 1.1, h: 1.10086, l: 1.1),
        bar(20, 1.1, h: 9), // still runs
      ]);
    expect(Bricks.usualSize(s), 0.00086);
    expect(Bricks.usualSize(series([100, 100, 100])), greaterThan(0));
    expect(Bricks.usualSize(BarSeries()), greaterThan(0));
  });
}
