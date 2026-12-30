import 'dart:math' as math;

import 'dart:ui';

import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/rendering.dart';

import 'package:tradingchart_core/tradingchart_core.dart';

import '../compare.dart';
import '../controller.dart';
import '../legend.dart';
import 'drawing_painter.dart';
import 'geometry.dart';
import 'label_cache.dart';
import 'scene.dart';
import 'tags.dart';

/// Last-price line and label, compared symbols' tags, crosshair and its axis labels. Only this layer
/// repaints when the crosshair moves.
class OverlayPainter extends CustomPainter {
  OverlayPainter(this.controller,
      {required this.formatPrice,
      required this.formatTime,
      required this.clock,
      required Listenable tick,
      this.fontFamily})
      : super(
            repaint: Listenable.merge([
          controller,
          controller.viewport,
          controller.crosshair,
          controller.markedTime,
          controller.markedPrice,
          controller.bidAsk,
          tick,
          controller.drawings,
          controller.selection,
          controller.placing
        ]));

  final TradingChartController controller;
  final PriceFormatter formatPrice;
  final TimeFormatter formatTime;

  /// Now, for the countdown.
  final DateTime Function() clock;
  final String? fontFamily;
  final labels = LabelCache();

  /// A label on the price axis is this much higher than its text.
  static const _labelPad = 4;
  final _dashes = FloatBuffer();
  final _line = Paint()..strokeWidth = 1;
  final _fill = Paint();
  final _shapes = ShapePainter();
  final _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final c = controller;
    if (c.bars.isEmpty) return;
    final scene = ChartScene.compute(c, size);
    if (scene.frame.plotWidth <= 0) return;
    final t = c.theme;
    labels.beginFrame(TextStyle(
        color: Color(t.labelText),
        fontSize: t.textSize,
        fontFamily: fontFamily));

    final main = scene.main;
    final n = c.bars.length;
    final lastClose = c.bars.close(n - 1);
    final look = t.forType(c.chartType);
    final lastColor = t.bidColor ??
        (t.styleOf(c.chartType).rises(c.bars, n - 1)
            ? look.upColor
            : look.downColor);
    final ly = main.price.priceToY(lastClose);
    final shown =
        main.plot.height > 0 && ly >= main.plot.top && ly <= main.plot.bottom;
    final left = shown &&
            t.showCountdown &&
            c.replayTime == null &&
            !c.chartType.isBricks
        ? countdownText(c.bars.time(n - 1).toInt(), c.interval,
            clock().millisecondsSinceEpoch)
        : null;
    final h = labels.get(main.label(lastClose, formatPrice)).height + _labelPad;
    final price =
        (top: ly - h / 2, bottom: ly + h * (left == null ? 0.5 : 1.5));
    final ask = c.shownBidAsk?.ask;
    final ay = ask == null ? double.nan : main.price.priceToY(ask);
    final asked = ay >= main.plot.top && ay <= main.plot.bottom;
    // The label of the ask is over that of the price where they would touch.
    final al =
        asked && shown && ay + h / 2 > price.top && ay - h / 2 < price.bottom
            ? ly - h
            : ay;
    _tags(
        canvas,
        scene,
        !asked
            ? (shown ? price : null)
            : (
                top: math.min(al - h / 2, shown ? price.top : al),
                bottom: math.max(al + h / 2, shown ? price.bottom : al)
              ));
    if (asked) {
      _level(canvas, main.plot, ay, t.askColor, t.askWidth, t.askDash);
      _priceLabel(canvas, main.axis, al, main.label(ask!, formatPrice),
          t.askColor | 0xFF000000);
    }
    if (shown) {
      if (t.showPriceLine) {
        _level(canvas, main.plot, ly, lastColor, t.bidWidth, t.bidDash);
      }
      // The label is never see-through.
      final tag = t.bidColor == null ? lastColor : lastColor | 0xFF000000;
      _priceLabel(
          canvas, main.axis, ly, main.label(lastClose, formatPrice), tag);
      if (left != null) _priceLabel(canvas, main.axis, ly + h, left, tag);
    }

    _shapes.beginFrame(fontFamily);
    _drawingOverlay(canvas, scene);
    _shapes.endFrame();

