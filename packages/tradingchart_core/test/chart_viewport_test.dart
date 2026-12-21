import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  const v = ChartViewport(barSpacing: 10, rightIndex: 99);

  test('index and x convert both ways', () {
    expect(v.indexToX(99, 800), 795);
    expect(v.xToIndex(795, 800), 99);
  });

  test('pan right shows older bars', () {
    expect(v.pan(50).rightIndex, 94);
  });

  test('zoom keeps the bar under the anchor', () {
    final before = v.xToIndex(400, 800);
    final z = v.zoom(2, 400, 800);
    expect(z.barSpacing, 20);
    expect(z.xToIndex(400, 800), closeTo(before, 1e-9));
  });

  test('zoom clamps bar spacing', () {
    expect(const ChartViewport(barSpacing: 90).zoom(2, 0, 800).barSpacing, 100);
    expect(
        const ChartViewport(barSpacing: 0.6).zoom(0.5, 0, 800).barSpacing, 0.5);
  });

  test('visibleRange adds one bar each side and clamps to data', () {
    expect(v.visibleRange(800, 100), (first: 18, last: 99));
    expect(v.visibleRange(800, 0), isNull);
    expect(v.visibleRange(0, 100), isNull);
    expect(
        const ChartViewport(barSpacing: 10, rightIndex: -50)
            .visibleRange(800, 100),
        isNull);
  });

  test('clamp keeps at least 3 bars on screen', () {
    expect(
        const ChartViewport(barSpacing: 10, rightIndex: -100)
            .clamp(100, 800)
            .rightIndex,
        2);
    expect(
        const ChartViewport(barSpacing: 10, rightIndex: 1000)
            .clamp(100, 800)
            .rightIndex,
        176);
    expect(v.clamp(100, 800), same(v));
  });

  test('followLast leaves room right of the last bar', () {
    expect(v.followLast(100).rightIndex, 104);
    expect(v.followLast(100).barSpacing, 10);
  });
}
