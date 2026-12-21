import 'dart:ui';

import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/rendering.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import '../controller.dart';
import 'geometry.dart';
import 'scene.dart';

/// Volume, wicks, candle bodies and indicator lines: a few batched draw calls.
class SeriesPainter extends CustomPainter {
  SeriesPainter(this.controller)
      : super(repaint: Listenable.merge([controller, controller.viewport]));

  final TradingChartController controller;
  final _geometry = SeriesGeometry();
  final _lines = <FloatBuffer>[];
  final _fill = Paint()..style = PaintingStyle.fill;
  final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;

  @override
  void paint(Canvas canvas, Size size) {
    final scene = ChartScene.compute(controller, size);
    if (scene.range == null) return;
    final t = controller.theme;
    final g = _geometry..build(controller.bars, scene);
    canvas.save();
    canvas.clipRect(scene.frame.plot);
    _vertices(canvas, g.upVolume, t.volumeUpColor);
    _vertices(canvas, g.downVolume, t.volumeDownColor);
    _segments(canvas, g.upWicks, t.upWickColor, 1);
    _segments(canvas, g.downWicks, t.downWickColor, 1);
    _vertices(canvas, g.upBodies, t.upColor);
    _vertices(canvas, g.downBodies, t.downColor);
    var n = 0;
    for (var k = 0; k < controller.indicatorCount; k++) {
      final plots = controller.indicatorAt(k).plots;
      final values = controller.plotValues(k);
      for (var p = 0; p < plots.length; p++) {
        if (_lines.length <= n) _lines.add(FloatBuffer());
        final buffer = _lines[n++];
        final plot = plots[p];
        if (plot is! LinePlot) continue;
        buildLine(buffer, values[p], scene);
        _segments(canvas, buffer, plot.color, plot.width);
      }
    }
    canvas.restore();
  }

  void _vertices(Canvas canvas, FloatBuffer b, int color) {
    if (b.isEmpty) return;
    _fill.color = Color(color);
    canvas.drawVertices(
        Vertices.raw(VertexMode.triangles, b.view), BlendMode.srcOver, _fill);
  }

  void _segments(Canvas canvas, FloatBuffer b, int color, double width) {
    if (b.isEmpty) return;
    _stroke
      ..color = Color(color)
      ..strokeWidth = width;
    canvas.drawRawPoints(PointMode.lines, b.view, _stroke);
  }

  @override
  bool shouldRepaint(SeriesPainter oldDelegate) =>
      oldDelegate.controller != controller;
}
