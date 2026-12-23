import 'package:tradingchart_core/tradingchart_core.dart';

/// Bar i is at x = 10 i and price p at y = 200 - p, in a 400 x 200 plot over
/// one-minute [bars] (41 flat ones by default) starting at time 0.
PaneSpace gridSpace({BarData? bars, PriceScale? scale, double? pip}) =>
    PaneSpace(
      bars: bars ?? gridBars(List.filled(41, 100)),
      viewport: const ChartViewport(barSpacing: 10, rightIndex: 39.5),
      width: 400,
      scale: scale ?? const PriceScale(top: 0, bottom: 200, min: 0, max: 200),
      interval: 60000,
      pip: pip,
    );

BarSeries gridBars(List<double> closes) => BarSeries()
  ..setAll([
    for (var i = 0; i < closes.length; i++)
      Bar(
          time: i * 60000,
          open: closes[i],
          high: closes[i],
          low: closes[i],
          close: closes[i])
  ]);

/// The anchor at bar [i], price [p].
Anchor at(num i, num p) => (time: i * 60000.0, price: p.toDouble());

/// A drawing of [tool] with its default settings.
Drawing drawingOf(DrawingTool tool, List<Anchor> anchors,
        {Map<String, Object?>? props}) =>
    Drawing(
        id: 'd',
        tool: tool.type,
        anchors: anchors,
        style: tool.defaultStyle,
        props: props ?? tool.defaultProps);

/// What [tool] draws for [anchors] in [space].
List<Shape> buildOf(DrawingTool tool, List<Anchor> anchors,
        {PaneSpace? space, Map<String, Object?>? props}) =>
    tool.build(drawingOf(tool, anchors, props: props), space ?? gridSpace());

/// The standard tool of [type].
DrawingTool toolOf(String type) => DrawingToolRegistry.standard()[type]!;

List<Shape> shapesOf(String type, List<Anchor> anchors,
        {PaneSpace? space, Map<String, Object?>? props}) =>
    buildOf(toolOf(type), anchors, space: space, props: props);

List<String> textsOf(List<Shape> shapes) =>
    [for (final s in shapes.whereType<TextShape>()) s.text];

/// Whether an outline of [shapes] passes through ([x], [y]).
bool passes(List<Shape> shapes, double x, double y) => hitTest(
    [...shapes.where((s) => s is! TextShape && s is! FillShape)],
    (x: x, y: y),
    0.01);
