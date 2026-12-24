import 'dart:typed_data';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/src/render/scene.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

/// Deterministic random-walk 1-minute bars starting 2026-12-01 UTC.
List<Bar> sampleBars(int n, {int seed = 1}) {
  final rng = Random(seed);
  final start = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;
  var close = 100.0;
  return List.generate(n, (i) {
    final open = close;
    close = open + (rng.nextDouble() - 0.5) * 2;
    return Bar(
      time: start + i * 60000,
      open: open,
      high: max(open, close) + rng.nextDouble(),
      low: min(open, close) - rng.nextDouble(),
      close: close,
      volume: 100 + rng.nextDouble() * 900,
    );
  });
}

/// Puts [child] at the top-left of the test screen, so local == global.
Widget host(Widget child, {Size size = const Size(800, 400)}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(size: size, child: child),
      ),
    );

/// close - 100, in its own pane, with +-1 levels and a fill to level 0.
final class Osc extends Indicator {
  @override
  String get id => 'osc';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;
  @override
  final List<PlotSpec> plots = const [LinePlot(name: 'Osc', color: 0xFF4C8DF6)];
  @override
  final List<Level> levels = const [
    Level(1, color: 0xFF888888),
    Level(-1, color: 0xFF888888),
  ];
  @override
  final List<PlotFill> fills = const [PlotFill.level(0, 0, color: 0x334C8DF6)];
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    for (var i = fromIndex; i < bars.length; i++) {
      out[0][i] = bars.close(i) - 100;
    }
  }

  @override
  Map<String, Object?> toJson() => {'type': 'osc'};
}

/// close - open as a histogram with fading colours, in its own pane.
final class Hist extends Indicator {
  @override
  String get id => 'hist';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;
  @override
  final List<PlotSpec> plots = const [
    HistogramPlot(
        name: 'Hist',
        up: 0xFF1DB98A,
        down: 0xFFE5484D,
        upFading: 0x881DB98A,
        downFading: 0x88E5484D),
  ];
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    for (var i = fromIndex; i < bars.length; i++) {
      out[0][i] = bars.close(i) - bars.open(i);
    }
  }

  @override
  Map<String, Object?> toJson() => {'type': 'hist'};
}

/// All values NaN, in its own pane.
final class Blank extends Indicator {
  @override
  String get id => 'blank';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;
  @override
  final List<PlotSpec> plots = const [
    LinePlot(name: 'Blank', color: 0xFFFFFFFF)
  ];
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    for (var i = fromIndex; i < bars.length; i++) {
      out[0][i] = double.nan;
    }
  }

  @override
  Map<String, Object?> toJson() => {'type': 'blank'};
}

/// Plots with values from [values], in its own pane; hidden arrays count the
/// bars computed so far.
final class FakeIndicator extends Indicator {
  FakeIndicator(this.plots,
      {required this.values,
      this.id = 'fake',
      this.hiddenCount = 0,
      this.fills = const [],
      this.format = ValueFormat.compact,
      this.placement = IndicatorPlacement.pane});

  final double Function(int plot, int i) values;
  @override
  final String id;
  @override
  final List<PlotSpec> plots;
  @override
  final int hiddenCount;
  @override
  final List<PlotFill> fills;
  @override
  final ValueFormat format;
  @override
  final IndicatorPlacement placement;

  /// The last value of each hidden array.
  List<double> hidden = const [];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    if (out.length != plots.length + hiddenCount) {
      throw StateError('got ${out.length} arrays');
    }
    for (var i = fromIndex; i < bars.length; i++) {
      for (var p = 0; p < plots.length; p++) {
        out[p][i] = values(p, i);
      }
      for (var h = plots.length; h < out.length; h++) {
        out[h][i] = i == 0 ? 1 : out[h][i - 1] + 1;
      }
    }
    if (bars.isEmpty) return;
    hidden = [for (final o in out.skip(plots.length)) o[bars.length - 1]];
  }

  @override
  Map<String, Object?> toJson() => {'type': id};
}

/// The highest close so far only stands at its own bar: a new one takes the
/// last one away again.
final class TopMark extends Indicator {
  @override
  String get id => 'top';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;
  @override
  List<PlotSpec> get plots => const [LinePlot(name: 'top', color: 0xFFFF0000)];
  @override
  bool get rewrites => true;
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    out[0].fillRange(0, bars.length, double.nan);
    var top = 0;
    for (var i = 1; i < bars.length; i++) {
      if (bars.close(i) > bars.close(top)) top = i;
    }
    if (!bars.isEmpty) out[0][top] = bars.close(top);
  }

  @override
  Map<String, Object?> toJson() => {'type': id};
}

/// One plot, but a fill that points at plot 3: invalid.
final class BadFill extends Indicator {
  @override
  String get id => 'bad';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;
  @override
  final List<PlotSpec> plots = const [LinePlot(name: 'Bad', color: 0xFFFFFFFF)];
  @override
  final List<PlotFill> fills = const [PlotFill.plots(0, 3, color: 0x33FFFFFF)];
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {}

  @override
  Map<String, Object?> toJson() => {'type': 'bad'};
}

/// An ellipse, an arc and boxed text around its one anchor, for painter
/// tests.
final class Gizmo extends DrawingTool {
  const Gizmo();

  @override
  String get type => 'gizmo';
  @override
  int get anchorCount => 1;

  @override
  List<Shape> build(Drawing d, PaneSpace space) {
    final p = space.toPixel(d.anchors[0]);
    return [
      Ellipse(p, 40, 20, rotation: 0.3),
      Arc(p, 30, 0, 3),
      TextShape((x: p.x, y: p.y - 40), 'Note',
          size: 12, align: ShapeTextAlign.center, background: 0xFF333333),
    ];
  }
}

