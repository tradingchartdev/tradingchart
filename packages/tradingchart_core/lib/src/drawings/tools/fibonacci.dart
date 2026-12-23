import 'dart:math' as math;

import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../props.dart';
import '../shape.dart';
import 'helpers.dart';

const _phi = 1.618033988749895;

const _levels = [
  (0.0, true),
  (0.236, true),
  (0.382, true),
  (0.5, true),
  (0.618, true),
  (0.786, true),
  (1.0, true),
  (1.618, false),
  (2.618, false),
  (3.618, false),
  (4.236, false),
];
const _extensionLevels = [
  (0.0, true),
  (0.236, true),
  (0.382, true),
  (0.5, true),
  (0.618, true),
  (0.786, true),
  (1.0, true),
  (1.618, true),
  (2.618, false),
  (3.618, false),
  (4.236, false),
];
const _timeLevels = [
  (0.0, true),
  (0.382, true),
  (0.5, true),
  (0.618, true),
  (1.0, true),
  (1.382, true),
  (1.618, true),
  (2.0, true),
  (2.618, true),
];
const _fanLevels = [
  (0.25, true),
  (0.382, true),
  (0.5, true),
  (0.618, true),
  (0.75, true),
  (1.0, true),
];
const _zones = [0, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89];

/// Price levels are linear in price on every scale, time levels in bars;
/// circles and arcs are round on screen.
const fibonacciTools = <DrawingTool>[
  FunctionTool('fibRetracement', 2, _retracement,
      levels: _levels, props: infoOff),
  FunctionTool('fibExtension', 3, _extension, levels: _extensionLevels),
  FunctionTool('fibChannel', 3, _channel, levels: _levels),
  FunctionTool('fibTimeZones', 2, _timeZones),
  FunctionTool('fibSpeedFan', 2, _speedFan, levels: _fanLevels),
  FunctionTool('fibTrendTime', 3, _trendTime, levels: _timeLevels),
  FunctionTool('fibCircles', 2, _circles, levels: _extensionLevels),
  FunctionTool('fibSpiral', 2, _spiral, props: {'counterclockwise': false}),
  FunctionTool('fibArcs', 2, _arcs,
      levels: _levels, props: {'fullCircles': false}),
  FunctionTool('fibWedge', 3, _wedge, levels: _levels),
];

const _fillAlpha = 0x18;

/// Level lines between [x0] and [x1], at [from] plus level times [size].
List<Shape> _priceLevels(Drawing d, PaneSpace s, List<(double, bool)> fallback,
    double from, double size, double x0, double x1) {
  final rows = [
    for (final l in levelsProp(d, fallback))
      if (levelY(s, from + l.value * size) case final y?)
        (level: l, price: from + l.value * size, y: y)
  ];
  return [
    for (var i = 1; i < rows.length; i++)
      FillShape([
        (x: x0, y: rows[i - 1].y),
        (x: x1, y: rows[i - 1].y),
        (x: x1, y: rows[i].y),
        (x: x0, y: rows[i].y),
      ], color: argbWithAlpha(rows[i].level.color, _fillAlpha)),
    for (final r in rows) ...[
      Segment((x: x0, y: r.y), (x: x1, y: r.y),
          extendStart: d.style.extendStart,
          extendEnd: d.style.extendEnd,
          color: r.level.color),
      label((x: x0 - 6, y: r.y),
          '${levelText(r.level.value)} (${s.formatPrice(r.price)})',
          align: ShapeTextAlign.right, color: r.level.color),
    ]
  ];
}

/// 0 at the second anchor, 1 at the first.
List<Shape> _retracement(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final [from, to, ...] = d.anchors;
  return [
    ..._priceLevels(d, s, _levels, to.price, from.price - to.price,
        math.min(a.x, b.x), math.max(a.x, b.x)),
    Segment(a, b, dash: LineDash.dashed),
  ];
}

/// The first move, measured again from the third anchor.
List<Shape> _extension(Drawing d, PaneSpace s) {
  final [a, b, c] = pixels(d, s, 3);
  final x0 = math.min(b.x, c.x);
  final width = math.max((c.x - b.x).abs(), 60.0);
  return [
    ..._priceLevels(d, s, _extensionLevels, d.anchors[2].price,
        d.anchors[1].price - d.anchors[0].price, x0, x0 + width),
    Polyline([a, b, c]),
  ];
}

List<Shape> _channel(Drawing d, PaneSpace s) {
  final [a, b, c] = pixels(d, s, 3);
  final by = shiftThrough(a, b, c);
  Pt at(Pt p, double l) => offset(p, by.x * l, by.y * l);
  final levels = levelsProp(d, _levels);
  return [
    for (var i = 1; i < levels.length; i++)
      FillShape([
        at(a, levels[i - 1].value),
        at(b, levels[i - 1].value),
        at(b, levels[i].value),
        at(a, levels[i].value),
      ], color: argbWithAlpha(levels[i].color, _fillAlpha)),
    for (final l in levels) ...[
      Segment(at(a, l.value), at(b, l.value),
          extendStart: d.style.extendStart,
          extendEnd: d.style.extendEnd,
          color: l.color),
      label(offset(at(a, l.value), -6, 0), levelText(l.value),
          align: ShapeTextAlign.right, color: l.color),
    ]
  ];
}

double _barX(PaneSpace s, double index) => s.viewport.indexToX(index, s.width);

