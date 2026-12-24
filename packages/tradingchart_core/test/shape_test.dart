import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

bool hit(Shape s, double x, double y, [double tol = 8]) =>
    hitTest([s], (x: x, y: y), tol);

void main() {
  test('segment: near the line, not past its ends unless extended', () {
    const s = Segment((x: 0, y: 0), (x: 100, y: 0));
    expect(hit(s, 50, 5), isTrue);
    expect(hit(s, 50, 10), isFalse);
    expect(hit(s, 120, 0), isFalse);
    expect(hit(s, -20, 0), isFalse);
    const ray = Segment((x: 0, y: 0), (x: 100, y: 0), extendEnd: true);
    expect(hit(ray, 5000, 3), isTrue);
    expect(hit(ray, -20, 0), isFalse);
    const back = Segment((x: 0, y: 0), (x: 100, y: 0), extendStart: true);
    expect(hit(back, -5000, 3), isTrue);
  });

  test('a zero-length segment is a point', () {
    const s = Segment((x: 10, y: 10), (x: 10, y: 10), extendEnd: true);
    expect(hit(s, 13, 14), isTrue); // 5 px away
    expect(hit(s, 20, 10), isFalse);
  });

  test('polyline, polygon outline and fill', () {
    const pts = [(x: 0.0, y: 0.0), (x: 100.0, y: 0.0), (x: 100.0, y: 100.0)];
    expect(hit(const Polyline(pts), 100, 50), isTrue);
    expect(hit(const Polyline(pts), 50, 50), isFalse); // no closing edge
    expect(hit(const Polygon(pts), 50, 50), isTrue); // closing edge
    expect(hit(const Polygon(pts), 80, 20), isFalse); // inside, outline only
    expect(hit(const FillShape(pts), 80, 20), isTrue);
    expect(hit(const FillShape(pts), 20, 80), isFalse);
    expect(hit(const Polyline([]), 0, 0), isFalse);
  });

  test('ellipse outline, also rotated', () {
    const circle = Ellipse((x: 100, y: 100), 50, 50);
    expect(hit(circle, 150, 100), isTrue);
    expect(hit(circle, 100, 100), isFalse);
    const tall = Ellipse((x: 100, y: 100), 50, 20, rotation: math.pi / 2);
    expect(hit(tall, 100, 150), isTrue);
    expect(hit(tall, 150, 100), isFalse);
  });

  test('arc: on its sweep only', () {
    // y grows down, so a positive sweep turns clockwise on screen.
    const a = Arc((x: 0, y: 0), 10, 0, math.pi / 2);
    expect(hit(a, 0, 10, 2), isTrue);
    expect(hit(a, 7.07, 7.07, 2), isTrue);
    expect(hit(a, 0, -10, 2), isFalse);
  });

  test('text: an estimated box', () {
    const t = TextShape((x: 0, y: 0), 'abc', size: 10); // 18 x 12
    expect(hit(t, 9, 0, 0), isTrue);
    expect(hit(t, 30, 0, 0), isFalse);
    const c =
        TextShape((x: 0, y: 0), 'abc', size: 10, align: ShapeTextAlign.center);
    expect(hit(c, -8, 0, 0), isTrue);
    expect(hit(c, 12, 0, 0), isFalse);
  });

  test('turned text: its box turns around its place', () {
    // 18 x 12, a quarter to the right: it runs down from its place.
    const t = TextShape((x: 50, y: 50), 'abc', size: 10, turn: math.pi / 2);
    expect(hit(t, 50, 66, 0), isTrue);
    expect(hit(t, 45, 60, 0), isTrue);
    expect(hit(t, 66, 50, 0), isFalse);
    expect(hit(t, 50, 40, 0), isFalse);
    final b = textBox(t);
    expect([b.left, b.top, b.right, b.bottom].map((v) => v.round()),
        [44, 50, 56, 68]);
  });

  test('bounds', () {
    expect(shapeBounds(const []), isNull);
    expect(
        shapeBounds(const [
          Polyline([(x: 1, y: 5), (x: 3, y: -2)]),
          Ellipse((x: 10, y: 10), 2, 4),
        ]),
        (left: 1.0, top: -2.0, right: 14.0, bottom: 14.0));
    final ray = shapeBounds(
        const [Segment((x: 0, y: 0), (x: 1, y: 0), extendEnd: true)])!;
    expect(ray.left, double.negativeInfinity);
    expect(ray.right, double.infinity);
  });

  test('ellipsePoints lie on the ellipse', () {
    const c = (x: 50.0, y: 50.0);
    final pts = ellipsePoints(c, 10, 5);
    expect(pts.first, (x: 60.0, y: 50.0));
    for (final p in pts) {
      final u = (p.x - 50) / 10, v = (p.y - 50) / 5;
      expect(u * u + v * v, closeTo(1, 1e-9));
    }
    final quarter = ellipsePoints(c, 10, 10, sweep: math.pi / 2);
    expect(quarter.last.x, closeTo(50, 1e-9));
    expect(quarter.last.y, closeTo(60, 1e-9));
  });

  test('shapes with unusable coordinates are not drawn, hit or measured', () {
    const good = Segment((x: 0, y: 0), (x: 10, y: 0));
    const last = Polyline([(x: 5, y: 5), (x: 9, y: 9)]);
    const bad = <Shape>[
      Segment((x: double.nan, y: 0), (x: 10, y: 0)),
      Segment((x: 0, y: double.infinity), (x: 10, y: 0)),
      Polygon([(x: 0, y: 0), (x: 1e13, y: 0)]),
      Ellipse((x: 0, y: 0), double.infinity, 1),
      Arc((x: 0, y: 0), 1, double.nan, 1),
      TextShape((x: double.nan, y: 0), 'x', size: 10),
    ];
    expect(drawableShapes([good, ...bad, last]), [good, last]);
    expect(hitTest(bad, (x: 5, y: 0), 8), isFalse);
    expect(shapeBounds([...bad, good]),
        (left: 0.0, top: 0.0, right: 10.0, bottom: 0.0));
  });

  test('lines anchored years off the screen still count', () {
    // A year of one-minute bars at 30 px each.
    const far = Segment((x: -1.6e7, y: 50), (x: -1.6e7 + 1, y: 50),
        extendStart: true, extendEnd: true);
    const fill = FillShape([
      (x: -1.6e7, y: 0),
      (x: 100, y: 0),
      (x: 100, y: 100),
      (x: -1.6e7, y: 100),
    ]);
    expect(drawableShapes(const [far, fill]), const [far, fill]);
    expect(hitTest(const [far], (x: 200, y: 50), 8), isTrue);
    expect(hitTest(const [fill], (x: 50, y: 50), 8), isTrue);
  });
}
