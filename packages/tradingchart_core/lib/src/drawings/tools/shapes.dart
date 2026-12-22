import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../shape.dart';

/// Boxes, curves and strokes.
const shapeTools = <DrawingTool>[
  RectangleTool(),
  PolylineTool(),
];

/// A box between two opposite corners, filled and outlined.
final class RectangleTool extends DrawingTool {
  const RectangleTool();

  @override
  String get type => 'rectangle';
  @override
  int get anchorCount => 2;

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