    final pos = c.crosshair.value;
    final j = pos == null ? null : scene.frame.paneAt(pos);
    if (pos != null && j != null) {
      final pane = scene.panes[j];
      final i = c.placeAt(pos.dx, scene.frame.plotWidth);
      final x = scene.xOf(i);
      _dashes.clear();
      dashLine(_dashes, pane.plot.left, pos.dy, pane.plot.right, pos.dy);
      for (final p in scene.panes) {
        dashLine(_dashes, x, p.plot.top, x, p.plot.bottom);
      }
      _line.color = Color(t.crosshairColor);
      canvas.drawRawPoints(PointMode.lines, _dashes.view, _line);
      _priceLabel(
          canvas,
          pane.axis,
          pos.dy,
          pane.label(pane.price.yToPrice(pos.dy), formatPrice),
          t.labelBackground);
      _timeLabel(canvas, scene.frame.timeAxis, x, formatTime(c.timeOf(i)),
          t.labelBackground);
    }
    if (pos == null) _mark(canvas, scene);
    labels.endFrame();
  }

  /// A line at a price, over the whole width.
  void _level(Canvas canvas, Rect plot, double y, int color, double width,
      LineDash dash) {
    final line = Paint()
      ..color = Color(color)
      ..strokeWidth = width
      ..strokeCap = dash == LineDash.dotted ? StrokeCap.round : StrokeCap.butt;
    if (dash == LineDash.solid) {
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), line);
      return;
    }
    final (on, period) = dashPattern(dash, width);
    _dashes.clear();
    dashLine(_dashes, plot.left, y, plot.right, y, on: on, period: period);
    canvas.drawRawPoints(PointMode.lines, _dashes.view, line);
  }

  /// The changes of the compared symbols at the last bar, clear of the labels
  /// of the main price in [taken].
  void _tags(
      Canvas canvas, ChartScene scene, ({double top, double bottom})? taken) {
    final main = scene.main, i = controller.bars.length - 1;
    if (main.plot.isEmpty) return;
    final tags = <(ComparedSeries, String, double)>[];
    for (final l in scene.lines) {
      final close = controller.comparedCloses(l.series.id, i)(i);
      final y = main.price.priceToY(close * l.factor);
      if (y >= main.plot.top && y <= main.plot.bottom) {
        tags.add((l.series, changeText(l.change(close)), y));
      }
    }
    if (tags.isEmpty) return;
    final h = labels.get(tags.first.$2).height + _labelPad;
    final at = spreadTags([for (final (_, _, y) in tags) y], h,
        top: main.plot.top, bottom: main.plot.bottom, taken: taken);
    for (final (k, (s, text, _)) in tags.indexed) {
      if (at[k] case final y?) {
        _priceLabel(canvas, main.axis, y, text, s.color,
            color: Color(s.color).computeLuminance() > 0.4
                ? 0xFF000000
                : 0xFFFFFFFF);
      }
    }
  }

  /// The bar at [TradingChartController.markedTime] and the price at
  /// [TradingChartController.markedPrice].
  void _mark(Canvas canvas, ChartScene scene) {
    final c = controller;
    var time = c.markedTime.value;
    final price = c.markedPrice.value, main = scene.main;
    var i = time == null ? -1 : c.barBefore(time);
    var x = i < 0 ? null : scene.xOf(i);
    if (x != null && c.bars.time(i) != time) {
      if (i < c.bars.length - 1 || c.chartType.isBricks) {
        x = null;
      } else {
        // One to come: as far as the screen shows.
        var start = c.bars.time(i).toInt();
        for (var end = c.endOf(start);
            end <= time! && x! <= scene.frame.plotWidth;
            end = c.endOf(start)) {
          start = end;
          x = scene.xOf(++i);
        }
        time = start;
      }
    }
    if (x != null && (x < 0 || x > scene.frame.plotWidth)) x = null;
    var y = price == null ? null : main.price.priceToY(price);
    if (main.plot.isEmpty ||
        y != null && !(y >= main.plot.top && y <= main.plot.bottom)) {
      y = null;
    }
    _dashes.clear();
    if (y != null) {
      dashLine(_dashes, main.plot.left, y, main.plot.right, y);
    }
    if (x != null) {
      for (final p in scene.panes) {
        dashLine(_dashes, x, p.plot.top, x, p.plot.bottom);
      }
    }
    if (x == null && y == null) return;
    _line.color = Color(c.theme.crosshairColor);
    canvas.drawRawPoints(PointMode.lines, _dashes.view, _line);
    if (y != null) {
      _priceLabel(canvas, main.axis, y, main.label(price!, formatPrice),
          c.theme.labelBackground);
    }
    if (x != null) {
      _timeLabel(canvas, scene.frame.timeAxis, x, formatTime(time!),
          c.theme.labelBackground);
    }
  }

  /// The drawing being placed, then the selected drawing's handles, both with
  /// their info box.
  void _drawingOverlay(Canvas canvas, ChartScene scene) {
    final c = controller;
    final p = c.placing.value;
    if (p != null) {
      final pane = scene.paneFor(p.paneId);
      final tool = c.drawingTools[p.tool];
      final space =
          scene.space(c, pane, formatPrice).fixedIf(tool?.paneFixed ?? false);
      canvas
        ..save()
        ..clipRect(pane.plot);
      if (tool != null && p.anchors.length >= tool.minAnchors) {
        _shapes.paint(canvas, tool.build(p, space), p.style, pane.plot);
      } else {
        // Too few anchors for the tool yet: join them.
        _shapes.paint(
            canvas,
            [
              Polyline([for (final a in p.anchors) space.toPixel(a)])
            ],
            p.style,
            pane.plot);
      }
      if (tool?.hasHandles ?? true) {
        for (final a in p.anchors) {
          _handle(canvas, space.toPixel(a), p.style.lineColor);
        }
      }
      if (tool != null && p.anchors.length > 1 && infoOf(tool, p) != null) {
        _shapes.paintInfo(canvas, p, space, c.theme, pane.plot);
      }
      canvas.restore();
    }
    final id = c.selectedDrawing;
    final saved = id == null ? null : c.drawings.value.byId(id);
    if (saved == null || !isShown(c, saved)) return;
    final d = c.drawnAt(saved);
    final pane = scene.paneFor(d.paneId);
    final tool = c.drawingTools[d.tool]!;
    final space = scene.space(c, pane, formatPrice).fixedIf(tool.paneFixed);
    canvas
      ..save()
      ..clipRect(pane.plot);
    // Without handles, both ends still show that it is selected.
    for (final a
        in tool.hasHandles ? d.anchors : [d.anchors.first, d.anchors.last]) {
      _handle(canvas, space.toPixel(a), d.style.lineColor);
    }
    // One that is always on is painted with the drawing.
    if (infoOf(tool, d) == false) {
      _shapes.paintInfo(canvas, d, space, c.theme, pane.plot);
    }
    canvas.restore();
  }

  void _handle(Canvas canvas, Pt p, int color) {
    final o = Offset(p.x, p.y);
    _fill.color = Color(controller.theme.background);
    canvas.drawCircle(o, handleRadius, _fill);
    _ring.color = Color(color);
    canvas.drawCircle(o, handleRadius, _ring);
  }

  double _priceLabel(
      Canvas canvas, Rect axis, double y, String text, int background,
      {int? color}) {
    // Light text cannot be read on a light colour.
    final light = Color(background).computeLuminance() > 0.6;
    final p = labels.get(text, color: color ?? (light ? 0xFF000000 : null));
    final rect = Rect.fromLTWH(
        axis.left, y - p.height / 2 - 2, axis.width, p.height + _labelPad);
    _fill.color = Color(background);
    canvas.drawRect(rect, _fill);
    p.paint(canvas, Offset(rect.left + 6, rect.top + 2));
    return rect.height;
  }

  void _timeLabel(
      Canvas canvas, Rect timeAxis, double x, String text, int background) {
    final p = labels.get(text);
    final w = p.width + 12;
    final left =
        (x - w / 2).clamp(0.0, math.max(0.0, timeAxis.right - w)).toDouble();
    final rect = Rect.fromLTWH(left, timeAxis.top, w, p.height + 6);
    _fill.color = Color(background);
    canvas.drawRect(rect, _fill);
    p.paint(canvas, Offset(rect.left + 6, rect.top + 3));
  }

  @override
  bool shouldRepaint(OverlayPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.clock != clock ||
      oldDelegate.formatPrice != formatPrice ||
      oldDelegate.formatTime != formatTime;

  void dispose() {
    labels.dispose();
    _shapes.dispose();
  }
}

/// Time left in the bar that opened at [lastTime] (UTC ms), as `mm:ss` or
/// `hh:mm:ss`. Null when [interval] is unknown, the bar is over or it has
/// not started yet.
String? countdownText(int lastTime, Duration? interval, int nowMs) {
  if (interval == null) return null;
  final length = interval.inMilliseconds;
  final left = lastTime + length - nowMs;
  if (left <= 0 || left > length) return null;
  final s = (left / 1000).ceil();
  String two(int v) => v.toString().padLeft(2, '0');
  final h = s ~/ 3600, m = s % 3600 ~/ 60, sec = s % 60;
  return h > 0 ? '${two(h)}:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
}
