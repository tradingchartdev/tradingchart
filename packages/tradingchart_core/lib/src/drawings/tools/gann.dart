import 'dart:math' as math;

import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../props.dart';
import '../shape.dart';
import 'helpers.dart';

const _boxLevels = [
  (0.0, true),
  (0.25, true),
  (0.382, true),
  (0.5, true),
  (0.618, true),
  (0.75, true),
  (1.0, true),
];

const gannTools = <DrawingTool>[
  FunctionTool('gannBox', 2, _box, levels: _boxLevels),
  FunctionTool('gannSquareFixed', 2, _squareFixed),
  FunctionTool('gannSquare', 2, _square),
  FunctionTool('gannFan', 2, _fan),
];

/// Price and time lines at levels of a box.
List<Shape> _box(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final [from, to, ...] = d.anchors;
  return [
    FillShape([a, (x: b.x, y: a.y), b, (x: a.x, y: b.y)]),
    for (final l in levelsProp(d, _boxLevels)) ...[
      if (levelY(s, from.price + (to.price - from.price) * l.value)
          case final y?) ...[
        Segment((x: a.x, y: y), (x: b.x, y: y), color: l.color),
        label((x: math.min(a.x, b.x) - 6, y: y), levelText(l.value),
            align: ShapeTextAlign.right, color: l.color),
      ],
      Segment((
        x: a.x + (b.x - a.x) * l.value,
        y: a.y
      ), (
        x: a.x + (b.x - a.x) * l.value,
        y: b.y
      ), color: l.color),
      label((
        x: a.x + (b.x - a.x) * l.value,
        y: math.max(a.y, b.y) + 10
      ), levelText(l.value), color: l.color),
    ]
  ];
}

List<Shape> _square(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  return _grid(a, b, d.style.lineColor);
}

/// As high as it is wide on screen, whatever the second anchor's price.
List<Shape> _squareFixed(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final side = (b.x - a.x).abs();
  return _grid(
      a, (x: b.x, y: a.y + (b.y > a.y ? side : -side)), d.style.lineColor);
}

/// A 5 x 5 grid with fan lines and arcs from [a].
List<Shape> _grid(Pt a, Pt b, int color) {
  final w = b.x - a.x, h = b.y - a.y;
  final faint = argbWithAlpha(color, 0x66);
  return [
    FillShape([a, (x: b.x, y: a.y), b, (x: a.x, y: b.y)]),
    for (var k = 0; k <= 5; k++) ...[
      Segment(offset(a, w * k / 5, 0), offset(a, w * k / 5, h), color: faint),
      Segment(offset(a, 0, h * k / 5), offset(a, w, h * k / 5), color: faint),
    ],
    for (final m in const [0.25, 0.5, 1.0, 2.0, 4.0])
      Segment(a, m <= 1 ? offset(a, w, h * m) : offset(a, w / m, h)),
    for (var k = 1; k <= 5; k++)
      Polyline(ellipsePoints(a, w * k / 5, h * k / 5, sweep: math.pi / 2)),
  ];
}

/// Rays from the first anchor; 1x1 goes through the second.
List<Shape> _fan(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final w = b.x - a.x, h = b.y - a.y;
  return [
    for (final (m, name) in const [
      (1 / 8, '8x1'),
      (1 / 4, '4x1'),
      (1 / 3, '3x1'),
      (1 / 2, '2x1'),
      (1.0, '1x1'),
      (2.0, '1x2'),
      (3.0, '1x3'),
      (4.0, '1x4'),
      (8.0, '1x8'),
    ])
      ...() {
        final p = m <= 1 ? offset(a, w, h * m) : offset(a, w / m, h);
        return [Segment(a, p, extendEnd: true), label(offset(p, 0, -8), name)];
      }(),
  ];
}
