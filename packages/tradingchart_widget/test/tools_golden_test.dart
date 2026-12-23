import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/frame.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

/// Every tool of a family, 5 charts across. Goldens are made on macOS.
void main() {
  const cell = Size(260, 220);

  /// Anchors as shares of a cell, for tools whose look needs more than a
  /// zigzag.
  const spots = <String, List<(double, double)>>{
    'parallelChannel': [(.1, .7), (.8, .4), (.3, .3)],
    'flatTopBottom': [(.1, .8), (.8, .5), (.8, .25)],
    'disjointChannel': [(.1, .85), (.8, .65), (.8, .4)],
    'pitchfork': [(.1, .5), (.4, .25), (.45, .75)],
    'schiffPitchfork': [(.1, .5), (.4, .25), (.45, .75)],
    'modifiedSchiffPitchfork': [(.1, .5), (.4, .25), (.45, .75)],
    'insidePitchfork': [(.1, .5), (.4, .25), (.45, .75)],
    'fibRetracement': [(.45, .8), (.8, .2)],
    'fibExtension': [(.3, .8), (.45, .5), (.6, .7)],
    'fibChannel': [(.2, .8), (.8, .5), (.5, .3)],
    'fibTimeZones': [(.1, .5), (.15, .5)],
    'fibTrendTime': [(.1, .7), (.25, .3), (.35, .6)],
    'fibCircles': [(.5, .5), (.6, .6)],
    'fibArcs': [(.2, .2), (.5, .7)],
    'fibSpiral': [(.5, .5), (.56, .56)],
    'fibWedge': [(.15, .5), (.75, .2), (.75, .8)],
    'fibSpeedFan': [(.2, .8), (.6, .4)],
    'gannBox': [(.2, .75), (.8, .2)],
    'gannSquare': [(.15, .8), (.8, .25)],
    'gannSquareFixed': [(.2, .85), (.65, .5)],
    'gannFan': [(.15, .85), (.5, .5)],
    'rotatedRectangle': [(.2, .7), (.7, .3), (.6, .7)],
    'rectangle': [(.2, .3), (.8, .7)],
    'ellipse': [(.2, .3), (.8, .7)],
    'circle': [(.5, .5), (.65, .7)],
    'arc': [(.2, .7), (.8, .6), (.5, .3)],
    'curve': [(.2, .7), (.8, .6), (.5, .3)],
    'text': [(.4, .5)],
    'infoLine': [(.2, .75), (.8, .4)],
    'priceRange': [(.2, .75), (.8, .3)],
    'dateRange': [(.2, .75), (.8, .3)],
    'datePriceRange': [(.2, .75), (.8, .3)],
    'longPosition': [(.15, .5), (.85, .25), (.85, .65)],
    'shortPosition': [(.15, .5), (.85, .75), (.85, .35)],
  };

  Drawing sample(
      DrawingTool tool, TradingChartController c, Map<String, Object?>? props) {
    final plot = Size(cell.width - ChartFrame.priceAxisWidth,
        cell.height - ChartFrame.timeAxisHeight);
    final count = tool.anchorCount < 0 ? 5 : tool.minAnchors;
    final at = spots[tool.type] ??
        [
          for (var k = 0; k < count; k++)
            (count == 1 ? .5 : .1 + .8 * k / (count - 1), k.isOdd ? .3 : .7)
        ];
    return Drawing(
        id: 'd',
        tool: tool.type,
        style: tool.defaultStyle,
        props: props ?? tool.defaultProps,
        anchors: [
          for (final (x, y) in at)
            tool.paneFixed
                ? (time: x, price: y)
                : anchorAt(c, Offset(x * plot.width, y * plot.height),
                    size: cell)
        ]);
  }

  /// One chart per tool, or per entry of [props].
  Future<void> family(WidgetTester tester, String name, List<DrawingTool> tools,
      {List<Map<String, Object?>>? props}) async {
    final n = props?.length ?? tools.length;
    final size = Size(cell.width * 5, cell.height * ((n + 4) ~/ 5));
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(
        RepaintBoundary(
            child: Wrap(children: [
          for (var i = 0; i < n; i++)
            SizedBox.fromSize(
                size: cell,
                child: () {
                  final c = TradingChartController()
                    ..setBars(sampleBars(300))
                    ..removeIndicator('volume')
                    ..chartType = ChartType.line;
                  c.addDrawing(sample(
                      props == null ? tools[i] : tools.single, c, props?[i]));
                  return TradingChart(controller: c);
                }())
        ])),
        size: size));
    await expectLater(
        find.byType(Wrap), matchesGoldenFile('goldens/tools_$name.png'));
  }

  for (final (name, tools) in [
    ('lines', lineTools),
    ('channels', channelTools),
    ('pitchforks', pitchforkTools),
    ('fibonacci', fibonacciTools),
    ('gann', gannTools),
    ('patterns', patternTools),
    ('shapes', shapeTools),
    ('text', textTools),
    ('measure', measureTools),
  ]) {
    testWidgets(name, (tester) => family(tester, name, tools));
  }

  testWidgets(
      'icons',
      (tester) => family(tester, 'icons', const [
            iconTool
          ], props: [
            for (final n in iconNames) {'name': n, 'size': 96}
          ]));
}
