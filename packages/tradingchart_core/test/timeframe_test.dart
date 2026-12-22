import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

int at(int y, [int m = 1, int d = 1, int h = 0, int min = 0, int s = 0]) =>
    DateTime.utc(y, m, d, h, min, s).millisecondsSinceEpoch;

/// 1-minute bars over about [days] days, with gaps.
List<Bar> minutes(int seed, {double days = 3, int from = 8}) {
  final rng = math.Random(seed);
  final start = at(2026, 12, 4) + from * 60000;
  var close = 100.0;
  return [
    for (var m = 0; m < days * 1440; m++)
      if (rng.nextInt(400) != 0 && !(m > 1800 && m < 2300))
        () {
          final open = close;
          close += rng.nextInt(9) - 4;
          return Bar(
              time: start + m * 60000,
              open: open,
              high: math.max(open, close) + rng.nextInt(3),
              low: math.min(open, close) - rng.nextInt(3),
              close: close,
              volume: rng.nextInt(50).toDouble());
        }(),
  ];
}

/// The simple way: collect, then join.
List<Bar> simple(List<Bar> bars, Timeframe t) {
  final groups = <int, List<Bar>>{};
  for (final b in bars) {
    (groups[t.start(b.time)] ??= []).add(b);
  }
  return [
    for (final MapEntry(key: time, value: g) in groups.entries)
      Bar(
          time: time,
          open: g.first.open,
          high: g.map((b) => b.high).reduce(math.max),
          low: g.map((b) => b.low).reduce(math.min),
          close: g.last.close,
          volume: g.fold(0, (sum, b) => sum + b.volume)),
  ];
}

