import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'drawing_helpers.dart';

void main() {
  test('rotatedRectangle: the third anchor sets the half width', () {
    // Centre line (0, 100) to (100, 100), 20 px each side.
    final s =
        shapesOf('rotatedRectangle', [at(0, 100), at(10, 100), at(3, 120)]);
    expect(shapeBounds(s), (left: 0.0, top: 80.0, right: 100.0, bottom: 120.0));
    expect(passes(s, 0, 90), isTrue);
    expect(
        shapesOf('rotatedRectangle', [at(1, 1), at(1, 1), at(3, 9)]), isEmpty);
  });

  test('ellipse and circle', () {
    final e = shapesOf('ellipse', [at(0, 100), at(10, 60)]);
    expect(passes(e, 50, 100), isTrue);
    expect(passes(e, 100, 120), isTrue);
    expect(hitTest(e, (x: 50, y: 120), 0.01), isTrue); // filled
    final c = shapesOf('circle', [at(5, 100), at(8, 60)]);
    expect(passes(c, 100, 100), isTrue);
    expect(passes(c, 50, 150), isTrue);
  });

  test('arc: a circle through three points, a line when they are in line', () {
    final s = shapesOf('arc', [at(0, 100), at(10, 100), at(5, 150)]);
    final arc = s.whereType<Arc>().single;
    expect(arc.radius, closeTo(50, 1e-9));
    expect(arc.center.y, closeTo(100, 1e-9));
    expect(passes(s, 50, 50), isTrue);
    expect(passes(s, 50, 150), isFalse);
    final low = shapesOf('arc', [at(0, 100), at(10, 100), at(5, 50)]);
    expect(passes(low, 50, 150), isTrue);
    expect(passes(low, 50, 50), isFalse);
    final flat = shapesOf('arc', [at(0, 100), at(10, 100), at(5, 100)]);
    expect(flat.single, isA<Segment>());
  });

  test('triangle and curve', () {
    final abc = [at(0, 100), at(10, 100), at(5, 150)];
    final t = shapesOf('triangle', abc);
    expect(passes(t, 25, 75), isTrue);
    expect(hitTest(t, (x: 50, y: 80), 0.01), isTrue);
    final c = shapesOf('curve', abc);
    expect(passes(c, 0, 100), isTrue);
    expect(passes(c, 50, 50), isTrue);
    expect(passes(c, 100, 100), isTrue);
  });

  test('arrow and path end in a head of 12 px at 30 degrees', () {
    final ab = [at(0, 100), at(10, 100)];
    final tipX = 100 - 12 * math.cos(math.pi / 6);
    for (final s in [
      shapesOf('arrow', ab),
      shapesOf('path', [at(0, 50), ...ab, ab.last]),
    ]) {
      expect(passes(s, tipX, 94), isTrue);
      expect(passes(s, tipX, 106), isTrue);
    }
    expect(
        drawableShapes(shapesOf('arrow', [at(1, 1), at(1, 1)])), hasLength(1));
  });

  test('brush and highlighter are freehand strokes without handles', () {
    for (final type in ['brush', 'highlighter']) {
      final tool = toolOf(type);
      expect(tool.placement, ToolPlacement.freehand);
      expect(tool.hasHandles, isFalse);
      expect(tool.anchorCount, -1);
      expect(shapesOf(type, [at(0, 0), at(1, 1), at(2, 0)]).single,
          isA<Polyline>());
    }
    final style = toolOf('highlighter').defaultStyle;
    expect(style.lineWidth, 20);
    expect(style.lineColor >>> 24, 0x66);
  });

  test('text tools show the text setting', () {
    for (final type in [
      'text',
      'anchoredText',
      'note',
      'signpost',
      'balloon'
    ]) {
      final a = type == 'anchoredText' ? (time: 0.5, price: 0.5) : at(5, 100);
      final tool = toolOf(type);
      expect(tool.defaultProps['text'], 'Text');
      final space = gridSpace().fixedIf(tool.paneFixed);
      expect(textsOf(shapesOf(type, [a], space: space, props: {'text': 'Hi'})),
          ['Hi'],
          reason: type);
    }
    expect(toolOf('anchoredText').paneFixed, isTrue);
    final c = shapesOf('callout', [at(0, 100), at(10, 150)]);
    expect(textsOf(c), ['Text']);
    expect(passes(c, 50, 75), isTrue); // tip to box
    expect(textsOf(shapesOf('priceLabel', [at(5, 100)])), ['100.00']);
    expect(textsOf(shapesOf('flag', [at(5, 100)])), isEmpty);
  });

  test('ranges', () {
    final ab = [at(0, 100), at(10, 150)];
    expect(textsOf(shapesOf('priceRange', ab)), ['50.00 (50.00%)']);
    expect(textsOf(shapesOf('dateRange', ab)), ['10 bars, 10m']);
    expect(textsOf(shapesOf('datePriceRange', ab)),
        ['50.00 (50.00%)\n10 bars, 10m']);
    expect(textsOf(shapesOf('dateRange', [at(0, 1), at(24 * 60 + 90, 1)])),
        ['1530 bars, 1d 1h 30m']);
    expect(
        textsOf(shapesOf('dateRange', [at(1, 1), at(0, 1)])), ['-1 bar, -1m']);
  });

  test('longPosition and shortPosition', () {
    for (final (type, sign) in [('longPosition', 1), ('shortPosition', -1)]) {
      final tool = toolOf(type);
      expect((tool.anchorCount, tool.minAnchors), (1, 3));
      final a = tool.complete([at(5, 100)], gridSpace());
      expect(a, [at(5, 100), at(25, 100 + 30 * sign), at(25, 100 - 30 * sign)]);
      final s = shapesOf(type, a);
      expect(textsOf(s), [
        'Target ${sign > 0 ? '30.00 (30.00%)' : '-30.00 (-30.00%)'}',
        'Stop ${sign > 0 ? '-30.00 (-30.00%)' : '30.00 (30.00%)'}',
        'Risk/reward 1.00',
      ]);
      expect(
          textsOf(shapesOf(type, [a[0], a[1], (time: a[2].time, price: 100)])),
          hasLength(2)); // no ratio without risk
    }
  });

  test('a long position on a log scale keeps its stop above zero', () {
    final a = toolOf('longPosition').complete(
        [at(5, 10)],
        gridSpace(
            scale: const PriceScale(
                top: 0, bottom: 200, min: 1, max: 1000, mode: ScaleMode.log)));
    expect(a[2].price, greaterThan(0));
    expect(a[2].price, lessThan(10));
  });

  test('a position with an account and a risk shows the quantity', () {
    final a = [at(5, 100), at(25, 110), at(25, 95)];
    String last(Map<String, Object?> props) =>
        textsOf(shapesOf('longPosition', a, props: props)).last;
    expect(last({'account': 10000, 'risk': 1}), 'Risk/reward 2.00, Qty 20.00');
    for (final props in [
      toolOf('longPosition').defaultProps,
      const <String, Object?>{'account': -5, 'risk': 1},
      const <String, Object?>{'account': 'x', 'risk': 1},
    ]) {
      expect(last(props), 'Risk/reward 2.00');
    }
  });

  test('icons', () {
    expect(iconNames.length, 20);
    final seen = <String>{};
    for (final name in iconNames) {
      final s = shapesOf('icon', [at(10, 100)], props: {'name': name});
      final b = shapeBounds(s)!;
      expect(b.left, greaterThanOrEqualTo(88), reason: name);
      expect(b.right, lessThanOrEqualTo(112), reason: name);
      expect(b.top, greaterThanOrEqualTo(88), reason: name);
      expect(b.bottom, lessThanOrEqualTo(112), reason: name);
      seen.add([
        for (final x in s)
          if (x is FillShape)
            'f${x.points}'
          else if (x is Polyline)
            'l${x.points}'
      ].join());
    }
    expect(seen.length, 20); // all different
    final unknown = shapesOf('icon', [at(10, 100)], props: {'name': 'nope'});
    final star = shapesOf('icon', [at(10, 100)], props: {'name': 'star'});
    expect(
        (unknown.first as FillShape).points, (star.first as FillShape).points);
  });
}
