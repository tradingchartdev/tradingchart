import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/drawing_painter.dart';
import 'package:tradingchart_widget/src/render/geometry.dart';
import 'package:tradingchart_widget/src/render/scene.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

void main() {
  test('clipSegment keeps the part inside the rect', () {
    const r = Rect.fromLTRB(0, 0, 100, 100);
    expect(clipSegment((x: 10.0, y: 10.0), (x: 90.0, y: 90.0), 0, 1, r),
        (0.0, 1.0));
    expect(clipSegment((x: -50.0, y: 50.0), (x: 50.0, y: 50.0), 0, 1, r),
        (0.5, 1.0));
    // An endless horizontal line through x = 40 + t.
    final h = clipSegment((x: 40.0, y: 30.0), (x: 41.0, y: 30.0),
        double.negativeInfinity, double.infinity, r)!;
    expect(40 + h.$1, 0);
    expect(40 + h.$2, 100);
    expect(
        clipSegment((x: 200.0, y: 0.0), (x: 300.0, y: 0.0), 0, 1, r), isNull);
    expect(
        clipSegment((x: 5.0, y: 5.0), (x: 5.0, y: 5.0), double.negativeInfinity,
            double.infinity, r),
        isNull);
  });

  test('dashLine takes its pattern', () {
    final b = FloatBuffer();
    dashLine(b, 0, 0, 20, 0, on: 2, period: 10);
    expect(b.view.toList(), [0, 0, 2, 0, 10, 0, 12, 0]);
  });

  test('drawingsIn: shown drawings of a pane, bottom first', () {
    final c = TradingChartController()..setBars(sampleBars(100));
    Drawing d(String id,
            {String pane = 'main',
            int z = 0,
            bool hidden = false,
            String tool = 'trendLine',
            int anchors = 2,
            List<TimeframeRange> visibleOn = const []}) =>
        Drawing(
            id: id,
            tool: tool,
            paneId: pane,
            z: z,
            hidden: hidden,
            visibleOn: visibleOn,
            anchors: [
              for (var k = 0; k < anchors; k++)
                (time: c.bars.time(k), price: 100.0)
            ]);
    c.setDrawings(DrawingSet([
      d('top', z: 2),
      d('a'),
      d('b'),
      d('gone', pane: 'nope'),
      d('hidden', hidden: true),
      d('short', anchors: 1),
      d('unknownTool', tool: 'gizmo'),
      d('hourly', visibleOn: const [TimeframeRange(TimeframeUnit.hours, 1, 4)]),
    ]));
    final scene = ChartScene.compute(c, const Size(800, 400));
    expect([for (final (x, _) in drawingsIn(c, scene, scene.main)) x.id],
        ['a', 'b', 'gone', 'top']);
    expect(scene.paneFor('nope'), same(scene.main));
    c.hideAll = true;
    expect(drawingsIn(c, scene, scene.main), isEmpty);
  });
}
