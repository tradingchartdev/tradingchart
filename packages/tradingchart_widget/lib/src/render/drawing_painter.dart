import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' hide Gradient;
import 'package:tradingchart_core/tradingchart_core.dart';

import '../controller.dart';
import 'geometry.dart';
import 'label_cache.dart';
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
/// also takes drawings whose pane is gone) and [isShown]. Where they are on
/// these bars (`TradingChartController.drawnAt`).
List<(Drawing, DrawingTool)> drawingsIn(
    TradingChartController c, ChartScene scene, PaneScene pane) {
  final all = c.drawings.value.drawings;
  final found = <(Drawing, DrawingTool, int)>[];
  for (var k = 0; k < all.length; k++) {
    final d = all[k];
    if (!isShown(c, d) || !identical(scene.paneFor(d.paneId), pane)) continue;
    found.add((c.drawnAt(d), c.drawingTools[d.tool]!, k));
  }
  // List.sort is not stable: ties keep list order through the index.
  found.sort((a, b) =>
      a.$1.z != b.$1.z ? a.$1.z.compareTo(b.$1.z) : a.$3.compareTo(b.$3));
  return [for (final (d, tool, _) in found) (d, tool)];
}

/// Whether [d] of [tool] shows its info box all the time; null: it has none.
bool? infoOf(DrawingTool tool, Drawing d) =>
    switch (tool.defaultProps['info']) {
      final bool on => boolProp(d, 'info', on),
      _ => null,
    };

/// Where a box of [size] goes for a line from [a] to [b]: past the end of the
/// line, above a rising and below a falling one, back over the line, which is
/// where a chart is most often empty. On the other side without room there.
/// Null when [b] is outside [plot].
Rect? infoRect(Pt a, Pt b, Size size, Rect plot) {
  if (!(b.x >= plot.left &&
      b.x <= plot.right &&
      b.y >= plot.top &&
      b.y <= plot.bottom)) {
    return null;
  }
  const gap = 12.0;
  final above = b.y - gap - size.height, below = b.y + gap;
  final up = b.y <= a.y, right = b.x >= a.x;
  final room = up ? above >= plot.top : below + size.height <= plot.bottom;
  final left = right == room ? b.x - size.width : b.x;
  // The left and top edges win in a pane smaller than the box.
  return Offset(
          math.max(plot.left, math.min(left, plot.right - size.width)),
          math.max(
              plot.top,
              math.min(
                  up == room ? above : below, plot.bottom - size.height))) &
      size;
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

/// [points] cut to [r], as one area.
List<Pt> clipArea(List<Pt> points, Rect r) {
  // One edge at a time; [side] is positive inside.
  List<Pt> cut(List<Pt> pts, double Function(Pt) side) {
    final out = <Pt>[];
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i], b = pts[(i + 1) % pts.length];
      final da = side(a), db = side(b);
      if (da >= 0) out.add(a);
      if ((da >= 0) != (db >= 0)) {
        final t = da / (da - db);
        out.add((x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t));
      }
    }
    return out;
  }

  var pts = cut(points, (p) => p.x - r.left);
  pts = cut(pts, (p) => r.right - p.x);
  pts = cut(pts, (p) => p.y - r.top);
  return cut(pts, (p) => r.bottom - p.y);
}

/// Whether a canvas, which counts in 32 bit floats, would misplace [points].
bool _isFar(List<Pt> points) =>
    points.any((p) => p.x.abs() > 1e6 || p.y.abs() > 1e6);

/// How far a text can reach past its estimated box: wide scripts and tall
/// fonts need more room.
double _textRoom(TextShape s) {
  final t = textBox(s);
  return t.right - t.left + t.bottom - t.top + s.padding;
}

/// Paints tool shapes in a drawing's style. Reuses its paints and buffer.
final class ShapePainter {
  final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _fill = Paint()..style = PaintingStyle.fill;
  final _border = Paint()..style = PaintingStyle.stroke;
  final _lines = FloatBuffer();
  final _labels = LabelCache();

