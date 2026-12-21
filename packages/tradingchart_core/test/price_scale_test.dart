import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  test('price and y convert both ways', () {
    const s = PriceScale(top: 0, bottom: 100, min: 10, max: 20);
    expect(s.priceToY(10), 100);
    expect(s.priceToY(20), 0);
    expect(s.yToPrice(50), 15);
  });

  test('fit adds the margin', () {
    final s = PriceScale.fit(top: 0, bottom: 100, low: 10, high: 20);
    expect(s.min, 9);
    expect(s.max, 21);
  });

  test('fit handles a flat range', () {
    final s = PriceScale.fit(top: 0, bottom: 100, low: 5, high: 5);
    expect(s.min, closeTo(4.95, 1e-12));
    expect(s.max, closeTo(5.05, 1e-12));
    expect(s.priceToY(5), closeTo(50, 1e-9));
    final z = PriceScale.fit(top: 0, bottom: 100, low: 0, high: 0);
    expect((z.min, z.max), (-1.0, 1.0));
  });
}
