import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

BarSeries closes(List<double> cs) => BarSeries()
  ..setAll([
    for (var i = 0; i < cs.length; i++)
      Bar(time: i, open: cs[i], high: cs[i] + 1, low: cs[i] - 1, close: cs[i]),
  ]);

List<double> run(Indicator ind, BarSeries s) {
  final o = [Float64List(256)];
  ind.compute(s, 0, o);
  return o[0].sublist(0, s.length);
}

void main() {
  // Expected values use KLineChart's formulas: SMA seed, then 2/(n+1).
  test('SMA', () {
    final v = run(Sma(3), closes([1, 2, 3, 4, 5]));
    expect(v[0].isNaN && v[1].isNaN, isTrue);
    expect(v.sublist(2), [2, 3, 4]);
  });

  test('EMA', () {
    final v = run(Ema(3), closes([1, 2, 3, 10, 5]));
    expect(v[1].isNaN, isTrue);
    expect(v.sublist(2), [2, 6, 5.5]);
  });

  test('incremental compute matches full compute', () {
    for (final ind in [Sma(3), Ema(3)]) {
      final s = closes([1, 2, 3, 10, 5]);
      final out = [Float64List(256)];
      ind.compute(s, 0, out);
      s.updateLast(const Bar(time: 4, open: 8, high: 9, low: 7, close: 8));
      ind.compute(s, 4, out);
      expect(out[0][4], run(ind, s)[4], reason: ind.id);
    }
  });

  test('period longer than the data gives NaN, no crash', () {
    expect(run(Sma(50), closes([1, 2])).every((x) => x.isNaN), isTrue);
    expect(run(Ema(50), closes([1, 2])).every((x) => x.isNaN), isTrue);
  });

  test('price sources', () {
    final s = closes([4]);
    expect(PriceSource.hl2.of(s, 0), 4);
    expect(PriceSource.high.of(s, 0), 5);
    expect(PriceSource.hlc3.of(s, 0), 4);
  });

  test('bad period throws ArgumentError', () {
    expect(() => Sma(0), throwsArgumentError);
    expect(() => Ema(-1), throwsArgumentError);
  });

  test('JSON round trip through the registry', () {
    final r = IndicatorRegistry();
    final e =
        r.fromJson(Ema(20, source: PriceSource.hl2, color: 0xFF112233).toJson())
            as Ema;
    expect((e.period, e.source, e.color), (20, PriceSource.hl2, 0xFF112233));
    expect(r.fromJson(Sma(5).toJson()).id, 'sma_5_close');
  });

  test('hostile JSON throws FormatException', () {
    final r = IndicatorRegistry();
    expect(() => r.fromJson({'type': 'nope'}), throwsFormatException);
    expect(
        () => r.fromJson(
            {'type': 'sma', 'period': 0, 'source': 'close', 'color': 1}),
        throwsFormatException);
    expect(
        () => r.fromJson(
            {'type': 'sma', 'period': '5', 'source': 'close', 'color': 1}),
        throwsFormatException);
    expect(
        () =>
            r.fromJson({'type': 'sma', 'period': 5, 'source': 'x', 'color': 1}),
        throwsFormatException);
  });

  test('users can register their own types', () {
    final r = IndicatorRegistry()
      ..register('sma2', (j) => Sma(readInt(j, 'p')));
    expect(r.fromJson({'type': 'sma2', 'p': 7}).id, 'sma_7_close');
  });
}
