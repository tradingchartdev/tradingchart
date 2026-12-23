import 'dart:math' as math;

import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../shape.dart';
import 'helpers.dart';

/// Boxes, curves and strokes.
const shapeTools = <DrawingTool>[
  RectangleTool(),
  FunctionTool('rotatedRectangle', 3, _rotatedRectangle),
  FunctionTool('ellipse', 2, _ellipse),
  FunctionTool('circle', 2, _circle),
  FunctionTool('triangle', 3, _triangle),
  FunctionTool('arc', 3, _arc),
  FunctionTool('curve', 3, _curve),
  FunctionTool('path', -1, _path),
  PolylineTool(),
  FunctionTool('brush', -1, _stroke,
      placement: ToolPlacement.freehand, hasHandles: false),
  FunctionTool('highlighter', -1, _stroke,
      placement: ToolPlacement.freehand,
      hasHandles: false,
      defaultStyle: DrawingStyle(lineColor: 0x66F2C94C, lineWidth: 20)),
  FunctionTool('arrow', 2, _arrow, props: infoOff),
];

/// The first two anchors are the centre line, the third sets the half width.
List<Shape> _rotatedRectangle(Drawing d, PaneSpace s) {
  final [a, b, c] = pixels(d, s, 3);
  final length = distance(a, b);
  if (!(length > 1e-6)) return const [];
  final nx = -(b.y - a.y) / length, ny = (b.x - a.x) / length;
  final half = (c.x - a.x) * nx + (c.y - a.y) * ny;
  final dx = nx * half, dy = ny * half;
  final corners = [
    offset(a, dx, dy),
    offset(b, dx, dy),
    offset(b, -dx, -dy),
    offset(a, -dx, -dy),
  ];
  return [FillShape(corners), Polygon(corners)];
}

List<Shape> _filledEllipse(Pt c, double rx, double ry) =>
    [FillShape(ellipsePoints(c, rx, ry)), Ellipse(c, rx, ry)];

/// Inside the box between two corners.
List<Shape> _ellipse(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  return _filledEllipse(
      middle(a, b), (b.x - a.x).abs() / 2, (b.y - a.y).abs() / 2);
}

/// Round on screen, around the first anchor through the second.
List<Shape> _circle(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final r = distance(a, b);
  return _filledEllipse(a, r, r);
}

List<Shape> _triangle(Drawing d, PaneSpace s) {
  final p = pixels(d, s, 3);
  return [FillShape(p), Polygon(p)];
}

/// The circle arc from the first to the second anchor through the third.
List<Shape> _arc(Drawing d, PaneSpace s) {
  final [a, b, c] = pixels(d, s, 3);
  final bx = b.x - a.x, by = b.y - a.y, cx = c.x - a.x, cy = c.y - a.y;
  final cross = 2 * (bx * cy - by * cx);
  final b2 = bx * bx + by * by, c2 = cx * cx + cy * cy;
  final ux = (cy * b2 - by * c2) / cross, uy = (bx * c2 - cx * b2) / cross;
  final r = math.sqrt(ux * ux + uy * uy);
  if (!(r < 1e6)) return [Segment(a, b)]; // in line
  final o = offset(a, ux, uy);
  double angle(Pt p) => math.atan2(p.y - o.y, p.x - o.x);
  final start = angle(a);
  final toB = (angle(b) - start) % (2 * math.pi);
  final toC = (angle(c) - start) % (2 * math.pi);
  return [Arc(o, r, start, toC <= toB ? toB : toB - 2 * math.pi)];
}

/// A quadratic curve whose middle is the third anchor.
List<Shape> _curve(Drawing d, PaneSpace s) {
  final [a, b, c] = pixels(d, s, 3);
  final m = middle(a, b);
  final q = (x: 2 * c.x - m.x, y: 2 * c.y - m.y);
  return [
    Polyline([
      for (var k = 0; k <= 32; k++)
        between(between(a, q, k / 32), between(q, b, k / 32), k / 32)
    ])
  ];
}

List<Shape> _stroke(Drawing d, PaneSpace s) =>
    [Polyline(pixels(d, s, d.anchors.length))];

/// A polyline with an arrowhead at its end.
List<Shape> _path(Drawing d, PaneSpace s) {
  final p = pixels(d, s, d.anchors.length);
  final from = p.lastWhere((q) => q != p.last, orElse: () => p.last);
  return [Polyline(p), ...arrowHead(from, p.last)];
}

List<Shape> _arrow(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  return [Segment(a, b), ...arrowHead(a, b)];
}

/// A box between two opposite corners, filled and outlined.
final class RectangleTool extends DrawingTool {
  const RectangleTool();

  @override
  String get type => 'rectangle';
  @override
  int get anchorCount => 2;
  @override
  Map<String, Object?> get defaultProps => infoOff;

  @override
  List<Shape> build(Drawing d, PaneSpace space) {
    final a = space.toPixel(d.anchors[0]), b = space.toPixel(d.anchors[1]);
    final corners = [a, (x: b.x, y: a.y), b, (x: a.x, y: b.y)];
    return [FillShape(corners), Polygon(corners)];
  }
}

/// Any number of points joined by lines.
final class PolylineTool extends DrawingTool {
  const PolylineTool();

  @override
  String get type => 'polyline';
  @override
  int get anchorCount => -1;

  @override
  List<Shape> build(Drawing d, PaneSpace space) => [
        Polyline([for (final a in d.anchors) space.toPixel(a)])
      ];
}
