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
      {required this.formatPrice,
      required this.timeZoneOffset,
      this.fontFamily})
      : super(repaint: Listenable.merge([controller, controller.viewport]));

  final TradingChartController controller;
  final PriceFormatter formatPrice;
  final Duration timeZoneOffset;
  final String? fontFamily;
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
    if (scene.frame.plotWidth <= 0) return;
    labels.beginFrame(TextStyle(
        color: Color(t.text), fontSize: t.textSize, fontFamily: fontFamily));
    _grid.clear();

    for (final pane in scene.panes) {
      final plot = pane.plot;
      if (plot.height <= 0) continue;
      for (final p in scaleTicks(pane.price, math.max(2, plot.height ~/ 40))) {
        final y = pane.price.priceToY(p);
        if (y < plot.top || y > plot.bottom) continue;
        if (t.showGrid) _grid.line(plot.left, y, plot.right, y);
        final label = labels.get(pane.label(p, formatPrice));
        label.paint(canvas, Offset(pane.axis.left + 6, y - label.height / 2));
      }
    }

    final range = scene.range;
    if (range != null) {
      final bars = controller.bars;
      final offset = timeZoneOffset.inMilliseconds;
      final days = controller.hasWholeDays;
      final msPerBar = range.last > range.first
          ? (bars.time(range.last) - bars.time(range.first)) /
              (range.last - range.first)
          : 60000.0;
      final step = pickTimeStep(msPerBar / scene.viewport.barSpacing, 80);
      final width = scene.frame.plotWidth;
      var lastX = double.negativeInfinity;
      for (final i in timeTickIndices(
          bars, range.first, range.last, step, offset,
          wholeDays: days)) {
        final x = scene.xOf(i);
        if (x < 0 || x > width || x - lastX < 60) continue;
        lastX = x;
        if (t.showGrid) {
          for (final pane in scene.panes) {
            _grid.line(x, pane.plot.top, x, pane.plot.bottom);
          }
        }
        final time = bars.time(i).toInt();
        final label = labels.get(
            formatTimeLabel(days ? tradingDay(time) : time + offset, step));
        label.paint(
            canvas, Offset(x - label.width / 2, scene.frame.timeAxis.top + 4));
      }
    }

    for (final pane in scene.panes) {
      final plot = pane.plot;
      _grid.line(plot.right, plot.top, plot.right, plot.bottom);
      _grid.line(plot.left, plot.bottom, plot.right, plot.bottom);
    }
    _line.color = Color(t.grid);
    canvas.drawRawPoints(PointMode.lines, _grid.view, _line);
    // The bars to drag between the panes, also over their axes.
    _fill.color = Color.lerp(Color(t.background), Color(t.text), 0.16)!;
    for (final y in scene.frame.dividers) {
      canvas.drawRect(Rect.fromLTRB(0, y - 2, size.width, y + 2), _fill);
    }
    labels.endFrame();
  }

  @override
  bool shouldRepaint(BackgroundPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.formatPrice != formatPrice ||
      oldDelegate.timeZoneOffset != timeZoneOffset;

  void dispose() => labels.dispose();
}
