import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

const _minute = 60000, _hour = 60 * _minute, _day = 24 * _hour;

Bar at(int t, [double c = 1]) =>
    Bar(time: t, open: c, high: c, low: c, close: c, volume: 1);

int utc(int y, int m, [int d = 1, int h = 0]) =>
    DateTime.utc(y, m, d, h).millisecondsSinceEpoch;

List<int> times(BarData b) =>
    [for (var i = 0; i < b.length; i++) b.time(i).toInt()];

/// All that a chart shows of its data.
void expectSame(TradingChartController a, TradingChartController b) {
  final n = b.bars.length;
  expect(times(a.bars), times(b.bars));
  if (n == 0) return;
  for (final (x, y) in [(a.bars, b.bars), (a.seriesBars, b.seriesBars)]) {
    expect(x.length, n);
    for (var i = 0; i < n; i++) {
      expect(x[i], y[i]);
    }
  }
  final from = n ~/ 3;
  expect(a.priceRange.query(from, n - 1), b.priceRange.query(from, n - 1));
  for (var k = 0; k < b.indicatorCount; k++) {
    final va = a.plotValues(k), vb = b.plotValues(k);
    for (var p = 0; p < vb.length; p++) {
      final why = '${b.indicatorAt(k).id} plot $p';
      expect(va[p].length, n);
      // Sums in another order differ in their last digit.
      for (var i = 0; i < n; i++) {
        if (va[p][i].isNaN && vb[p][i].isNaN) continue;
        expect(va[p][i], closeTo(vb[p][i], 1e-9), reason: '$why bar $i');
      }
      final ra = a.plotRange(k, p).query(from, n - 1);
      final rb = b.plotRange(k, p).query(from, n - 1);
      if (!rb.low.isFinite) {
        expect(ra, rb);
        continue;
      }
      expect(ra.low, closeTo(rb.low, 1e-9), reason: why);
      expect(ra.high, closeTo(rb.high, 1e-9), reason: why);
    }
  }
}

