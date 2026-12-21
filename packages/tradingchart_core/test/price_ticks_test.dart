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
}
