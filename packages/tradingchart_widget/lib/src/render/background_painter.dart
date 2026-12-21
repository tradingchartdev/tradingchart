import 'dart:math' as math;

import 'dart:ui';

import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/rendering.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import '../controller.dart';
import '../legend.dart';
import 'geometry.dart';
import 'label_cache.dart';
import 'scene.dart';

/// Background, grid lines, axis borders and axis labels.
class BackgroundPainter extends CustomPainter {
  BackgroundPainter(this.controller,
      {required this.formatPrice, required this.timeZoneOffset})
      : super(repaint: Listenable.merge([controller, controller.viewport]));

  final TradingChartController controller;
  final PriceFormatter formatPrice;
  final Duration timeZoneOffset;
  final labels = LabelCache();
  final _grid = FloatBuffer();
  final _fill = Paint();
  final _line = Paint()..strokeWidth = 1;

  @override
  void paint(Canvas canvas, Size size) {
    final t = controller.theme;
    _fill.color = Color(t.background);
    canvas.drawRect(Offset.zero & size, _fill);
    final scene = ChartScene.compute(controller, size);
    final frame = scene.frame;
    final plot = scene.main.plot;
    if (plot.isEmpty) return;
    labels.beginFrame(TextStyle(color: Color(t.text), fontSize: t.textSize));
    _grid.clear();

    final ticks = priceTicks(scene.main.price.min, scene.main.price.max,
        math.max(2, plot.height ~/ 40));
    for (final p in ticks) {
      final y = scene.main.price.priceToY(p);
      if (y < plot.top || y > plot.bottom) continue;
      _grid.line(plot.left, y, plot.right, y);
      final label = labels.get(formatPrice(p));
      label.paint(
          canvas, Offset(scene.main.axis.left + 6, y - label.height / 2));
    }

    final range = scene.range;
    if (range != null) {
      final bars = controller.bars;
      final offset = timeZoneOffset.inMilliseconds;
      final msPerBar = range.last > range.first
          ? (bars.time(range.last) - bars.time(range.first)) /
              (range.last - range.first)
          : 60000.0;
      final step = pickTimeStep(msPerBar / scene.viewport.barSpacing, 80);
      var lastX = double.negativeInfinity;
      for (final i
          in timeTickIndices(bars, range.first, range.last, step, offset)) {
        final x = scene.xOf(i);
        if (x < plot.left || x > plot.right || x - lastX < 60) continue;
        lastX = x;
        _grid.line(x, plot.top, x, plot.bottom);
        final label =
            labels.get(formatTimeLabel(bars.time(i).toInt() + offset, step));
        label.paint(
            canvas, Offset(x - label.width / 2, frame.timeAxis.top + 4));
      }
    }

    _grid.line(plot.right, plot.top, plot.right, plot.bottom);
    _grid.line(plot.left, plot.bottom, plot.right, plot.bottom);
    _line.color = Color(t.grid);
    canvas.drawRawPoints(PointMode.lines, _grid.view, _line);
    labels.endFrame();
  }

  @override
  bool shouldRepaint(BackgroundPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.formatPrice != formatPrice ||
      oldDelegate.timeZoneOffset != timeZoneOffset;

  void dispose() => labels.dispose();
}
