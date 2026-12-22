import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

const minute = 60000, hour = 60 * minute, day = 24 * hour;

/// Tuesday.
final t0 = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;

Bar at(int time, double close) => Bar(
    time: time, open: close, high: close, low: close, close: close, volume: 1);

List<Bar> days(int first, int n, {double from = 1, int offset = 0}) =>
    [for (var i = 0; i < n; i++) at(t0 + (first + i) * day + offset, from + i)];

ComparedSeries line(String id, {bool hidden = false}) =>
    ComparedSeries(id: id, color: 0xFFE8710A, hidden: hidden);

/// What line `x` shows at every main bar.
List<double> closes(TradingChartController c, [int first = 0]) {
  final f = c.comparedCloses('x', first);
  return [for (var i = first; i < c.bars.length; i++) f(i)];
}

void main() {
  const nan = double.nan;

  TradingChartController make(List<Bar> main, List<Bar> own,
          {Duration? interval = const Duration(days: 1)}) =>
      TradingChartController()
        ..interval = interval
        ..setBars(main)
        ..addCompared(line('x'))
        ..setComparedBars('x', own);

  group('matching', () {
    test('same times, holes, starts later, ends earlier', () {
      expect(closes(make(days(0, 3), days(0, 3))), [1, 2, 3]);
      expect(closes(make(days(0, 4), [...days(0, 1), ...days(3, 1, from: 9)])),
          [1, 1, 1, 9]);
      expect(closes(make(days(0, 3), days(2, 1))), [nan, nan, 1].map(isSame));
      expect(closes(make(days(0, 3), days(-2, 3))), [3, 3, 3]);
      expect(closes(make(days(0, 2), const [])), [nan, nan].map(isSame));
      expect(closes(make(days(0, 1), days(-1, 4))), [2]);
    });

    test("a coin's weekend over a stock", () {
      // Friday is day 3, Monday day 6.
      final stock = [...days(2, 2), ...days(6, 2)];
      expect(closes(make(stock, days(2, 6))), [1, 2, 5, 6]);
      // Without an interval it is guessed from the smallest gap.
      expect(closes(make(stock, days(2, 6), interval: null)), [1, 2, 5, 6]);
    });

    test('days that start at another hour', () {
      expect(
          closes(make(days(0, 3), days(0, 3, offset: -2 * hour))), [1, 2, 3]);
      expect(
          closes(make(days(0, 3, offset: -2 * hour), days(0, 3))), [1, 2, 3]);
    });

    test('months', () {
      int m(int k) => DateTime.utc(2026, k).millisecondsSinceEpoch;
      final main = [for (var k = 1; k < 13; k++) at(m(k), 1)];
      final own = [for (var k = 1; k < 13; k++) at(m(k) - 2 * hour, k + 0.0)];
      for (final d in [28, 30, 31]) {
        expect(closes(make(main, own, interval: Duration(days: d))),
            [for (var k = 1; k < 13; k++) k]);
      }
    });

    test('from any bar on, and against a slow search', () {
      final rng = Random(3);
      List<Bar> some(int n) {
        var t = t0 + rng.nextInt(20) * minute;
        return [
          for (var i = 0; i < n; i++)
            at(t += (1 + rng.nextInt(4)) * minute, 1 + rng.nextDouble())
        ];
      }

      for (var round = 0; round < 200; round++) {
        final main = some(1 + rng.nextInt(30)), own = some(rng.nextInt(30));
        final c = make(main, own, interval: const Duration(minutes: 1));
        final want = [
          for (final b in main)
            own.where((o) => o.time <= b.time + minute / 2).lastOrNull?.close ??
                nan
        ];
        final first = rng.nextInt(main.length);
        expect(closes(c, first), want.skip(first).map(isSame));
      }
    });
  });

  group('live and older bars', () {
    void same(TradingChartController c, List<Bar> main, List<Bar> own) {
      expect(closes(c), closes(make(main, own)).map(isSame));
      expect(c.comparedBars('x').length, own.length);
    }

    test('either side first', () {
      final main = days(0, 3), own = days(0, 3, from: 5);
      final next = days(3, 1, from: 7).single;
      final c = make(main, own)..updateLast(next);
      same(c, [...main, next], own);
      c.updateCompared('x', next);
      same(c, [...main, next], [...own, next]);
      final d = make(main, own)..updateCompared('x', next);
      same(d, main, [...own, next]);
      d.updateLast(next);
      same(d, [...main, next], [...own, next]);
      final live = at(next.time, 99);
      d.updateCompared('x', live);
      expect(closes(d).last, 99);
      expect(() => d.updateCompared('x', own.first), throwsArgumentError);
    });

    test('older ones', () {
      final main = days(0, 3), own = days(0, 3);
      final c = make(main, own)..prependBars(days(-2, 2));
      same(c, days(-2, 5), own);
      c.setComparedBars('x', days(-2, 5));
      same(c, days(-2, 5), days(-2, 5));
    });

    test('another interval', () {
      final c = make(days(0, 3), days(0, 3, offset: 10 * hour));
      expect(closes(c), [1, 2, 3]);
      c.interval = const Duration(hours: 1);
      expect(closes(c), [nan, 1, 2].map(isSame));
    });
  });

  group('the list', () {
    test('wrong use changes nothing', () {
      final c = TradingChartController();
      for (var i = 0; i < 5; i++) {
        c.addCompared(line('$i'));
      }
      final before = c.comparison;
      var heard = 0;
      c.addListener(() => heard++);
      for (final wrong in <void Function()>[
        () => c.addCompared(line('5')),
        () => c.addCompared(line('1')),
        () => c.changeCompared(line('9')),
        () => c.changeCompared(line('1').copyWith(width: 0)),
        () => c.changeCompared(line('1').copyWith(width: nan)),
        () => c.setComparedBars('9', const []),
        () => c.updateCompared('9', at(0, 1)),
        () => c.comparedBars('9'),
        () => c.setComparison(Comparison(series: [line('a'), line('a')])),
        () => c.setComparison(
            Comparison(series: [for (var i = 0; i < 6; i++) line('$i')])),
      ]) {
        expect(wrong, throwsArgumentError);
      }
      c.removeCompared('9');
      expect((heard, identical(c.comparison, before)), (0, true));
      expect(() => TradingChartController().addCompared(line('')),
          throwsArgumentError);
    });

    test('change, remove, add again', () {
      final c = make(days(0, 3), days(0, 3));
      final before = c.comparison;
      c.updateCompared('x', days(3, 1).single);
      expect(identical(c.comparison, before), isTrue);
      c.changeCompared(line('x').copyWith(name: 'X', hidden: true, width: 3));
      expect(identical(c.comparison, before), isFalse);
      final s = c.comparison.series.single;
      expect((s.name, s.hidden, s.width, s.color), ('X', true, 3, 0xFFE8710A));
      expect(c.comparedBars('x').length, 4);
      final noted = s.noted('No data', canRetry: true);
      expect((noted.note, noted.canRetry, noted.name), ('No data', true, 'X'));
      expect((noted.copyWith(width: 1).note, noted.noted(null).note),
          ('No data', null));
      c
        ..removeCompared('x')
        ..addCompared(line('x'));
      expect(c.comparedBars('x').length, 0);
    });

    test('restoring keeps the bars of those that stay', () {
      final c = make(days(0, 3), days(0, 3))
        ..setComparison(Comparison(series: [line('y'), line('x')]));
      expect(c.comparedBars('x').length, 3);
      expect(c.comparedBars('y').length, 0);
    });
  });

  group('scale', () {
    const main = PaneLayout.mainId;
    PriceScaleSettings s(TradingChartController c) => c.panes.main.scale;

    TradingChartController on(ScaleMode mode, {bool inverted = false}) =>
        TradingChartController()
          ..setScale(main, PriceScaleSettings(mode: mode, inverted: inverted));

    test('percent while comparing', () {
      for (final mode in [ScaleMode.linear, ScaleMode.log]) {
        final c = on(mode)..addCompared(line('a'));
        expect((s(c).mode, s(c).auto), (ScaleMode.percent, true));
        c
          ..addCompared(line('b'))
          ..removeCompared('a');
        expect(s(c).mode, ScaleMode.percent);
        c.removeCompared('b');
        expect((s(c).mode, c.comparison.scaleBefore), (mode, null));
      }
    });

    test('percent and indexed stay', () {
      for (final mode in [ScaleMode.percent, ScaleMode.indexed]) {
        final c = on(mode)..setScale(main, s(on(mode)).manual(1, 2));
        c.addCompared(line('a'));
        expect((s(c).mode, s(c).auto), (mode, false));
        c.removeCompared('a');
        expect((s(c).mode, s(c).auto), (mode, false));
      }
    });

    test("the user's choice stays", () {
      final c = on(ScaleMode.log)..addCompared(line('a'));
      c.setScale(main, s(c).copyWith(mode: ScaleMode.linear));
      expect(c.comparison.scaleBefore, isNull);
      c.setScale(main, s(c).copyWith(mode: ScaleMode.percent));
      c.removeCompared('a');
      expect(s(c).mode, ScaleMode.percent);
    });

    test('stretched and turned over is no other scale', () {
      final c = on(ScaleMode.linear)
        ..setScale(main, s(on(ScaleMode.linear)).manual(1, 2));
      c.addCompared(line('a'));
      expect(s(c).auto, isTrue);
      c
        ..setScale(main, s(c).manual(5, 6))
        ..setScale(main, s(c).copyWith(inverted: true))
        ..removeCompared('a');
      expect((s(c).mode, s(c).auto, s(c).inverted),
          (ScaleMode.linear, true, true));
      final d = on(ScaleMode.linear, inverted: true)..addCompared(line('a'));
      expect(s(d).inverted, isTrue);
      expect(() => d.setScale('nope', const PriceScaleSettings()),
          throwsArgumentError);
      expect(d.comparison.scaleBefore, ScaleMode.linear);
    });

    test('a template', () {
      final linear = TradingChartController().template;
      final c = on(ScaleMode.log)..addCompared(line('a'));
      c.applyTemplate(linear);
      expect(c.comparison.series, hasLength(1));
      c.removeCompared('a');
      expect(s(c).mode, ScaleMode.linear);
    });

    test('restoring', () {
      final c = TradingChartController()
        ..setComparison(
            Comparison(series: [line('a')], scaleBefore: ScaleMode.log));
      expect((s(c).mode, c.comparison.scaleBefore), (ScaleMode.linear, null));
      final d = on(ScaleMode.percent)
        ..setComparison(
            Comparison(series: [line('a')], scaleBefore: ScaleMode.log))
        ..removeCompared('a');
      expect(s(d).mode, ScaleMode.log);
      d
        ..setScale(main, const PriceScaleSettings(mode: ScaleMode.percent))
        ..setComparison(const Comparison(scaleBefore: ScaleMode.log));
      expect(d.comparison.scaleBefore, isNull);
    });
  });

  group('JSON', () {
    final errors = <Object>[];
    Comparison read(Object? json) {
      errors.clear();
      return Comparison.fromJson(json, onError: (e, _) => errors.add(e));
    }

    const good = {'symbol': 'B', 'color': 1, 'width': 1.5, 'hidden': true};

    test('round trip', () {
      final c = Comparison(series: [
        line('A').copyWith(name: 'Long', width: 3).noted('x', canRetry: true),
        line('B', hidden: true)
      ], scaleBefore: ScaleMode.log);
      final json = c.toJson();
      expect(json, {
        'symbols': [
          {'symbol': 'A', 'color': 0xFFE8710A, 'width': 3.0, 'hidden': false},
          {'symbol': 'B', 'color': 0xFFE8710A, 'width': 2.0, 'hidden': true},
        ],
        'scaleBefore': 'log',
      });
      final back = read(json);
      expect(back.toJson(), json);
      expect((back.series.first.name, back.series.first.note), ('A', null));
      expect(errors, isEmpty);
    });

    test('a broken one is left out and reported', () {
      for (final bad in <Object?>[
        null,
        'A',
        {...good, 'symbol': null},
        {...good, 'symbol': ''},
        {...good, 'color': 'red'},
        {...good, 'width': 0},
        {...good, 'width': 9},
        {...good, 'width': nan},
        {...good, 'hidden': 'no'},
      ]) {
        final c = read({
          'symbols': [bad, good]
        });
        expect(c.series.single.id, 'B', reason: '$bad');
        expect(errors, hasLength(1), reason: '$bad');
      }
      expect(
          read({
            'symbols': [good],
            'scaleBefore': 'odd'
          }).scaleBefore,
          isNull);
      expect(errors, hasLength(1));
      expect(read({'symbols': 3}).series, isEmpty);
      expect(errors, hasLength(1));
      expect(read(const <String, Object?>{}).series, isEmpty);
      expect(errors, isEmpty);
      expect(() => read(3), throwsFormatException);
    });

    test('equal ones, and at most five', () {
      final c = read({
        'symbols': [
          good,
          for (var i = 0; i < 7; i++) {...good, 'symbol': '$i'},
          good
        ]
      });
      expect(c.series.map((s) => s.id), ['B', '0', '1', '2', '3']);
      expect(
          read({
            'symbols': [good, good]
          }).series,
          hasLength(1));
    });
  });

  test('changeText', () {
    expect(
        [1.25, -0.4, 0.0, -0.001, 12345.0, 999.99, 1000.0, -1000.0]
            .map(changeText),
        [
          '+1.25%', '-0.40%', '0.00%', '0.00%', '+12.35K%', '+999.99%',
          '+1.00K%', '-1.00K%' //
        ]);
  });
}

/// Equal, or both not a number.
Matcher isSame(num v) => v.isNaN ? isNaN : equals(v);