/// Vertical lines a Fibonacci number of steps after the first anchor; one
/// step is the distance to the second.
List<Shape> _timeZones(Drawing d, PaneSpace s) {
  final from = s.indexOf(d.anchors[0].time);
  final unit = s.indexOf(d.anchors[1].time) - from;
  return [
    for (final n in unit == 0 ? const [0] : _zones) ...[
      vertical(_barX(s, from + unit * n)),
      label((x: _barX(s, from + unit * n) + 4, y: s.bottom - 10), '$n',
          align: ShapeTextAlign.left),
    ]
  ];
}

/// Vertical lines at levels of the first move's length, from the third
/// anchor.
List<Shape> _trendTime(Drawing d, PaneSpace s) {
  final [a, b, c] = pixels(d, s, 3);
  final [i, j, k] = [for (final x in d.anchors.take(3)) s.indexOf(x.time)];
  return [
    Polyline([a, b, c]),
    for (final l in levelsProp(d, _timeLevels)) ...[
      vertical(_barX(s, k + (j - i) * l.value), color: l.color),
      label((
        x: _barX(s, k + (j - i) * l.value) + 4,
        y: s.bottom - 10
      ), levelText(l.value), align: ShapeTextAlign.left, color: l.color),
    ]
  ];
}

/// Rays from the first anchor through levels of the box's far side (price)
/// and of its top or bottom (time).
List<Shape> _speedFan(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final [from, to, ...] = d.anchors;
  return [
    Polygon([a, (x: b.x, y: a.y), b, (x: a.x, y: b.y)],
        color: argbWithAlpha(d.style.lineColor, 0x66)),
    for (final l in levelsProp(d, _fanLevels)) ...[
      if (levelY(s, from.price + (to.price - from.price) * l.value)
          case final y?) ...[
        Segment(a, (x: b.x, y: y), extendEnd: true, color: l.color),
        label((x: b.x + 6, y: y), levelText(l.value),
            align: ShapeTextAlign.left, color: l.color),
      ],
      if (l.value != 1) ...[
        Segment(a, (x: a.x + (b.x - a.x) * l.value, y: b.y),
            extendEnd: true, color: l.color),
        label((
          x: a.x + (b.x - a.x) * l.value,
          y: b.y + (b.y < a.y ? -10 : 10)
        ), levelText(l.value), color: l.color),
      ]
    ]
  ];
}

/// Circles around the first anchor; 1 passes through the second.
List<Shape> _circles(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final r = distance(a, b);
  return [
    Segment(a, b, dash: LineDash.dashed),
    for (final l in levelsProp(d, _extensionLevels))
      if (l.value > 0) ...[
        Ellipse(a, r * l.value, r * l.value, color: l.color),
        label(offset(a, 0, r * l.value + 8), levelText(l.value),
            color: l.color),
      ]
  ];
}

/// Half circles around the second anchor on the first one's side.
List<Shape> _arcs(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final r = distance(a, b);
  final toA = math.atan2(a.y - b.y, a.x - b.x);
  final full = boolProp(d, 'fullCircles', false);
  return [
    Segment(a, b, dash: LineDash.dashed),
    for (final l in levelsProp(d, _levels))
      if (l.value > 0) ...[
        full
            ? Ellipse(b, r * l.value, r * l.value, color: l.color)
            : Arc(b, r * l.value, toA - math.pi / 2, math.pi, color: l.color),
        label(between(b, a, l.value), levelText(l.value), color: l.color),
      ]
  ];
}

/// A golden spiral around the first anchor through the second: two turns
/// inside it and one outside.
List<Shape> _spiral(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final r = distance(a, b);
  final start = math.atan2(b.y - a.y, b.x - a.x);
  final turn = boolProp(d, 'counterclockwise', false) ? -1 : 1;
  const perTurn = 64; // a multiple of 4: exact at quarter turns
  return [
    Polyline([
      for (var k = -2 * perTurn; k <= perTurn; k++)
        () {
          final radius = r * math.pow(_phi, 4 * k / perTurn);
          final angle = start + turn * 2 * math.pi * k / perTurn;
          return (
            x: a.x + radius * math.cos(angle),
            y: a.y + radius * math.sin(angle)
          );
        }()
    ]),
    Segment(a, b, dash: LineDash.dotted),
  ];
}

/// Arcs around the first anchor between the directions of the other two; 1
/// is as far as the second.
List<Shape> _wedge(Drawing d, PaneSpace s) {
  final [a, b, c] = pixels(d, s, 3);
  final r = distance(a, b), toC = distance(a, c);
  if (!(r > 1e-6 && toC > 1e-6)) return const [];
  final start = math.atan2(b.y - a.y, b.x - a.x);
  var sweep = math.atan2(c.y - a.y, c.x - a.x) - start;
  // The short way round.
  if (sweep > math.pi) sweep -= 2 * math.pi;
  if (sweep < -math.pi) sweep += 2 * math.pi;
  return [
    FillShape([a, ...ellipsePoints(a, r, r, start: start, sweep: sweep)]),
    Segment(a, b),
    Segment(a, between(a, c, r / toC)),
    for (final l in levelsProp(d, _levels))
      if (l.value > 0) ...[
        Arc(a, r * l.value, start, sweep, color: l.color),
        label(between(a, b, l.value), levelText(l.value), color: l.color),
      ]
  ];
}