/// A square around its anchor, fixed to a place in the pane.
final class PinnedTool extends DrawingTool {
  const PinnedTool();
  @override
  String get type => 'pinned';
  @override
  int get anchorCount => 1;
  @override
  bool get paneFixed => true;
  @override
  List<Shape> build(Drawing d, PaneSpace space) {
    final p = space.toPixel(d.anchors[0]);
    return [
      FillShape([
        (x: p.x - 10, y: p.y - 10),
        (x: p.x + 10, y: p.y - 10),
        (x: p.x + 10, y: p.y + 10),
        (x: p.x - 10, y: p.y + 10),
      ])
    ];
  }
}

/// One click, three stored anchors: the click, 5 bars on, 10 bars on.
final class OneClickTool extends DrawingTool {
  const OneClickTool();
  @override
  String get type => 'oneClick';
  @override
  int get anchorCount => 1;
  @override
  int get minAnchors => 3;
  @override
  List<Anchor> complete(List<Anchor> placed, PaneSpace space) => [
        for (final bars in const [0, 5, 10])
          (
            time: space.timeOf(space.indexOf(placed[0].time) + bars),
            price: placed[0].price
          )
      ];
  @override
  List<Shape> build(Drawing d, PaneSpace space) => [
        Polyline([for (final a in d.anchors) space.toPixel(a)])
      ];
}

/// A freehand stroke.
final class ScribbleTool extends DrawingTool {
  const ScribbleTool();
  @override
  String get type => 'scribble';
  @override
  int get anchorCount => -1;
  @override
  ToolPlacement get placement => ToolPlacement.freehand;
  @override
  List<Shape> build(Drawing d, PaneSpace space) => [
        Polyline([for (final a in d.anchors) space.toPixel(a)])
      ];
}

/// Any number of clicks, or a stroke; stores the first and last anchor.
final class EndsTool extends DrawingTool {
  const EndsTool({this.placement = ToolPlacement.clicks});
  @override
  final ToolPlacement placement;
  @override
  String get type => 'ends';
  @override
  int get anchorCount => -1;
  @override
  List<Anchor> complete(List<Anchor> placed, PaneSpace space) =>
      [placed.first, placed.last];
  @override
  List<Shape> build(Drawing d, PaneSpace space) => [
        Polyline([for (final a in d.anchors) space.toPixel(a)])
      ];
}

/// A line without handles.
final class PlainTool extends DrawingTool {
  const PlainTool();
  @override
  String get type => 'plain';
  @override
  int get anchorCount => 2;
  @override
  bool get hasHandles => false;
  @override
  List<Shape> build(Drawing d, PaneSpace space) =>
      [Segment(space.toPixel(d.anchors[0]), space.toPixel(d.anchors[1]))];
}

/// Where anchor [a] is drawn in pane [pane] of a chart of [size].
Offset pixelOf(TradingChartController c, Anchor a,
    {Size size = const Size(800, 400), int pane = 0}) {
  final scene = ChartScene.compute(c, size);
  final p = scene.space(c, scene.panes[pane]).toPixel(a);
  return Offset(p.x, p.y);
}

/// The anchor under [p] in pane [pane] of a chart of [size].
Anchor anchorAt(TradingChartController c, Offset p,
    {Size size = const Size(800, 400), int pane = 0}) {
  final scene = ChartScene.compute(c, size);
  return scene.space(c, scene.panes[pane]).toAnchor((x: p.dx, y: p.dy));
}

/// A filled box from bar [first] to [last] between two prices, with a line
/// along its top and a text; its corners come from hidden arrays.
final class Zone extends Indicator {
  Zone(this.first, this.last, this.low, this.high,
      {this.placement = IndicatorPlacement.overlay, this.drawsOnMain = false});

  @override
  final bool drawsOnMain;
  final int first, last;
  final double low, high;
  @override
  final IndicatorPlacement placement;

  /// What the last call of [shapes] got.
  ({int from, int to, int bars, int values})? asked;

  @override
  String get id => 'zone';
  @override
  String get title => 'Zone';
  @override
  List<PlotSpec> get plots => const [];
  @override
  int get hiddenCount => 2;
  @override
  DrawingStyle get shapeStyle =>
      const DrawingStyle(lineWidth: 2, dash: LineDash.dashed);

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    for (var i = fromIndex; i < bars.length; i++) {
      out[0][i] = low;
      out[1][i] = high;
    }
  }

  @override
  List<Shape> shapes(PaneSpace space, BarData bars, List<Float64List> values,
      int from, int to) {
    if (drawsOnMain && !space.guest) return const [];
    asked = (from: from, to: to, bars: bars.length, values: values.length);
    if (first >= bars.length) return const [];
    Pt at(int i, double price) => space
        .toPixel((time: bars.timeAt(i + 0.0, space.interval), price: price));
    final a = at(first, values[1][first]), b = at(last, values[0][first]);
    return [
      FillShape([a, (x: b.x, y: a.y), b, (x: a.x, y: b.y)], color: 0x554C8DF6),
      Segment(a, (x: b.x, y: a.y), color: 0xFFE5484D),
      Segment((x: a.x, y: b.y), b,
          color: 0xFFE5484D, width: 6, dash: LineDash.solid),
      TextShape((x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), 'Zone',
          size: 12, color: 0xFFFFFFFF),
    ];
  }

  @override
  Map<String, Object?> toJson() => {'type': 'zone'};
}
