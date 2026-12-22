import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  test('nice steps of 1, 2, 5', () {
    expect(priceTicks(0, 10, 5), [0, 2, 4, 6, 8, 10]);
  });

  test('keeps the ends despite floating point error', () {
    final t = priceTicks(1.1, 1.2, 4);
    expect(t.length, 3);
    expect(t.first, closeTo(1.1, 1e-12));
    expect(t.last, closeTo(1.2, 1e-12));
  });

  test('empty for flat, reversed or non-finite ranges', () {
    expect(priceTicks(1, 1, 5), isEmpty);
    expect(priceTicks(2, 1, 5), isEmpty);
    expect(priceTicks(0, double.infinity, 5), isEmpty);
    expect(priceTicks(0, 1, 0), isEmpty);
  });

  test('huge ranges, as from an absurd indicator setting', () {
    for (final top in [1e19, 1e30, 1e300]) {
      expect(priceTicks(0, top, 5), isNotEmpty, reason: '$top');
    }
  });

  test('scaleTicks: percent ticks are nice percentages', () {
    const s = PriceScale(
        top: 0,
        bottom: 100,
        min: 80,
        max: 120,
        mode: ScaleMode.percent,
        base: 100);
    final t = scaleTicks(s, 4);
    expect(t.length, 5);
    for (final (k, p) in [80.0, 90.0, 100.0, 110.0, 120.0].indexed) {
      expect(t[k], closeTo(p, 1e-9));
    }
  });

  test('scaleTicks: log ticks spread evenly over wide ranges', () {
    const s =
        PriceScale(top: 0, bottom: 100, min: 1, max: 1000, mode: ScaleMode.log);
    final t = scaleTicks(s, 3);
    expect(t.length, 4);
    for (final (k, p) in [1.0, 10.0, 100.0, 1000.0].indexed) {
      expect(t[k], closeTo(p, 1e-9));
    }
    // Narrow log ranges look linear: plain nice prices.
    const n = PriceScale(
        top: 0, bottom: 100, min: 100, max: 110, mode: ScaleMode.log);
    expect(scaleTicks(n, 5), priceTicks(100, 110, 5));
  });

  test('scaleTicks: linear equals priceTicks', () {
    const s = PriceScale(top: 0, bottom: 100, min: 0, max: 10);
    expect(scaleTicks(s, 5), priceTicks(0, 10, 5));
  });
}
