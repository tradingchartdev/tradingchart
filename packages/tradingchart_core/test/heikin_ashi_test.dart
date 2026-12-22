import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

Bar bar(int t, double o, double h, double l, double c) =>
    Bar(time: t, open: o, high: h, low: l, close: c, volume: t + 1.0);

List<double> ohlc(BarData b, int i) =>
    [b.open(i), b.high(i), b.low(i), b.close(i)];

void main() {
  test('hand-computed values', () {
    final s = BarSeries()
      ..setAll([bar(0, 10, 12, 9, 11), bar(1, 11, 13, 10, 12)]);
    final ha = HeikinAshi(s);
    expect(ha.length, 2);
    expect(ohlc(ha, 0), [10.5, 12, 9, 10.5]);
    expect(ohlc(ha, 1), [10.5, 13, 10, 11.5]);
    expect((ha.time(1), ha.volume(1)), (1.0, 2.0));
    expect(ha[1],
        Bar(time: 1, open: 10.5, high: 13, low: 10, close: 11.5, volume: 2));
  });

  test('update follows a replaced and an appended bar', () {
    final s = BarSeries()
      ..setAll([bar(0, 10, 12, 9, 11), bar(1, 11, 13, 10, 12)]);
    final ha = HeikinAshi(s);
    s.updateLast(bar(1, 11, 14, 10, 13));
    ha.update();
    expect(ohlc(ha, 1), [10.5, 14, 10, 12]);
    s.append(bar(2, 13, 13, 12, 12.5));
    ha.update();
    expect(ha.length, 3);
    expect(ohlc(ha, 2), [11.25, 13, 11.25, 12.625]);
  });

  test('incremental equals a full rebuild over many bars', () {
    final s = BarSeries()..setAll([bar(0, 10, 12, 9, 11)]);
    final ha = HeikinAshi(s);
    for (var t = 1; t < 600; t++) {
      final c = 10 + (t * 7919 % 13) / 3;
      s.append(bar(t, c, c + 1, c - 1, c + 0.5));
      ha.update();
      s.updateLast(bar(t, c, c + 2, c - 1, c + 1));
      ha.update();
    }
    final fresh = HeikinAshi(s);
    for (var i = 0; i < s.length; i++) {
      expect(ohlc(ha, i), ohlc(fresh, i));
    }
  });

  test('prepend needs rebuild; empty source is empty', () {
    final s = BarSeries()..setAll([bar(5, 10, 12, 9, 11)]);
    final ha = HeikinAshi(s);
    s.prepend([bar(1, 1, 2, 0.5, 1.5)]);
    ha.rebuild();
    expect(ha.length, 2);
    expect(ohlc(ha, 0), ohlc(HeikinAshi(s), 0));
    expect(HeikinAshi(BarSeries()).isEmpty, isTrue);
  });
}