  FillFade? _lastFade;
  Shader? _lastShade;

  /// Neighbours often have the same.
  Shader _shade(FillFade f) {
    if (f != _lastFade) {
      _lastFade = f;
      final flat = f.top == f.bottom ? 1 : 0;
      _lastShade = Gradient.linear(Offset(0, f.top), Offset(0, f.bottom + flat),
          [Color(f.topColor), Color(f.bottomColor)]);
    }
    return _lastShade!;
  }

  /// Around all [paint] calls of a frame: texts not painted in it are
  /// forgotten.
  void beginFrame([String? fontFamily]) =>
      _labels.beginFrame(TextStyle(fontFamily: fontFamily));
  void endFrame() => _labels.endFrame();
  void dispose() => _labels.dispose();

  /// Paints [shapes] unless their bounds miss [plot]. Lines are clipped to
  /// [plot]; the caller clips the canvas too.
  void paint(Canvas canvas, List<Shape> shapes, DrawingStyle style, Rect plot) {
    final box = shapeBounds(shapes);
    var room = style.lineWidth + 2;
    for (final s in shapes) {
      if (s is TextShape) room = math.max(room, _textRoom(s));
    }
    final area = plot.inflate(room);
    if (box == null ||
        box.left > area.right ||
        box.right < area.left ||
        box.top > area.bottom ||
        box.bottom < area.top) {
      return;
    }
    _lines.clear();
    for (final s in drawableShapes(shapes)) {
      if (s is! FillShape && s is! TextShape) {
        final width = s is Segment ? s.width : null;
        _pen(canvas, s.color ?? style.lineColor, width ?? style.lineWidth);
      }
      switch (s) {
        case FillShape(:final points, :final over):
          if (points.length < 3) continue;
          if (over) _flush(canvas);
          _fill.color =
              Color(s.fade == null ? s.color ?? style.fillColor : 0xFF000000);
          final near =
              _isFar(points) ? clipArea(points, plot.inflate(10)) : points;
          if (near.isEmpty) continue;
          if (s.fade case final fade?) _fill.shader = _shade(fade);
          canvas.drawPath(_path(near, true), _fill);
          _fill.shader = null;
        case Segment(:final a, :final b, :final extendStart, :final extendEnd):
          _segment(a, b, extendStart ? double.negativeInfinity : 0,
              extendEnd ? double.infinity : 1, plot, s.dash ?? style.dash,
              along: s.along);
        case Polyline(:final points):
          _polyline(canvas, points, false, plot, style.dash);
        case Polygon(:final points):
          _polyline(canvas, points, true, plot, style.dash);
        case Ellipse(:final center, :final rx, :final ry, :final rotation):
          if (style.dash != LineDash.solid) {
            _polyline(canvas, ellipsePoints(center, rx, ry, rotation: rotation),
                false, plot, style.dash);
            continue;
          }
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
          if (style.dash != LineDash.solid) {
            _polyline(
                canvas,
                ellipsePoints(center, radius, radius,
                    start: start, sweep: sweep),
                false,
                plot,
                style.dash);
            continue;
          }
          canvas.drawArc(
              Rect.fromCircle(
                  center: Offset(center.x, center.y), radius: radius),
              start,
              sweep,
              false,
              _stroke);
        case TextShape():
          final t = textBox(s);
          if (!Rect.fromLTRB(t.left, t.top, t.right, t.bottom)
              .inflate(_textRoom(s))
              .overlaps(plot)) {
            continue;
          }
          _flush(canvas);
          _text(canvas, s, style);
      }
    }
    _flush(canvas);
  }