void main() {
  /// 100 one-minute bars, times 0 to 99.
  TradingChartController minutes([int n = 100]) =>
      TradingChartController(volume: false)
        ..setBars([for (var i = 0; i < n; i++) at(i * _minute, i + 1.0)]);

  group('ends', () {
    test('a bar shows when it is over, not one ms before', () {
      final c = minutes();
      c.setReplayTime(10 * _minute);
      expect((c.bars.length, c.loadedBars.length), (10, 100));
      expect(c.replayTime, 10 * _minute);
      c.setReplayTime(10 * _minute - 1);
      expect(c.bars.length, 9);
      c.setReplayTime(null);
      expect(c.bars.length, 100);
      expect(identical(c.bars, c.loadedBars), isTrue);
    });

    test('before the first bar and after the last', () {
      final c = minutes();
      c.setReplayTime(_minute - 1);
      expect(c.bars.isEmpty, isTrue);
      expect(c.nextReplayTime, _minute);
      expect(c.previousReplayTime, null);
      c.setReplayTime(1000 * _minute);
      expect(c.bars.length, 100);
      expect(c.nextReplayTime, null);
      expect(c.previousReplayTime, 99 * _minute);
    });

    test('months end with the month, days where the app says', () {
      final months = [for (var m = 1; m <= 12; m++) utc(2027, m)];
      final c = TradingChartController()
        ..barEnd = ((s) {
          final d = DateTime.fromMillisecondsSinceEpoch(s, isUtc: true);
          return utc(d.year, d.month + 1);
        })
        ..setBars([for (final t in months) at(t)]);
      c.setReplayTime(utc(2027, 3) - 1);
      expect(c.bars.length, 1, reason: 'February has 28 days');
      expect(c.nextReplayTime, utc(2027, 3));
      c.setReplayTime(c.nextReplayTime);
      expect(c.bars.length, 2);
      expect(c.nextReplayTime, utc(2027, 4));

      final days = TradingChartController()
        ..barEnd = ((s) => s + _day)
        ..setBars([for (var d = 1; d <= 5; d++) at(utc(2027, 3, d, 22))]);
      days.setReplayTime(utc(2027, 3, 3, 21));
      expect(days.bars.length, 1);
      days.setReplayTime(utc(2027, 3, 3, 22));
      expect(days.bars.length, 2);
    });

    test('without barEnd the interval counts, also a guessed one', () {
      final c = TradingChartController()
        ..setBars([at(0), at(_hour), at(2 * _hour)]);
      expect(c.endOf(_hour), 2 * _hour);
      c.setReplayTime(_hour);
      expect(c.bars.length, 1);
      expect(c.interval, const Duration(hours: 1), reason: 'of all bars');
      c.interval = const Duration(minutes: 30);
      expect(c.bars.length, 1);
      c.setReplayTime(_hour + 30 * _minute);
      expect(c.bars.length, 2);
      c.interval = const Duration(hours: 1);
      expect(c.bars.length, 1, reason: 'another end, another cut');
    });

    test('steps jump over gaps', () {
      final friday = utc(2027, 3, 5, 21), monday = utc(2027, 3, 8);
      final c = TradingChartController()
        ..interval = const Duration(hours: 1)
        ..setBars([at(friday - _hour), at(friday), at(monday)]);
      c.setReplayTime(friday);
      expect(c.bars.length, 1);
      c.setReplayTime(c.nextReplayTime);
      expect(c.nextReplayTime, monday + _hour);
      c.setReplayTime(c.nextReplayTime);
      expect(c.bars.length, 3);
      // In the middle of the weekend back is still one bar.
      c.setReplayTime(friday + 20 * _hour);
      expect(c.bars.length, 2);
      expect(c.previousReplayTime, friday);
    });
  });

  test('any order of changes gives the same as a new chart with those bars',
      () {
    final rng = Random(7);
    for (var round = 0; round < 200; round++) {
      final all = sampleBars(400, seed: round);
      List<Indicator> indicators() => [
            Volume(),
            Sma(5),
            Ema(7),
            FakeIndicator(const [LinePlot(name: 'a', color: 1)],
                values: (_, i) => i * 1.0, hiddenCount: 1),
          ];
      TradingChartController make() {
        final c = TradingChartController(volume: false)
          ..interval = const Duration(minutes: 1);
        indicators().forEach(c.addIndicator);
        if (round.isOdd) c.chartType = ChartType.heikinAshi;
        return c;
      }

      final c = make();
      var from = 150, to = 200;
      c.setBars(all.sublist(from, to));
      for (var step = 0; step < 25; step++) {
        switch (rng.nextInt(8)) {
          case 0:
            from = max(0, from - 1 - rng.nextInt(40));
            c.prependBars(all.sublist(from,
                from + (c.loadedBars.time(0) - all[from].time) ~/ _minute));
          case 1 || 2:
            final last = all[to - 1];
            c.updateLast(Bar(
                time: last.time,
                open: last.open,
                high: last.high + 1,
                low: last.low - 1,
                close: last.close + 0.5,
                volume: last.volume + 1));
            c.updateLast(last);
            if (to < all.length) c.updateLast(all[to++]);
          case 3 || 4:
            c.setReplayTime(c.nextReplayTime);
          case 5:
            c.setReplayTime(c.previousReplayTime);
          case 6:
            c.setReplayTime(
                all[max(0, from - 5) + rng.nextInt(to - from + 9)].time);
          case 7:
            if (rng.nextInt(3) == 0) {
              from = rng.nextInt(200);
              to = from + 1 + rng.nextInt(100);
              c.setBars(all.sublist(from, to));
            }
        }
        final t = c.replayTime;
        final shown = [
          for (final b in all.sublist(from, to))
            if (t == null || b.time + _minute <= t) b
        ];
        expectSame(c, make()..setBars(shown));
        expect(times(c.loadedBars),
            [for (final b in all.sublist(from, to)) b.time]);
      }
      c.setReplayTime(null);
      expectSame(c, make()..setBars(all.sublist(from, to)));
      c.dispose();
    }
  });

  test('a step back counts nothing again', () {
    final asked = <int>[];
    final c = minutes()
      ..addIndicator(
          FakeIndicator(const [LinePlot(name: 'a', color: 1)], values: (_, i) {
        asked.add(i);
        return i * 1.0;
      }));
    asked.clear();
    c.setReplayTime(50 * _minute);
    c.setReplayTime(c.previousReplayTime);
    expect(asked, isEmpty);
    expect(c.plotValues(0).single.length, 49);
    c.setReplayTime(c.nextReplayTime);
    expect(asked, [49]);
  });

  group('compared', () {
    test('never shows a bar that ended after the moment', () {
      final c = minutes()
        ..interval = const Duration(minutes: 1)
        ..addCompared(const ComparedSeries(id: 'B', color: 1))
        ..setComparedBars(
            'B', [for (var i = 0; i < 100; i++) at(i * _minute, 1000.0 + i)]);
      c.setReplayTime(10 * _minute);
      expect(c.comparedBars('B').length, 10);
      expect(c.comparedCloses('B', 0)(9), 1009);
      c.setReplayTime(c.nextReplayTime);
      expect(c.comparedCloses('B', 0)(10), 1010);
      c.setReplayTime(5 * _minute);
      expect(times(c.comparedBars('B')).last, 4 * _minute);
      c.setReplayTime(null);
      expect(c.comparedBars('B').length, 100);
    });

    test('bars of the future notify nobody, others do', () {
      final c = minutes()
        ..addCompared(const ComparedSeries(id: 'B', color: 1))
        ..setComparedBars('B', [at(0), at(_minute)])
        ..setReplayTime(10 * _minute);
      var calls = 0;
      c.addListener(() => calls++);
      c.updateCompared('B', at(2 * _minute));
      expect(calls, 1);
      c.updateCompared('B', at(50 * _minute));
      c.updateCompared('B', at(50 * _minute, 2));
      expect(calls, 1);
      c.setReplayTime(null);
      expect(c.comparedBars('B').length, 4);
    });
  });

  group('view', () {
    double right(TradingChartController c) => c.viewport.value.rightIndex;
    void look(TradingChartController c, double right) =>
        c.viewport.value = ChartViewport(barSpacing: 8, rightIndex: right);

    test('with the last bar on the screen the room beside it stays', () {
      final c = minutes();
      look(c, 111);
      c.setReplayTime(50 * _minute);
      expect(right(c), 61);
      c.setReplayTime(c.nextReplayTime);
      expect(right(c), 62);
      c.setReplayTime(c.previousReplayTime);
      expect(right(c), 61);
      c.setReplayTime(null);
      expect(right(c), 111);
    });

    test('else the last shown bar goes to the right edge', () {
      final c = minutes();
      look(c, 80);
      c.setReplayTime(50 * _minute);
      expect(right(c), 49 + ChartViewport.rightMarginBars);
    });

    test('a view that is full of shown bars stays', () {
      final c = minutes();
      look(c, 30);
      c.setReplayTime(50 * _minute);
      expect(right(c), 30);
      c.setReplayTime(c.nextReplayTime);
      expect(right(c), 30);
      c.setReplayTime(null);
      expect(right(c), 30);
    });

    test('keepView, and out of an empty chart', () {
      final c = minutes();
      look(c, 103);
      c.setReplayTime(50 * _minute);
      c.setReplayTime(null, keepView: true);
      expect(right(c), 53);
      c.setReplayTime(0);
      expect(c.bars.isEmpty, isTrue);
      c.setReplayTime(20 * _minute);
      expect(right(c), 19 + ChartViewport.rightMarginBars);
    });

    test('older bars move it by as many as show', () {
      final c = TradingChartController()
        ..interval = const Duration(minutes: 1)
        ..setBars([for (var i = 100; i < 200; i++) at(i * _minute)]);
      c.setReplayTime(150 * _minute);
      look(c, 30);
      c.prependBars([for (var i = 50; i < 100; i++) at(i * _minute)]);
      expect(right(c), 80);
      // Nothing shows, then 10 of 50 older ones do.
      c.setReplayTime(10 * _minute);
      expect(c.bars.isEmpty, isTrue);
      c.prependBars([for (var i = 0; i < 50; i++) at(i * _minute)]);
      expect(c.bars.length, 10);
      expect(right(c), 9 + ChartViewport.rightMarginBars);
    });
  });

  test('live prices behind a replay notify nobody', () {
    final c = minutes()..setReplayTime(50 * _minute);
    var calls = 0;
    c.addListener(() => calls++);
    c.viewport.addListener(() => calls++);
    c.updateLast(at(99 * _minute, 7));
    c.updateLast(at(100 * _minute, 8));
    expect(calls, 0);
    expect(c.loadedBars.length, 101);
    c.setReplayTime(50 * _minute);
    expect(calls, 0, reason: 'the same moment');

    // The last loaded bar as the last shown one.
    c.setReplayTime(101 * _minute);
    calls = 0;
    c.updateLast(at(100 * _minute, 9));
    expect(calls, 1);
    expect(c.bars.close(100), 9);
    c.updateLast(at(101 * _minute, 9));
    expect((calls, c.bars.length), (1, 101));
  });

  test('an indicator that changes old bars shows only what was known', () {
    final c = minutes()..addIndicator(TopMark());
    TradingChartController fresh(int n) => minutes(n)..addIndicator(TopMark());
    c.setReplayTime(40 * _minute);
    expectSame(c, fresh(40));
    c.setReplayTime(60 * _minute);
    expectSame(c, fresh(60));
    c.setReplayTime(null);
    // The one before is gone, also from the scale.
    c.updateLast(at(100 * _minute, 500));
    expect(c.plotRange(0, 0).query(0, 99).low, double.infinity);
    expect(c.plotValues(0).single.last, 500);
  });

  testWidgets('no countdown and no timer in a replay; an empty chart paints',
      (tester) async {
    final c = minutes();
    addTearDown(c.dispose);
    var asked = 0;
    await tester.pumpWidget(host(TradingChart(
        controller: c,
        clock: () {
          asked++;
          return DateTime.fromMillisecondsSinceEpoch(50 * _minute + 5,
              isUtc: true);
        })));
    c.setReplayTime(51 * _minute);
    await tester.pump();
    asked = 0;
    await tester.pump(const Duration(seconds: 3));
    c.setReplayTime(52 * _minute);
    await tester.pump();
    expect(asked, 0);

    c
      ..addIndicator(Sma(5))
      ..addIndicator(Osc())
      ..chartType = ChartType.heikinAshi
      ..addCompared(const ComparedSeries(id: 'B', color: 0xFF00FF00))
      ..setComparedBars('B', [at(0)])
      ..setReplayTime(0);
    await tester.pump();
    c.crosshair.value = const Offset(300, 100);
    await tester.pump();
    expect(tester.takeException(), null);
    expect(c.crosshairBar, null);
    expect(c.visibleTimes, null);
    c.setReplayTime(null);
    c.crosshair.value = null;
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(asked, greaterThan(0));
  });

  testWidgets('a drawing over the hidden part lies in the empty space',
      (tester) async {
    final c = minutes();
    addTearDown(c.dispose);
    await tester.pumpWidget(host(TradingChart(controller: c)));
    c.setReplayTime(50 * _minute);
    await tester.pump();
    // Bars 49, 50 and 60 are one step apart, with bars or without.
    expect(c.indexAt(60.0 * _minute), 60);
    expect(c.timeAt(60), 60 * _minute);
    final gap = pixelOf(c, (time: 60.0 * _minute, price: 50)).dx -
        pixelOf(c, (time: 49.0 * _minute, price: 50)).dx;
    expect(gap, closeTo(11 * c.viewport.value.barSpacing, 1e-6));
  });
}
