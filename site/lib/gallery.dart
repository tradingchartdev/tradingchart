import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'samples/sample_data.dart';

/// One indicator, drawing tool or chart type, for its picture on the site.
class Picture extends StatefulWidget {
  const Picture({super.key, this.indicator, this.tool, this.type});

  /// An id of [indicatorCatalog].
  final String? indicator;
  final String? tool;
  final String? type;

  @override
  State<Picture> createState() => _PictureState();
}

class _PictureState extends State<Picture> {
  final controller = TradingChartController(
    volume: false,
    theme: ChartTheme.dark.copyWith(showOhlc: false, showCountdown: false),
  );

  @override
  void initState() {
    super.initState();
    controller.setBars(sampleBars());
    if (widget.type case final type?) {
      controller.chartType = ChartType.values.byName(type);
    }
    if (widget.indicator case final id?) {
      controller.addIndicator(
        indicatorCatalog.firstWhere((e) => e.id == id).create(),
      );
      final panes = controller.panes.panes;
      if (panes.length > 1) controller.resizePanes({panes.last.id: 1.2});
    }
    if (widget.tool case final tool?) {
      // It needs to know where things are on the screen.
      WidgetsBinding.instance.addPostFrameCallback((_) => _draw(tool));
    }
  }

  void _draw(String type) {
    final tool = controller.drawingTools[type]!;
    Drawing drawing(List<Anchor> anchors) => Drawing(
      id: type,
      tool: type,
      anchors: anchors,
      style: tool.defaultStyle,
      props: {
        ...tool.defaultProps,
        if (tool.defaultProps['text'] != null) 'text': toolName(type),
      },
    );
    // The chart keeps this for tools that need pixels.
    // ignore: invalid_use_of_internal_member
    final space = controller.spaceOf!(drawing(const []))!;
    final height = space.bottom - space.top;
    final anchors = [
      for (final a in _anchors[type] ?? _zigzag(tool))
        space.toAnchor((
          x: space.width * (0.08 + a.time * 0.76),
          y: space.bottom - height * (0.14 + a.price * 0.72),
        )),
    ];
    controller.addDrawing(drawing(anchors));
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: TradingChart(controller: controller));
}

List<Anchor> _zigzag(DrawingTool tool) {
  final n = tool.minAnchors < 3 && tool.anchorCount < 0 ? 4 : tool.minAnchors;
  if (n == 1) return const [(time: 0.5, price: 0.5)];
  return [
    for (var i = 0; i < n; i++)
      (
        time: 0.1 + 0.8 * i / (n - 1),
        price: n == 2 ? 0.1 + 0.8 * i : (i.isEven ? 0.2 : 0.8),
      ),
  ];
}

const _fork = [
  (time: 0.05, price: 0.5),
  (time: 0.4, price: 0.85),
  (time: 0.4, price: 0.15),
];
const _wave = [
  (time: 0.08, price: 0.35),
  (time: 0.16, price: 0.6),
  (time: 0.26, price: 0.72),
  (time: 0.36, price: 0.62),
  (time: 0.46, price: 0.42),
  (time: 0.56, price: 0.3),
  (time: 0.66, price: 0.34),
  (time: 0.76, price: 0.5),
  (time: 0.86, price: 0.72),
  (time: 0.94, price: 0.82),
];