  /// The info box of [d], which has at least two anchors.
  void paintInfo(
      Canvas canvas, Drawing d, PaneSpace space, ChartTheme theme, Rect plot) {
    final [from, to, ...] = d.anchors;
    const pad = 8.0;
    final text = _labels.get(measureText(space, from, to),
        color: theme.labelText, size: theme.textSize);
    final box = infoRect(space.toPixel(from), space.toPixel(to),
        Size(text.width + pad * 2, text.height + pad * 1.5), plot);
    if (box == null) return;
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(6)),
        _fill..color = Color(theme.labelBackground).withValues(alpha: 0.9));
    text.paint(canvas, box.topLeft + const Offset(pad, pad * 0.75));
  }

  static Path _path(List<Pt> points, bool close) =>
      Path()..addPolygon([for (final p in points) Offset(p.x, p.y)], close);

  /// Lines collect until the colour or width changes, then go out in one call.
  void _pen(Canvas canvas, int argb, double width) {
    final color = Color(argb);
    if (_stroke.color == color && _stroke.strokeWidth == width) return;
    _flush(canvas);
    _stroke
      ..color = color
      ..strokeWidth = width;
  }

  void _flush(Canvas canvas) {
    if (_lines.isEmpty) return;
    canvas.drawRawPoints(PointMode.lines, _lines.view, _stroke);
    _lines.clear();
  }

  void _polyline(
      Canvas canvas, List<Pt> points, bool close, Rect plot, LineDash dash) {
    if (points.length < 2) return;
    // Overlapping round caps would show as dots in a translucent colour.
    if (dash == LineDash.solid && _stroke.color.a < 1 && !_isFar(points)) {
      canvas.drawPath(_path(points, close), _stroke);
      return;
    }
    var along = 0.0;
    final n = close ? points.length : points.length - 1;
    for (var i = 0; i < n; i++) {
      final a = points[i], b = points[(i + 1) % points.length];
      _segment(a, b, 0, 1, plot, dash, along: along);
      along += Offset(b.x - a.x, b.y - a.y).distance;
    }
  }

  /// [along]: how far into the dash pattern [a] is.
  void _segment(Pt a, Pt b, double lo, double hi, Rect plot, LineDash dash,
      {double along = 0}) {
    final t = clipSegment(a, b, lo, hi, plot);
    if (t == null) return;
    final dx = b.x - a.x, dy = b.y - a.y;
    final x1 = a.x + dx * t.$1, y1 = a.y + dy * t.$1;
    final x2 = a.x + dx * t.$2, y2 = a.y + dy * t.$2;
    if (dash == LineDash.solid) return _lines.line(x1, y1, x2, y2);
    final (on, period) = dash == LineDash.dashed
        ? (6.0, 10.0)
        : (0.1, 2 + _stroke.strokeWidth * 2);
    // An extended line has no start to measure from: dash from the edge.
    final skipped = lo.isFinite ? t.$1 * Offset(dx, dy).distance : 0.0;
    dashLine(_lines, x1, y1, x2, y2,
        on: on, period: period, phase: (along + skipped) % period);
  }

  void _text(Canvas canvas, TextShape s, DrawingStyle style) {
    if (s.turn != 0) {
      canvas
        ..save()
        ..translate(s.at.x, s.at.y)
        ..rotate(s.turn)
        ..translate(-s.at.x, -s.at.y);
    }
    final tp =
        _labels.get(s.text, color: s.color ?? style.textColor, size: s.size);
    final left = switch (s.align) {
      ShapeTextAlign.left => s.at.x,
      ShapeTextAlign.center => s.at.x - tp.width / 2,
      ShapeTextAlign.right => s.at.x - tp.width,
    };
    final top = s.at.y - tp.height / 2;
    final bg = s.background, border = s.border, pad = s.padding;
    final box = Rect.fromLTWH(
        left - pad, top - pad / 2, tp.width + pad * 2, tp.height + pad);
    if (bg != null) canvas.drawRect(box, _fill..color = Color(bg));
    if (border != null) {
      canvas.drawRect(
          box,
          _border
            ..color = Color(border)
            ..strokeWidth = 1);
    }
    tp.paint(canvas, Offset(left, top));
    if (s.turn != 0) canvas.restore();
  }
}
