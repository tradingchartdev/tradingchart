import 'drawing.dart';
import 'pane_space.dart';
import 'props.dart';
import 'shape.dart';
import 'tools/channels.dart';
import 'tools/fibonacci.dart';
import 'tools/gann.dart';
import 'tools/lines.dart';
import 'tools/measure.dart';
import 'tools/patterns.dart';
import 'tools/pitchforks.dart';
import 'tools/shapes.dart';
import 'tools/text.dart';

/// How a tool's anchors are placed: one per click or tap, or many along one
/// press and drag.
enum ToolPlacement { clicks, freehand }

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

  ToolPlacement get placement => ToolPlacement.clicks;

  /// Its anchors keep their place in the pane, not on the chart (see
  /// [PaneSpace.paneFixed]).
  bool get paneFixed => false;

  /// Whether each anchor has a handle. Without, it only moves as a whole.
  bool get hasHandles => true;

  /// The anchors to store for the [placed] ones.
  List<Anchor> complete(List<Anchor> placed, PaneSpace space) => placed;

  DrawingStyle get defaultStyle => const DrawingStyle();

  /// The tool's own settings. One with a `bool` named `info` has a box with
  /// the way from its first to its second anchor ([measureText]): always when
  /// true, else while it is placed or selected.
  Map<String, Object?> get defaultProps => const {};

  /// Shapes for [d], in pixels. Called only with at least [minAnchors].
  List<Shape> build(Drawing d, PaneSpace space);
}

/// A [DrawingTool] made of values and one drawing function.
final class FunctionTool extends DrawingTool {
  const FunctionTool(
    this.type,
    this.anchorCount,
    this._build, {
    int? minAnchors,
    this.defaultStyle = const DrawingStyle(),
    this.placement = ToolPlacement.clicks,
    this.paneFixed = false,
    this.hasHandles = true,
    List<(double, bool)>? levels,
    Map<String, Object?> props = const {},
    List<Anchor> Function(List<Anchor> placed, PaneSpace space)? complete,
  })  : _minAnchors = minAnchors,
        _levels = levels,
        _props = props,
        _complete = complete;

  @override
  final String type;
  @override
  final int anchorCount;
  @override
  final DrawingStyle defaultStyle;
  @override
  final ToolPlacement placement;
  @override
  final bool paneFixed;
  @override
  final bool hasHandles;

  final List<Shape> Function(Drawing d, PaneSpace space) _build;
  final int? _minAnchors;
  final List<(double, bool)>? _levels;
  final Map<String, Object?> _props;
  final List<Anchor> Function(List<Anchor>, PaneSpace)? _complete;

  @override
  int get minAnchors => _minAnchors ?? super.minAnchors;

  @override
  Map<String, Object?> get defaultProps => {
        ..._props,
        if (_levels != null) 'levels': toolLevelRows(_levels),
      };

  @override
  List<Anchor> complete(List<Anchor> placed, PaneSpace space) =>
      _complete?.call(placed, space) ?? placed;

  @override
  List<Shape> build(Drawing d, PaneSpace space) => _build(d, space);
}

/// Tool types to tools. Apps add their own with [register].
final class DrawingToolRegistry {
  DrawingToolRegistry([Iterable<DrawingTool> tools = const []]) {
    tools.forEach(register);
  }

  /// The tools this package ships.
  factory DrawingToolRegistry.standard() => DrawingToolRegistry(const [
        ...lineTools,
        ...channelTools,
        ...pitchforkTools,
        ...fibonacciTools,
        ...gannTools,
        ...patternTools,
        ...shapeTools,
        ...textTools,
        ...measureTools,
        iconTool,
      ]);

  final _tools = <String, DrawingTool>{};

  /// Adds [tool], replacing a tool of the same type.
  void register(DrawingTool tool) => _tools[tool.type] = tool;

  DrawingTool? operator [](String type) => _tools[type];

  Iterable<String> get types => _tools.keys;
}
