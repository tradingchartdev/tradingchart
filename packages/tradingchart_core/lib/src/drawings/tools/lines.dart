import 'dart:math' as math;

import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../shape.dart';
import 'helpers.dart';

/// Straight lines through one or two anchors.
const lineTools = <DrawingTool>[
  TrendLineTool(),
  FunctionTool('ray', 2, _ray),
  FunctionTool('infoLine', 2, _infoLine),
  FunctionTool('extendedLine', 2, _extendedLine),
  FunctionTool('trendAngle', 2, _trendAngle),
  HorizontalLineTool(),
  FunctionTool('horizontalRay', 1, _horizontalRay),
  FunctionTool('verticalLine', 1, _verticalLine),
  FunctionTool('crossLine', 1, _crossLine),
];

List<Shape> _ray(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  return [Segment(a, b, extendEnd: true)];
}

List<Shape> _extendedLine(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  return [Segment(a, b, extendStart: true, extendEnd: true)];
}

/// The line with its price change and length in bars.
List<Shape> _infoLine(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final [from, to, ...] = d.anchors;
  final m = middle(a, b);
  return [
    Segment(a, b,
        extendStart: d.style.extendStart, extendEnd: d.style.extendEnd),
    label((x: m.x, y: m.y - 14),
        '${changeText(s, from.price, to.price)}, ${barsText(s, from, to)}'),
  ];
}

/// The line with its angle on screen, up is positive.
List<Shape> _trendAngle(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  final angle = math.atan2(b.y - a.y, b.x - a.x);
  final up = (-angle * 180 / math.pi).toStringAsFixed(1);
  return [
    Segment(a, b,
        extendStart: d.style.extendStart, extendEnd: d.style.extendEnd),
    Segment(a, (x: a.x + 60, y: a.y), dash: LineDash.dotted),
    Arc(a, 40, 0, angle),
    label((x: a.x + 66, y: a.y),
        '${const {'-0.0': '0.0', '-180.0': '180.0'}[up] ?? up}°',
        align: ShapeTextAlign.left),
  ];
}

List<Shape> _horizontalRay(Drawing d, PaneSpace s) {
  final a = s.toPixel(d.anchors[0]);
  return [Segment(a, (x: a.x + 1, y: a.y), extendEnd: true)];
}

List<Shape> _verticalLine(Drawing d, PaneSpace s) =>
    [vertical(s.toPixel(d.anchors[0]).x)];

List<Shape> _crossLine(Drawing d, PaneSpace s) => [
      vertical(s.toPixel(d.anchors[0]).x),
      ...const HorizontalLineTool().build(d, s),
    ];

/// Two anchors joined by a line, extended when the style says so.
final class TrendLineTool extends DrawingTool {
  const TrendLineTool();

  @override
  String get type => 'trendLine';
  @override
  int get anchorCount => 2;

  @override
  List<Shape> build(Drawing d, PaneSpace space) => [
        Segment(space.toPixel(d.anchors[0]), space.toPixel(d.anchors[1]),
            extendStart: d.style.extendStart, extendEnd: d.style.extendEnd),
      ];
}

/// A line across the pane at the anchor's price.
final class HorizontalLineTool extends DrawingTool {
  const HorizontalLineTool();

  @override
  String get type => 'horizontalLine';
  @override
  int get anchorCount => 1;

  @override
  List<Shape> build(Drawing d, PaneSpace space) {
    final p = space.toPixel(d.anchors[0]);
    return [
      Segment(p, (x: p.x + 1, y: p.y), extendStart: true, extendEnd: true)
    ];
  }
}
