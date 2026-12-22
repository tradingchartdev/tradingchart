import 'drawing.dart';
import 'pane_space.dart';
import 'shape.dart';
import 'tools/lines.dart';
import 'tools/shapes.dart';

/// How a tool's anchors are placed: one per click or tap, or many along one
/// press and drag.
enum Placement { clicks, freehand }

/// Turns a [Drawing] into [Shape]s. One instance per tool type, shared by
/// all its drawings.
abstract class DrawingTool {
  const DrawingTool();

  /// The name stored in [Drawing.tool].
  String get type;

  /// Anchors the user places; -1 for open-ended tools, finished by a double
  /// tap or Enter.
  int get anchorCount;

  /// Fewest anchors it draws with, counting those [complete] adds. A drawing
  /// with fewer is kept but not drawn.
  int get minAnchors => anchorCount < 0 ? 2 : anchorCount;

  Placement get placement => Placement.clicks;

  /// Its anchors keep their place in the pane, not on the chart (see
  /// [PaneSpace.paneFixed]).
  bool get paneFixed => false;

  /// Whether each anchor has a handle. Without, it only moves as a whole.
  bool get hasHandles => true;

  /// The anchors to store for the [placed] ones.
  List<Anchor> complete(List<Anchor> placed, PaneSpace space) => placed;

  DrawingStyle get defaultStyle => const DrawingStyle();
  Map<String, Object?> get defaultProps => const {};

  /// Shapes for [d], in pixels. Called only with at least [minAnchors].
  List<Shape> build(Drawing d, PaneSpace space);
}

/// Tool types to tools. Apps add their own with [register].
final class DrawingToolRegistry {
  DrawingToolRegistry([Iterable<DrawingTool> tools = const []]) {
    tools.forEach(register);
  }

  /// The tools this package ships.
  factory DrawingToolRegistry.standard() => DrawingToolRegistry(const [
        TrendLineTool(),
        HorizontalLineTool(),
        RectangleTool(),
        PolylineTool(),
      ]);

  final _tools = <String, DrawingTool>{};

  /// Adds [tool], replacing a tool of the same type.
  void register(DrawingTool tool) => _tools[tool.type] = tool;

  DrawingTool? operator [](String type) => _tools[type];

  Iterable<String> get types => _tools.keys;
}