void main() {
  Timeframe tf(String text) => Timeframe.parse(text);

  test('starts and ends', () {
    void check(String t, int time, int start, int next) {
      final f = tf(t);
      expect((f.start(time), f.next(f.start(time))), (start, next), reason: t);
    }

    check('45S', at(2026, 12, 1, 0, 1, 40), at(2026, 12, 1, 0, 1, 30),
        at(2026, 12, 1, 0, 2, 15));
    check('15', at(2026, 12, 1, 10, 44), at(2026, 12, 1, 10, 30),
        at(2026, 12, 1, 10, 45));
    check('7', at(2026, 12, 1, 23, 59), at(2026, 12, 1, 23, 55),
        at(2026, 12, 2)); // cut at midnight
    check('1D', at(2026, 12, 1, 23), at(2026, 12, 1), at(2026, 12, 2));
    check('1W', at(2027, 1, 1, 5), at(2026, 12, 28), at(2027, 1, 4));
    check('1M', at(2028, 2, 29, 5), at(2028, 2), at(2028, 3));
    check('3M', at(2026, 12, 31), at(2026, 10), at(2027));
    check('1D', at(1969, 12, 31, 5), at(1969, 12, 31), at(1970));
  });

  test('every start is the start of its own bar', () {
    for (final t in ['45S', '7', '240', '3D', '2W', '1M', '5M']) {
      final f = tf(t);
      var s = f.start(at(2026, 11, 28, 13, 5));
      for (var i = 0; i < 40; i++) {
        final n = f.next(s);
        expect(n, greaterThan(s));
        expect(f.start(s), s, reason: t);
        expect(f.start(n - 1), s, reason: t);
        expect(f.start(n), n, reason: t);
        s = n;
      }
    }
  });

  test('text round trip and bad text', () {
    for (final t in ['1S', '45S', '1', '45', '1440', '1D', '3D', '1W', '12M']) {
      expect(tf(t).text, t);
      expect(tf(t), tf(t));
      expect(tf(t).hashCode, tf(t).hashCode);
    }
    for (final t in [
      '', '0', '-5', '1441', '1.5', 'D', '1d', '366D', '53W', '13M', '5 ', //
      '1H', '60S', '5s', '99999999999999999999',
    ]) {
      expect(() => tf(t), throwsFormatException, reason: t);
    }
    expect(() => Timeframe.minutes(0), throwsArgumentError);
    expect(() => Timeframe.seconds(60), throwsArgumentError);
  });

  test('labels', () {
    for (final (t, label) in [
      ('30S', '30s'), ('1', '1m'), ('60', '1h'), ('90', '90m'), //
      ('240', '4h'), ('1440', '24h'), ('1D', '1D'), ('3M', '3M'),
    ]) {
      expect(tf(t).label, label);
      expect(Timeframe.read(label), tf(t));
    }
  });

  test('what a person types', () {
    for (final (typed, t) in [
      ('30s', '30S'), ('30S', '30S'), ('5', '5'), (' 5m ', '5'), //
      ('2h', '120'), ('2H', '120'), ('1d', '1D'), ('1w', '1W'), ('3M', '3M'),
      ('3m', '3'), ('5 m', '5'),
    ]) {
      expect(Timeframe.read(typed), tf(t), reason: typed);
    }
    for (final typed in ['', 'm', 'abc', '0m', '2000m', '25h', '-1', '1.5h']) {
      expect(Timeframe.read(typed), isNull, reason: typed);
    }
  });

  test('in order of length', () {
    final sorted = [
      for (final t in ['1M', '1D', '45S', '1W', '60', '1']) tf(t)
    ]..sort();
    expect(
        [for (final t in sorted) t.text], ['45S', '1', '60', '1D', '1W', '1M']);
  });

  test('what can be built from what', () {
    for (final (b, s) in [
      ('45S', '15S'), ('5', '30S'), ('5', '1'), ('45', '15'), ('1D', '60'), //
      ('1W', '1D'), ('1M', '1D'), ('3M', '1M'), ('1W', '1'), ('2W', '1W'),
    ]) {
      expect(tf(b).canBuildFrom(tf(s)), isTrue, reason: '$b from $s');
    }
    for (final (b, s) in [
      ('45S', '30S'), ('5', '5'), ('5', '3'), ('1', '5'), ('1D', '7'), //
      ('1M', '1W'), ('1W', '2D'), ('1', '1D'),
    ]) {
      expect(tf(b).canBuildFrom(tf(s)), isFalse, reason: '$b from $s');
    }
  });

  test('joined bars equal the simple way', () {
    for (final t in ['5', '7', '60', '1D']) {
      for (var seed = 0; seed < 5; seed++) {
        final bars = minutes(seed), all = simple(bars, tf(t));
        expect(joinBars(bars, tf('1'), tf(t), complete: true), all, reason: t);
        expect(joinBars(bars, tf('1'), tf(t)), all.sublist(1), reason: t);
      }
    }
    expect(joinBars(const [], tf('1'), tf('5')), isEmpty);
    final whole = minutes(1, from: 0);
    expect(joinBars(whole, tf('1'), tf('5')), simple(whole, tf('5')));
  });

  test('live prices build the same bars', () {
    final bars = minutes(3), t = tf('60');
    final built = <Bar>[];
    for (final b in bars) {
      for (final (k, p) in [b.open, b.high, b.low, b.close].indexed) {
        final tick =
            (time: b.time + k, price: p, volume: k == 0 ? b.volume : 0.0);
        if (built.isEmpty) {
          built.add(firstBar(tick, t));
          continue;
        }
        final next = addTick(built.last, tick, t)!;
        next.time == built.last.time ? built.last = next : built.add(next);
      }
    }
    expect(built, simple(bars, t));
  });

  test('a tick from before the last bar is not used', () {
    final last =
        firstBar((time: at(2026, 12, 1, 10), price: 5, volume: 1), tf('5'));
    expect(
        addTick(
            last, (time: at(2026, 12, 1, 9, 59), price: 9, volume: 1), tf('5')),
        isNull);
  });

  test('live prices continue short bars that are not on the UTC grid', () {
    PriceTick tick(int time) => (time: time, price: 1, volume: 0);
    for (final (t, last, time, want) in [
      ('240', at(2026, 12, 1, 22), at(2026, 12, 2, 0, 1), at(2026, 12, 1, 22)),
      ('240', at(2026, 12, 1, 22), at(2026, 12, 2, 2), at(2026, 12, 2, 2)),
      ('240', at(2026, 12, 1, 2), at(2026, 12, 1, 6, 1), at(2026, 12, 1, 6)),
      (
        '60',
        at(2026, 12, 1, 14, 30),
        at(2026, 12, 1, 15, 31),
        at(2026, 12, 1, 15, 30)
      ),
      (
        '60',
        at(2026, 12, 1, 20, 30),
        at(2026, 12, 2, 14, 35),
        at(2026, 12, 2, 14, 30)
      ),
    ]) {
      final bar = Bar(time: last, open: 1, high: 1, low: 1, close: 1);
      expect(addTick(bar, tick(time), tf(t))!.time, want);
    }
    expect(barEnd(at(2026, 12, 1, 22), tf('240')), at(2026, 12, 2, 2));
  });

  group('server days that start at 22:00 UTC', () {
    PriceTick tick(int time) => (time: time, price: 1, volume: 0);
    int? nextTime(String t, int last, int time) =>
        addTick(firstBar(tick(last), tf('1')), tick(time), tf(t))?.time;

    test('live prices continue the server\'s bars', () {
      final monday = at(2026, 12, 20, 22); // Sunday evening
      expect(nextTime('1D', monday, at(2026, 12, 21, 21, 59)), monday);
      expect(
          nextTime('1D', monday, at(2026, 12, 21, 22)), at(2026, 12, 21, 22));
      expect(nextTime('1D', at(2026, 12, 17, 22), at(2026, 12, 20, 22, 5)),
          monday); // over the weekend
      expect(nextTime('1W', monday, at(2026, 12, 27, 21)), monday);
      expect(
          nextTime('1W', monday, at(2026, 12, 27, 23)), at(2026, 12, 27, 22));
      final december = at(2026, 11, 30, 22);
      expect(nextTime('1M', december, at(2026, 12, 31, 21)), december);
      expect(
          nextTime('1M', december, at(2026, 12, 31, 22)), at(2026, 12, 31, 22));
      // Days that start a little after midnight.
      expect(nextTime('1M', at(2026, 12, 1, 3), at(2027, 1, 1, 2)),
          at(2026, 12, 1, 3));
    });

    test('end of a bar', () {
      expect(barEnd(at(2026, 11, 30, 22), tf('1M')), at(2026, 12, 31, 22));
      expect(barEnd(at(2027, 2), tf('1M')), at(2027, 3));
      expect(barEnd(at(2026, 12, 20, 22), tf('1D')), at(2026, 12, 21, 22));
      expect(barEnd(at(2026, 12, 1, 23, 55), tf('7')), at(2026, 12, 2));
    });

    test('an hour later in winter', () {
      final days = [
        for (final (d, h) in [(22, 21), (23, 21), (24, 21), (25, 22), (26, 22)])
          firstBar(tick(at(2026, 10, d, h)), tf('1'))
      ];
      final weeks = joinBars(days, tf('1D'), tf('1W'), complete: true);
      expect(weeks.map((b) => b.volume), hasLength(2));
      expect(weeks.last.time, at(2026, 10, 25, 22));
    });

    test('one minute bar in the evening is no day bar', () {
      final one = [firstBar(tick(at(2026, 12, 1, 23)), tf('1'))];
      expect(joinBars(one, tf('1'), tf('1D'), complete: true).single.time,
          at(2026, 12, 1));
    });

    test('weeks and months hold the right days', () {
      final days = [
        for (var d = 0; d < 40; d++)
          firstBar(tick(at(2026, 11, 29 + d, 22)), tf('1'))
      ];
      expect([for (final b in joinBars(days, tf('1D'), tf('1W'))) b.time],
          [for (var w = 0; w < 6; w++) at(2026, 11, 29 + 7 * w, 22)]);
      expect([for (final b in joinBars(days, tf('1D'), tf('1M'))) b.time],
          [at(2026, 11, 30, 22), at(2026, 12, 31, 22)]);
    });
  });
}
