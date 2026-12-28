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

typedef TimeLabel = ({double x, int i, int rank});

/// Those of [labels], from left to right, that have room. Where two are too
/// close, a new day or month takes the place of one that is not more: Monday
/// that of the few hours of Saturday.
List<TimeLabel> labelsApart(Iterable<TimeLabel> labels) {
  final out = <TimeLabel>[];
  for (final label in labels) {
    if (out.isNotEmpty && label.x - out.last.x < 60) {
      if (label.rank == 0 || label.rank < out.last.rank) continue;
      out.removeLast();
    }
    out.add(label);
  }
  return out;
}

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
      int local(int i) {
        final time = bars.time(i).toInt();
        return days
            ? tradingDay(time)
            : time + (controller.offsetAt?.call(time) ?? offset);
      }

      for (final (:x, :i, rank: _) in labelsApart([
        for (final i in timeTickIndices(
            bars, range.first, range.last, step, offset,
            wholeDays: days, offsetAt: controller.offsetAt))
          if (scene.xOf(i) case final x when x >= 0 && x <= width)
            (x: x, i: i, rank: timeRank(local(i), local(i - 1))),
      ])) {
        if (t.showGrid) {
          for (final pane in scene.panes) {
            _grid.line(x, pane.plot.top, x, pane.plot.bottom);
          }
        }
        final label = labels
            .get(formatTimeLabel(local(i), step, previousMs: local(i - 1)));
        label.paint(
            canvas, Offset(x - label.width / 2, scene.frame.timeAxis.top + 4));
      }
    }

    for (final pane in scene.panes) {
      final plot = pane.plot;
      _grid.line(plot.right, plot.top, plot.right, plot.bottom);
      _grid.line(plot.left, plot.bottom, plot.right, plot.bottom);
    }
    _line
      ..color = Color(t.grid)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.butt;
    canvas.drawRawPoints(PointMode.lines, _grid.view, _line);
    if (t.showPeriods) _periods(canvas, scene, t);
    // The bars to drag between the panes, also over their axes.
    _fill.color = Color.lerp(Color(t.background), Color(t.text), 0.16)!;
    for (final y in scene.frame.dividers) {
      canvas.drawRect(Rect.fromLTRB(0, y - 2, size.width, y + 2), _fill);
    }
    labels.endFrame();
  }

  /// Lines before the first bar of each period.
  void _periods(Canvas canvas, ChartScene scene, ChartTheme t) {
    final range = scene.range;
    if (range == null) return;
    final starts = timeTickIndices(
        controller.bars,
        range.first,
        range.last,
        periodStep(controller.interval ?? const Duration(minutes: 1)),
        timeZoneOffset.inMilliseconds,
        wholeDays: controller.hasWholeDays,
        offsetAt: controller.offsetAt);
    // Zoomed out so far that they would only cover the bars.
    if (starts.length * 10 > scene.frame.plotWidth) return;
    final (on, period) = dashPattern(t.periodDash, t.periodWidth);
    _grid.clear();
    for (final i in starts) {
      final x = scene.xOf(i) - scene.viewport.barSpacing / 2;
      if (x < 0 || x > scene.frame.plotWidth) continue;
      for (final pane in scene.panes) {
        final top = pane.plot.top, bottom = pane.plot.bottom;
        t.periodDash == LineDash.solid
            ? _grid.line(x, top, x, bottom)
            : dashLine(_grid, x, top, x, bottom, on: on, period: period);
      }
    }
    if (_grid.isEmpty) return;
    _line
      ..color = Color(t.periodColor)
      ..strokeWidth = t.periodWidth
      ..strokeCap =
          t.periodDash == LineDash.dotted ? StrokeCap.round : StrokeCap.butt;
    canvas.drawRawPoints(PointMode.lines, _grid.view, _line);
  }

  @override
  bool shouldRepaint(BackgroundPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.formatPrice != formatPrice ||
      oldDelegate.timeZoneOffset != timeZoneOffset;

  void dispose() => labels.dispose();
}
