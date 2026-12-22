import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  // Bars at 0, 1000, 2000 and 4000 ms: a gap before the last one.
  final bars = BarSeries()
    ..setAll([
      for (final t in [0, 1000, 2000, 4000])
        Bar(time: t, open: 1, high: 1, low: 1, close: 1)
    ]);
  PaneSpace space({double? interval = 1000, BarData? data}) => PaneSpace(
        bars: data ?? bars,
        viewport: const ChartViewport(barSpacing: 10, rightIndex: 3),
        width: 100,
        scale: const PriceScale(top: 0, bottom: 100, min: 0, max: 10),
        interval: interval,
      );

  test('time to index: bars, gaps, before the first and after the last', () {
    final s = space();
    expect(s.indexOf(1000), 1);
    expect(s.indexOf(3000), 2.5);
    expect(s.indexOf(-2000), -2);
    expect(s.indexOf(6000), 5);
    for (final i in [-2.0, 0.0, 1.0, 2.5, 3.0, 5.0]) {
      expect(s.indexOf(s.timeOf(i)), closeTo(i, 1e-9));
    }
    expect(s.timeOf(2.5), 3000);
  });

  test('anchor to pixel and back, snapped to bars by default', () {
    final s = space();
    expect(s.toPixel((time: 1000, price: 5)), (x: 75.0, y: 50.0));
    expect(s.toAnchor((x: 77, y: 50)), (time: 1000.0, price: 5.0));
    expect(s.toAnchor((x: 77, y: 50), snap: false).time, closeTo(1200, 1e-9));
    // Right of the last bar: whole interval steps.
    expect(s.toAnchor((x: 104, y: 0)).time, 5000);
  });

  test('a missing or bad interval uses the default', () {
    expect(space(interval: null).interval, PaneSpace.defaultInterval);
    expect(space(interval: 0).interval, PaneSpace.defaultInterval);
    expect(space(interval: double.nan).interval, PaneSpace.defaultInterval);
  });

  test('no bars does not throw', () {
    final s = space(data: BarSeries());
    expect(s.toPixel((time: 1000, price: 1)).x.isFinite, isTrue);
    expect(s.toAnchor((x: 50, y: 50)).time.isFinite, isTrue);
  });
}
