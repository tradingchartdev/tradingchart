import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'drawing_helpers.dart';

Map<String, Object?> only(List<double> levels) => {
      'levels': [
        for (final l in levels) [l, 0xFF000000, true]
      ]
    };

void main() {
  test('fibRetracement and fibExtension levels', () {
    final ab = [at(0, 0), at(10, 100)];
    final r = shapesOf('fibRetracement', ab);
    expect(passes(r, 50, 200 - 61.8), isTrue);
    expect(passes(r, 50, 200 - 61.8 + 1), isFalse);
    expect(textsOf(r), contains('0.382 (61.80)'));
    expect(textsOf(r).length, 7);
    final e = shapesOf('fibExtension', [...ab, at(20, 50)]);
    expect(passes(e, 150, 50), isTrue); // level 1 is at 150
    expect(textsOf(e), contains('1.618 (211.80)'));
  });

  test('a level below zero is skipped on a log scale', () {
    final s = shapesOf('fibRetracement', [at(0, 100), at(10, 10)],
        space: gridSpace(
            scale: const PriceScale(
                top: 0, bottom: 200, min: 1, max: 1000, mode: ScaleMode.log)),
        props: only([-1, 0, 1]));
    expect(textsOf(s), ['0 (10.00)', '1 (100.00)']);
  });

  test('fibChannel', () {
    // The line is y = 200 - x, the third anchor is 50 px above it.
    final s = shapesOf('fibChannel', [at(0, 0), at(10, 100), at(5, 100)],
        props: only([0, 0.5, 1]));
    for (final by in [0, 25, 50]) {
      expect(passes(s, 50, 150.0 - by), isTrue, reason: '$by');
    }
  });

  test('fibTimeZones and fibTrendTime', () {
    final z = shapesOf('fibTimeZones', [at(0, 0), at(2, 0)]);
    for (final x in [0.0, 20.0, 40.0, 60.0, 100.0, 160.0, 260.0]) {
      expect(passes(z, x, 10), isTrue, reason: '$x');
    }
    expect(passes(z, 80, 10), isFalse);
    final t = shapesOf('fibTrendTime', [at(0, 0), at(4, 0), at(10, 0)]);
    expect(passes(t, 120, 10), isTrue); // 0.5
    expect(passes(t, 140, 10), isTrue); // 1
  });

  test('fibSpeedFan', () {
    // The box is (0, 200) to (100, 100).
    final s =
        shapesOf('fibSpeedFan', [at(0, 0), at(10, 100)], props: only([0.5]));
    expect(passes(s, 200, 100), isTrue); // through (100, 150)
    expect(passes(s, 100, 0), isTrue); // through (50, 100)
  });

  test('fibCircles, fibArcs', () {
    // (0, 200) to (30, 160): 50 px.
    final ab = [at(0, 0), at(3, 40)];
    final c = shapesOf('fibCircles', ab, props: only([1, 2]));
    expect(passes(c, 50, 200), isTrue);
    expect(passes(c, 0, 100), isTrue);
    final arcs = shapesOf('fibArcs', ab, props: only([1]));
    expect(passes(arcs, 0, 200), isTrue); // on A's side
    expect(passes(arcs, 60, 120), isFalse); // the other side
    final full = shapesOf('fibArcs', ab, props: {
      ...only([1]),
      'fullCircles': true
    });
    expect(passes(full, 60, 120), isTrue);
  });

  test('fibSpiral grows by the golden ratio per quarter turn', () {
    // Centre (100, 100), B (150, 100).
    final ab = [at(10, 100), at(15, 100)];
    const phi = 1.618033988749895;
    final s = shapesOf('fibSpiral', ab);
    expect(passes(s, 150, 100), isTrue);
    expect(passes(s, 100, 100 + 50 * phi), isTrue); // clockwise: down
    expect(passes(s, 100, 100 - 50 / phi), isTrue);
    final back = shapesOf('fibSpiral', ab, props: {'counterclockwise': true});
    expect(passes(back, 100, 100 - 50 * phi), isTrue);
    expect(
        (s.whereType<Polyline>().single).points.length, lessThanOrEqualTo(200));
  });

  test('fibWedge: arcs between two arms', () {
    // Centre (100, 100), arms right and down, 50 px.
    final s = shapesOf('fibWedge', [at(10, 100), at(15, 100), at(10, 20)],
        props: only([0.5, 1]));
    final h = 50 * math.sqrt1_2;
    expect(passes(s, 100 + h, 100 + h), isTrue);
    expect(passes(s, 100 + h / 2, 100 + h / 2), isTrue);
    expect(passes(s, 100 - h, 100 + h), isFalse);
    expect(passes(s, 100, 140), isTrue); // the second arm
    expect(passes(s, 100, 160), isFalse); // as long as the first
  });

  test('gannBox and gannFan', () {
    final ab = [at(0, 0), at(10, 100)]; // (0, 200) to (100, 100)
    final box = shapesOf('gannBox', ab);
    expect(passes(box, 25, 111), isTrue);
    expect(passes(box, 11, 175), isTrue);
    expect(passes(box, 11, 170), isFalse);
    final fan = shapesOf('gannFan', ab);
    expect(passes(fan, 50, 100), isTrue); // twice as steep
    expect(passes(fan, 100, 100), isTrue);
    expect(passes(fan, 200, 100), isTrue); // half as steep
    expect(textsOf(fan), contains('1x1'));
    expect(textsOf(fan).length, 9);
  });

  test('gannSquare and gannSquareFixed', () {
    final ab = [at(0, 0), at(10, 50)]; // (0, 200) to (100, 150)
    final s = shapesOf('gannSquare', ab);
    expect(passes(s, 20, 163), isTrue); // grid, one fifth
    expect(passes(s, 100, 200), isTrue);
    expect(passes(s, 100, 140), isFalse);
    final fixed = shapesOf('gannSquareFixed', ab);
    expect(shapeBounds(fixed),
        (left: 0.0, top: 100.0, right: 100.0, bottom: 200.0));
    final h = 100 * math.sqrt1_2;
    expect(passes(fixed, h, 200 - h), isTrue); // the outer arc and 1x1
    final down = shapesOf('gannSquareFixed', [at(0, 200), at(10, 190)]);
    expect(shapeBounds(down)!.bottom, 100);
  });
}
