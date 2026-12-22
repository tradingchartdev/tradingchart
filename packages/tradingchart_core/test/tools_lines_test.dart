import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'drawing_helpers.dart';

/// Counts how often a close is read.
final class CountingBars implements BarData {
  CountingBars(this.inner);
  final BarData inner;
  int reads = 0;
  @override
  int get length => inner.length;
  @override
  bool get isEmpty => inner.isEmpty;
  @override
  Bar operator [](int i) => inner[i];
  @override
  double time(int i) => inner.time(i);
  @override
  double open(int i) => inner.open(i);
  @override
  double high(int i) => inner.high(i);
  @override
  double low(int i) => inner.low(i);
  @override
  double close(int i) {
    reads++;
    return inner.close(i);
  }

  @override
  double volume(int i) => inner.volume(i);
}

void main() {
  final ab = [at(0, 100), at(10, 50)]; // pixels (0, 100) and (100, 150)

  test('ray and extendedLine', () {
    final ray = shapesOf('ray', ab).single as Segment;
    expect((ray.a, ray.b), ((x: 0.0, y: 100.0), (x: 100.0, y: 150.0)));
    expect((ray.extendStart, ray.extendEnd), (false, true));
    final line = shapesOf('extendedLine', ab).single as Segment;
    expect((line.extendStart, line.extendEnd), (true, true));
  });

  test('infoLine and trendAngle texts', () {
    expect(textsOf(shapesOf('infoLine', ab)), ['-50.00 (-50.00%), 10 bars']);
    expect(textsOf(shapesOf('infoLine', [at(0, 0), at(1, 5)])),
        ['5.00, 1 bar']); // no percent of zero
    final angle = shapesOf('trendAngle', ab);
    expect(textsOf(angle), ['-26.6°']);
    expect(passes(angle, 40, 100), isTrue); // where the arc starts
    expect(textsOf(shapesOf('trendAngle', [at(0, 50), at(5, 100)])), ['45.0°']);
    expect(textsOf(shapesOf('trendAngle', [at(0, 50), at(5, 50)])), ['0.0°']);
    expect(textsOf(shapesOf('trendAngle', [at(5, 50), at(0, 50)])), ['180.0°']);
  });

  test('horizontalRay, verticalLine, crossLine', () {
    final p = [at(5, 50)]; // (50, 150)
    final ray = shapesOf('horizontalRay', p);
    expect(passes(ray, 390, 150), isTrue);
    expect(passes(ray, 40, 150), isFalse);
    final v = shapesOf('verticalLine', p);
    expect(passes(v, 50, 0), isTrue);
    expect(passes(v, 50, 200), isTrue);
    final cross = shapesOf('crossLine', p);
    expect(passes(cross, 50, 0), isTrue);
    expect(passes(cross, 0, 150), isTrue);
  });

  test('parallelChannel, flatTopBottom, disjointChannel', () {
    final abc = [...ab, at(5, 100)]; // C is (50, 100)
    final p = shapesOf('parallelChannel', abc);
    for (final (x, y) in [
      (0.0, 100.0),
      (100.0, 150.0),
      (0.0, 75.0),
      (100.0, 125.0),
      (0.0, 87.5),
      (100.0, 137.5),
    ]) {
      expect(passes(p, x, y), isTrue, reason: '$x, $y');
    }
    final flat = shapesOf('flatTopBottom', abc);
    expect(passes(flat, 0, 100), isTrue);
    expect(passes(flat, 100, 100), isTrue);
    expect(passes(flat, 100, 150), isTrue);
    final dis = shapesOf('disjointChannel', abc);
    expect(passes(dis, 0, 150), isTrue);
    expect(passes(dis, 100, 100), isTrue);
    expect(passes(dis, 25, 137.5), isTrue);
  });

  test('a vertical parallelChannel is moved sideways', () {
    final s = shapesOf('parallelChannel', [at(5, 100), at(5, 50), at(8, 70)]);
    expect(passes(s, 80, 120), isTrue);
  });

  test('regressionTrend: least squares over the closes', () {
    final bars = gridBars([10, 12, 14, 16]);
    final s = shapesOf('regressionTrend', [at(0, 0), at(3, 0)],
        space: gridSpace(bars: bars));
    expect(passes(s, 0, 190), isTrue);
    expect(passes(s, 30, 184), isTrue);
    expect(textsOf(s), ['R 1.000']);
    // Closes 0, 2, 0, 2: slope 0.4, intercept 0.4, deviation sqrt(0.8).
    final z = shapesOf('regressionTrend', [at(3, 0), at(0, 0)],
        space: gridSpace(bars: gridBars([0, 2, 0, 2])));
    expect(passes(z, 0, 200 - 0.4), isTrue);
    expect(passes(z, 0, 200 - 0.4 - 2 * 0.894427), isTrue);
    expect(textsOf(z), ['R 0.447']);
  });

  test('regressionTrend: bounded reads, nothing without bars', () {
    final many = CountingBars(gridBars(List.filled(50000, 100)));
    shapesOf('regressionTrend', [at(0, 0), at(49999, 0)],
        space: gridSpace(bars: many));
    expect(many.reads, inInclusiveRange(4000, 5000));
    for (final n in [0, 1]) {
      expect(
          shapesOf('regressionTrend', [at(0, 0), at(9, 0)],
              space: gridSpace(bars: gridBars(List.filled(n, 1)))),
          isEmpty);
    }
    expect(shapesOf('regressionTrend', [at(100, 0), at(200, 0)]), isEmpty);
  });

  test('pitchforks: origins and outer lines', () {
    // B (100, 60), C (100, 140): their middle M is (100, 100).
    final abc = [at(0, 100), at(10, 140), at(10, 60)];
    for (final (type, x, y) in [
      ('pitchfork', 0.0, 100.0),
      ('schiffPitchfork', 0.0, 80.0),
      ('modifiedSchiffPitchfork', 50.0, 80.0),
      ('insidePitchfork', 50.0, 80.0),
    ]) {
      final s = shapesOf(type, abc);
      final median = s.whereType<Segment>().first;
      expect(median.a, (x: x, y: y), reason: type);
      expect(median.b, (x: 100.0, y: 100.0));
      expect(median.extendEnd, isTrue);
      // Parallel to the median through B and C, or half way to them.
      final reach = type == 'insidePitchfork' ? 20.0 : 40.0;
      final slope = (100 - y) / (100 - x);
      for (final side in [-1, 1]) {
        expect(passes(s, 200, 100 + side * reach + slope * 100), isTrue,
            reason: '$type $side');
      }
      expect(passes(s, 200, 141 + slope * 100), isFalse);
    }
    expect(
        shapesOf('pitchfork', [at(10, 100), at(10, 140), at(10, 60)]), isEmpty);
  });
}
