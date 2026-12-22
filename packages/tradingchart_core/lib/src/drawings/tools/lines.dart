import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../shape.dart';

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
