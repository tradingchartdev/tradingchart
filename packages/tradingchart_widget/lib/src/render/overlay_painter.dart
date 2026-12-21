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
    final plot = scene.main.plot;
    if (plot.isEmpty) return;
    final t = c.theme;
    labels
        .beginFrame(TextStyle(color: Color(t.labelText), fontSize: t.textSize));

    final n = c.bars.length;
    final lastClose = c.bars.close(n - 1);
    final lastColor = lastClose >= c.bars.open(n - 1) ? t.upColor : t.downColor;
    final ly = scene.main.price.priceToY(lastClose);
    if (ly >= plot.top && ly <= plot.bottom) {
      _line.color = Color(lastColor);
      canvas.drawLine(Offset(plot.left, ly), Offset(plot.right, ly), _line);
      _priceLabel(
          canvas, scene.main.axis, ly, formatPrice(lastClose), lastColor);
    }

    final pos = c.crosshair.value;
    if (pos != null && plot.contains(pos)) {
      final i = barIndexAt(c, pos.dx, size)!;
      final x = scene.xOf(i);
      _dashes.clear();
      dashLine(_dashes, plot.left, pos.dy, plot.right, pos.dy);
      dashLine(_dashes, x, plot.top, x, plot.bottom);
      _line.color = Color(t.crosshairColor);
      canvas.drawRawPoints(PointMode.lines, _dashes.view, _line);
      _priceLabel(canvas, scene.main.axis, pos.dy,
          formatPrice(scene.main.price.yToPrice(pos.dy)), t.labelBackground);
      _timeLabel(canvas, frame, x, formatTime(c.bars.time(i).toInt()),
          t.labelBackground);
    }
    labels.endFrame();
  }

  void _priceLabel(
      Canvas canvas, Rect axis, double y, String text, int background) {
    final p = labels.get(text);
    final rect = Rect.fromLTWH(
        axis.left, y - p.height / 2 - 2, axis.width, p.height + 4);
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
