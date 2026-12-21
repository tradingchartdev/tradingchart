import 'dart:math' as math;

import 'dart:ui';

import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/rendering.dart';

import '../controller.dart';
import '../legend.dart';
import 'frame.dart';
import 'geometry.dart';
import 'label_cache.dart';
import 'scene.dart';

/// Last-price line and label, crosshair and its axis labels. Only this layer
/// repaints when the crosshair moves.
class OverlayPainter extends CustomPainter {
  OverlayPainter(this.controller,
      {required this.formatPrice, required this.formatTime})
      : super(
            repaint: Listenable.merge(
                [controller, controller.viewport, controller.crosshair]));

  final TradingChartController controller;
  final PriceFormatter formatPrice;
  final TimeFormatter formatTime;
  final labels = LabelCache();
  final _dashes = FloatBuffer();
  final _line = Paint()..strokeWidth = 1;
  final _fill = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final c = controller;
    if (c.bars.isEmpty) return;
    final scene = ChartScene.compute(c, size);
    final frame = scene.frame;
    final plot = frame.plot;
    if (plot.isEmpty) return;
    final t = c.theme;
    labels
        .beginFrame(TextStyle(color: Color(t.labelText), fontSize: t.textSize));

    final n = c.bars.length;
    final lastClose = c.bars.close(n - 1);
    final lastColor = lastClose >= c.bars.open(n - 1) ? t.upColor : t.downColor;
    final ly = scene.price.priceToY(lastClose);
    if (ly >= plot.top && ly <= plot.bottom) {
      _line.color = Color(lastColor);
      canvas.drawLine(Offset(plot.left, ly), Offset(plot.right, ly), _line);
      _priceLabel(canvas, frame, ly, formatPrice(lastClose), lastColor);
    }

    final pos = c.crosshair.value;
    if (pos != null && plot.contains(pos)) {
      final i = barIndexAt(c, pos.dx, size)!;
      final x = scene.xOf(i);
      _dashes.clear();
      _dash(plot.left, pos.dy, plot.right, pos.dy);
      _dash(x, plot.top, x, plot.bottom);
      _line.color = Color(t.crosshairColor);
      canvas.drawRawPoints(PointMode.lines, _dashes.view, _line);
      _priceLabel(canvas, frame, pos.dy,
          formatPrice(scene.price.yToPrice(pos.dy)), t.labelBackground);
      _timeLabel(canvas, frame, x, formatTime(c.bars.time(i).toInt()),
          t.labelBackground);
    }
    labels.endFrame();
  }

  void _dash(double x1, double y1, double x2, double y2) {
    const on = 4.0, period = 8.0;
    final length = math.sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1));
    if (length == 0) return;
    final dx = (x2 - x1) / length, dy = (y2 - y1) / length;
    for (var d = 0.0; d < length; d += period) {
      final e = math.min(d + on, length);
      _dashes.line(x1 + dx * d, y1 + dy * d, x1 + dx * e, y1 + dy * e);
    }
  }

  void _priceLabel(
      Canvas canvas, ChartFrame frame, double y, String text, int background) {
    final p = labels.get(text);
    final rect = Rect.fromLTWH(frame.priceAxis.left, y - p.height / 2 - 2,
        frame.priceAxis.width, p.height + 4);
    _fill.color = Color(background);
    canvas.drawRect(rect, _fill);
    p.paint(canvas, Offset(rect.left + 6, rect.top + 2));
  }

  void _timeLabel(
      Canvas canvas, ChartFrame frame, double x, String text, int background) {
    final p = labels.get(text);
    final w = p.width + 12;
    final left = (x - w / 2)
        .clamp(0.0, math.max(0.0, frame.timeAxis.right - w))
        .toDouble();
    final rect = Rect.fromLTWH(left, frame.timeAxis.top, w, p.height + 6);
    _fill.color = Color(background);
    canvas.drawRect(rect, _fill);
    p.paint(canvas, Offset(rect.left + 6, rect.top + 3));
  }

  @override
  bool shouldRepaint(OverlayPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.formatPrice != formatPrice ||
      oldDelegate.formatTime != formatTime;

  void dispose() => labels.dispose();
}
