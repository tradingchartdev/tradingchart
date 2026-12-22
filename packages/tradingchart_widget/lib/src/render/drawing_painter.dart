import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import '../controller.dart';
import 'geometry.dart';
import 'scene.dart';

/// Radius of the selection handles on a drawing's anchors.
const handleRadius = 5.0;

/// Whether [d] is drawn, has handles and can be hit: not hidden, visible on
/// this interval, with a known tool and enough anchors.
bool isShown(TradingChartController c, Drawing d) {
  final tool = c.drawingTools[d.tool];
  return tool != null &&
      !c.hideAll &&
      !d.hidden &&
      d.anchors.length >= tool.minAnchors &&
      (d.visibleOn.isEmpty || d.visibleFor(c.interval));
}

/// The drawings shown in [pane], bottom first: in that pane (the main pane
/// also takes drawings whose pane is gone) and [isShown].
List<(Drawing, DrawingTool)> drawingsIn(
    TradingChartController c, ChartScene scene, PaneScene pane) {
  final all = c.drawings.value.drawings;
  final found = <(Drawing, DrawingTool, int)>[];
  for (var k = 0; k < all.length; k++) {
    final d = all[k];
    if (!isShown(c, d) || !identical(scene.paneFor(d.paneId), pane)) continue;
    found.add((d, c.drawingTools[d.tool]!, k));
  }
  // List.sort is not stable: ties keep list order through the index.
  found.sort((a, b) =>
      a.$1.z != b.$1.z ? a.$1.z.compareTo(b.$1.z) : a.$3.compareTo(b.$3));
  return [for (final (d, tool, _) in found) (d, tool)];
}

/// The part of `a + t (b - a)`, t in [lo]..[hi], inside [r], as (t0, t1).
/// Null when it misses [r] or has no length (Liang-Barsky).
(double, double)? clipSegment(Pt a, Pt b, double lo, double hi, Rect r) {
  final dx = b.x - a.x, dy = b.y - a.y;
  if (dx == 0 && dy == 0) return null;
  var t0 = lo, t1 = hi;
  for (final (p, q) in [
    (-dx, a.x - r.left),
    (dx, r.right - a.x),
    (-dy, a.y - r.top),
    (dy, r.bottom - a.y),
  ]) {
    if (p == 0) {
      if (q < 0) return null;
      continue;
    }
    final t = q / p;
    if (p < 0) {
      if (t > t0) t0 = t;
    } else {
      if (t < t1) t1 = t;
    }
  }
  return t0 <= t1 ? (t0, t1) : null;
}

/// Paints tool shapes in a drawing's style. Reuses its paints and buffer.
final class ShapePainter {
  final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _fill = Paint()..style = PaintingStyle.fill;
  final _lines = FloatBuffer();

  /// Paints [shapes] unless their bounds miss [plot]. Lines are clipped to
  /// [plot]; the caller clips the canvas too.
  void paint(Canvas canvas, List<Shape> shapes, DrawingStyle style, Rect plot) {
    final box = shapeBounds(shapes);
    final area = plot.inflate(style.lineWidth + 2);
    if (box == null ||
        box.left > area.right ||
        box.right < area.left ||
        box.top > area.bottom ||
        box.bottom < area.top) {
      return;
    }
    _stroke
      ..color = Color(style.lineColor)
      ..strokeWidth = style.lineWidth;
    _lines.clear();
    for (final s in shapes) {
      switch (s) {
        case FillShape(:final points):
          if (points.length < 3) continue;
          _fill.color = Color(style.fillColor);
          canvas.drawPath(
              Path()
                ..addPolygon([for (final p in points) Offset(p.x, p.y)], true),
              _fill);
        case Segment(:final a, :final b, :final extendStart, :final extendEnd):
          _segment(a, b, extendStart ? double.negativeInfinity : 0,
              extendEnd ? double.infinity : 1, plot, style);
        case Polyline(:final points):
          for (var i = 1; i < points.length; i++) {
            _segment(points[i - 1], points[i], 0, 1, plot, style);
          }
        case Polygon(:final points):
          if (points.length < 2) continue;
          for (var i = 0; i < points.length; i++) {
            _segment(
                points[i], points[(i + 1) % points.length], 0, 1, plot, style);
          }
        case Ellipse(:final center, :final rx, :final ry, :final rotation):
          canvas
            ..save()
            ..translate(center.x, center.y)
            ..rotate(rotation)
            ..drawOval(
                Rect.fromCenter(
                    center: Offset.zero, width: rx * 2, height: ry * 2),
                _stroke)
            ..restore();
        case Arc(:final center, :final radius, :final start, :final sweep):
          canvas.drawArc(
              Rect.fromCircle(
                  center: Offset(center.x, center.y), radius: radius),
              start,
              sweep,
              false,
              _stroke);
        case TextShape():
          _flush(canvas);
          _text(canvas, s, style);
      }
    }
    _flush(canvas);
  }

  void _flush(Canvas canvas) {
    if (_lines.isEmpty) return;
    canvas.drawRawPoints(PointMode.lines, _lines.view, _stroke);
    _lines.clear();
  }

  void _segment(
      Pt a, Pt b, double lo, double hi, Rect plot, DrawingStyle style) {
    final t = clipSegment(a, b, lo, hi, plot);
    if (t == null) return;
    final dx = b.x - a.x, dy = b.y - a.y;
    final x1 = a.x + dx * t.$1, y1 = a.y + dy * t.$1;
    final x2 = a.x + dx * t.$2, y2 = a.y + dy * t.$2;
    switch (style.dash) {
      case LineDash.solid:
        _lines.line(x1, y1, x2, y2);
      case LineDash.dashed:
        dashLine(_lines, x1, y1, x2, y2, on: 6, period: 10);
      case LineDash.dotted:
        dashLine(_lines, x1, y1, x2, y2,
            on: 0.1, period: 2 + style.lineWidth * 2);
    }
  }

  // ponytail: one TextPainter per text shape per paint; cache by text, size
  // and colour if text-heavy drawings show up in profiles.
  void _text(Canvas canvas, TextShape s, DrawingStyle style) {
    final tp = TextPainter(
      text: TextSpan(
          text: s.text,
          style: TextStyle(color: Color(style.textColor), fontSize: s.size)),
      textDirection: TextDirection.ltr,
    )..layout();
    final left = switch (s.align) {
      ShapeTextAlign.left => s.at.x,
      ShapeTextAlign.center => s.at.x - tp.width / 2,
      ShapeTextAlign.right => s.at.x - tp.width,
    };
    final top = s.at.y - tp.height / 2;
    final bg = s.background;
    if (bg != null) {
      _fill.color = Color(bg);
      canvas.drawRect(
          Rect.fromLTWH(left - 4, top - 2, tp.width + 8, tp.height + 4), _fill);
    }
    tp.paint(canvas, Offset(left, top));
    tp.dispose();
  }
}