/// Where a zigzag does not look like the tool, as shares of the chart.
const _anchors = <String, List<Anchor>>{
  'horizontalRay': [(time: 0.2, price: 0.5)],
  'parallelChannel': [
    (time: 0.1, price: 0.4),
    (time: 0.9, price: 0.85),
    (time: 0.5, price: 0.25),
  ],
  'flatTopBottom': [
    (time: 0.1, price: 0.4),
    (time: 0.9, price: 0.9),
    (time: 0.5, price: 0.15),
  ],
  'disjointChannel': [
    (time: 0.1, price: 0.6),
    (time: 0.9, price: 0.9),
    (time: 0.9, price: 0.1),
  ],
  'pitchfork': _fork,
  'schiffPitchfork': _fork,
  'modifiedSchiffPitchfork': _fork,
  'insidePitchfork': _fork,
  'fibExtension': [
    (time: 0.05, price: 0.1),
    (time: 0.35, price: 0.55),
    (time: 0.5, price: 0.2),
  ],
  'fibChannel': [
    (time: 0.1, price: 0.1),
    (time: 0.9, price: 0.5),
    (time: 0.1, price: 0.5),
  ],
  'fibTimeZones': [(time: 0.05, price: 0.5), (time: 0.16, price: 0.5)],
  'fibTrendTime': [
    (time: 0.05, price: 0.2),
    (time: 0.25, price: 0.8),
    (time: 0.4, price: 0.4),
  ],
  'fibCircles': [(time: 0.5, price: 0.5), (time: 0.94, price: 0.5)],
  'fibSpiral': [(time: 0.5, price: 0.45), (time: 0.57, price: 0.45)],
  'fibArcs': [(time: 0.5, price: 0.1), (time: 0.5, price: 0.75)],
  'xabcd': [
    (time: 0.05, price: 0.2),
    (time: 0.25, price: 0.9),
    (time: 0.5, price: 0.4),
    (time: 0.7, price: 0.8),
    (time: 0.95, price: 0.1),
  ],
  'cypher': [
    (time: 0.05, price: 0.1),
    (time: 0.3, price: 0.6),
    (time: 0.45, price: 0.35),
    (time: 0.7, price: 0.9),
    (time: 0.95, price: 0.25),
  ],
  'abcd': [
    (time: 0.1, price: 0.15),
    (time: 0.4, price: 0.7),
    (time: 0.6, price: 0.4),
    (time: 0.9, price: 0.95),
  ],
  'headAndShoulders': [
    (time: 0.05, price: 0.1),
    (time: 0.2, price: 0.55),
    (time: 0.35, price: 0.3),
    (time: 0.5, price: 0.95),
    (time: 0.65, price: 0.3),
    (time: 0.8, price: 0.55),
    (time: 0.95, price: 0.1),
  ],
  'trianglePattern': [
    (time: 0.1, price: 0.9),
    (time: 0.2, price: 0.1),
    (time: 0.5, price: 0.7),
    (time: 0.6, price: 0.3),
  ],
  'threeDrives': [
    (time: 0.05, price: 0.1),
    (time: 0.2, price: 0.4),
    (time: 0.35, price: 0.25),
    (time: 0.5, price: 0.65),
    (time: 0.65, price: 0.45),
    (time: 0.8, price: 0.9),
    (time: 0.95, price: 0.7),
  ],
  'elliottImpulse': [
    (time: 0.05, price: 0.1),
    (time: 0.2, price: 0.4),
    (time: 0.35, price: 0.25),
    (time: 0.6, price: 0.8),
    (time: 0.75, price: 0.55),
    (time: 0.95, price: 0.95),
  ],
  'elliottCorrection': [
    (time: 0.1, price: 0.9),
    (time: 0.4, price: 0.3),
    (time: 0.6, price: 0.65),
    (time: 0.9, price: 0.1),
  ],
  'elliottTriangle': [
    (time: 0.05, price: 0.5),
    (time: 0.2, price: 0.9),
    (time: 0.4, price: 0.15),
    (time: 0.6, price: 0.75),
    (time: 0.78, price: 0.35),
    (time: 0.95, price: 0.6),
  ],
  'elliottDoubleCombo': [
    (time: 0.1, price: 0.8),
    (time: 0.4, price: 0.3),
    (time: 0.6, price: 0.75),
    (time: 0.9, price: 0.2),
  ],
  'elliottTripleCombo': [
    (time: 0.05, price: 0.9),
    (time: 0.25, price: 0.4),
    (time: 0.4, price: 0.7),
    (time: 0.6, price: 0.3),
    (time: 0.75, price: 0.6),
    (time: 0.95, price: 0.1),
  ],
  'brush': _wave,
  'highlighter': _wave,
  'rotatedRectangle': [
    (time: 0.2, price: 0.3),
    (time: 0.8, price: 0.7),
    (time: 0.62, price: 0.36),
  ],
  'ellipse': [(time: 0.06, price: 0.25), (time: 0.94, price: 0.75)],
  'circle': [(time: 0.5, price: 0.5), (time: 0.9, price: 0.5)],
  'arc': [
    (time: 0.1, price: 0.3),
    (time: 0.9, price: 0.3),
    (time: 0.5, price: 0.75),
  ],
  'curve': [
    (time: 0.1, price: 0.2),
    (time: 0.9, price: 0.2),
    (time: 0.6, price: 0.8),
  ],
  'polyline': [
    (time: 0.1, price: 0.2),
    (time: 0.35, price: 0.75),
    (time: 0.6, price: 0.35),
    (time: 0.9, price: 0.85),
  ],
  'note': [(time: 0.5, price: 0.2)],
  'callout': [(time: 0.12, price: 0.12), (time: 0.6, price: 0.65)],
  'priceLabel': [(time: 0.5, price: 0.3)],
  'signpost': [(time: 0.5, price: 0.08)],
  'balloon': [(time: 0.5, price: 0.25)],
  'longPosition': [
    (time: 0.1, price: 0.4),
    (time: 0.9, price: 0.92),
    (time: 0.9, price: 0.12),
  ],
  'shortPosition': [
    (time: 0.1, price: 0.6),
    (time: 0.9, price: 0.08),
    (time: 0.9, price: 0.88),
  ],
};
