import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

final _oracle = jsonDecode(File('test/oracle.json').readAsStringSync())
    as Map<String, Object?>;

/// 600 made-up bars like EURUSD, 15 minutes each.
final List<Bar> oracleBars = [
  for (final b in (_oracle['bars']! as List).cast<List<Object?>>())
    Bar(
        time: b[0]! as int,
        open: (b[1]! as num).toDouble(),
        high: (b[2]! as num).toDouble(),
        low: (b[3]! as num).toDouble(),
        close: (b[4]! as num).toDouble(),
        volume: (b[5]! as num).toDouble()),
];

/// KLineChart's values for [oracleBars], NaN = none.
List<List<double>> oracle(String name) => [
      for (final plot in ((_oracle['expected']! as Map)[name] as List)
          .cast<List<Object?>>())
        [for (final v in plot) (v as num?)?.toDouble() ?? double.nan],
    ];

final registry = IndicatorRegistry(catalogFactories);

BarSeries series(List<Bar> bars) => BarSeries()..setAll(bars);

/// Bars with these closes, highs 1 above and lows 1 below.
BarSeries closes(List<double> cs, {double volume = 1}) => series([
      for (final (i, c) in cs.indexed)
        Bar(
            time: i * 60000,
            open: c,
            high: c + 1,
            low: c - 1,
            close: c,
            volume: volume),
    ]);

List<Float64List> arrays(Indicator x, int n) => [
      for (var p = 0; p < x.plots.length + x.hiddenCount; p++) Float64List(n),
    ];

/// The plots of [x] over all of [s].
List<List<double>> run(Indicator x, BarSeries s) {
  final out = arrays(x, s.length);
  x.compute(s, 0, out);
  return out.sublist(0, x.plots.length);
}

void expectClose(double a, double b, String why) {
  if (a.isNaN && b.isNaN) return;
  final room = 1e-9 * math.max(1e-3, math.max(a.abs(), b.abs()));
  if (!((a - b).abs() <= room)) fail('$why: $a, expected $b');
}

/// Compares whole plots, from bar [from] on.
void expectPlots(List<List<double>> got, List<List<double>> want, String why,
    {int from = 0}) {
  expect(got.length, want.length, reason: why);
  for (final (p, values) in want.indexed) {
    expect(got[p].length, values.length, reason: why);
    for (var i = from; i < values.length; i++) {
      expectClose(got[p][i], values[i], '$why plot $p bar $i');
    }
  }
}

/// What every indicator must do. [first]: index of the first value per plot;
/// -1 for a plot that may have gaps.
void wellBehaved(Indicator Function() create, List<int> first) {
  final id = create().id;
  final some = oracleBars.sublist(0, 200);

  test('$id: first values', () {
    final x = create();
    final got = run(x, series(some));
    expect(got.length, first.length);
    for (final (p, f) in first.indexed) {
      if (f < 0) continue;
      expect(got[p].indexWhere((v) => v.isFinite), f, reason: 'plot $p');
      expect(got[p].skip(f).every((v) => v.isFinite), isTrue,
          reason: 'plot $p has gaps');
      for (final n in {0, 1, f}) {
        if (n > f) continue;
        expect(
            run(x, series(some.sublist(0, n)))[p].every((v) => v.isNaN), isTrue,
            reason: 'plot $p with $n bars');
      }
    }
  });

  test('$id: bar by bar with ticks equals all at once', () {
    final x = create();
    final s = BarSeries();
    final out = arrays(x, some.length);
    for (final (i, b) in some.indexed) {
      s.append(Bar(
          time: b.time,
          open: b.open,
          high: b.open,
          low: b.open,
          close: b.open));
      x.compute(s, i, out);
      s.updateLast(Bar(
          time: b.time,
          open: b.open,
          high: b.high + 0.01,
          low: b.low - 0.01,
          close: b.low,
          volume: b.volume * 3));
      x.compute(s, i, out);
      s.updateLast(b);
      x.compute(s, i, out);
    }
    expectPlots(out.sublist(0, x.plots.length), run(create(), s), id);
  });

  test('$id: one object serves two charts', () {
    final x = create();
    final a = series(some), b = series(oracleBars.sublist(200, 400));
    final oa = arrays(x, 200), ob = arrays(x, 200);
    x.compute(a, 0, oa);
    x.compute(b, 0, ob);
    x.compute(a, 199, oa);
    x.compute(b, 199, ob);
    expectPlots(oa.sublist(0, first.length), run(create(), a), '$id a');
    expectPlots(ob.sublist(0, first.length), run(create(), b), '$id b');
  });

  test('$id: odd bars never give infinity', () {
    List<Bar> made(double Function(int i) price, double volume,
            {double range = 0}) =>
        [
          for (var i = 0; i < 150; i++)
            Bar(
                time: i * 3600000,
                open: price(i),
                high: price(i) + range,
                low: price(i) - range,
                close: price(i),
                volume: volume),
        ];
    for (final (name, bars) in [
      ('flat', made((_) => 1.1, 5)),
      ('flat, no volume', made((_) => 1.1, 0)),
      ('no volume', made((i) => 100 + i % 7, 0, range: 1)),
      ('zero', made((_) => 0, 0)),
      ('through zero', made((i) => i - 75, 3, range: 1)),
      ('huge', made((i) => 1e12 * (1 + i % 5), 1e12, range: 1e11)),
      ('rising', made((i) => 100.0 + i, 1)),
      ('falling', made((i) => 1000.0 - i, 1)),
    ]) {
      for (final plot in run(create(), series(bars))) {
        expect(plot.any((v) => v.isInfinite), isFalse, reason: name);
      }
    }
  });

  test('$id: JSON', () {
    final x = create();
    final json = x.toJson();
    final back =
        registry.fromJson(jsonDecode(jsonEncode(json)) as Map<String, Object?>);
    expect(back.id, x.id);
    expect(back.toJson(), json);
    expect(registry.fromJson({'type': json['type']}).id, x.id,
        reason: 'missing settings take their defaults');
    for (final key in json.keys.where((k) => k != 'type')) {
      for (final bad in ['x', null, double.nan]) {
        expect(
            () => registry.fromJson({...json, key: bad}), throwsFormatException,
            reason: '$key: $bad');
      }
    }
  });
}
