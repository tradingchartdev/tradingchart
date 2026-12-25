import 'dart:math' as math;

import 'drawing.dart';

/// A point in pixels in the chart box (x right, y down).
typedef Pt = ({double x, double y});

/// A box in pixels; sides may be infinite.
typedef ShapeBox = ({double left, double top, double right, double bottom});

/// What tools draw: a few basic shapes, painted and hit-tested the same way
/// for every tool. Lines take the drawing's line style, fills its fill colour
/// and text its text colour.
///
/// [color] replaces the style's line, fill or text colour.
sealed class Shape {
  const Shape({this.color});

  final int? color;
}

/// A line from [a] to [b], continued past [a] / [b] without end when
/// [extendStart] / [extendEnd].
final class Segment extends Shape {
  const Segment(this.a, this.b,
      {this.extendStart = false,
      this.extendEnd = false,
      this.dash,
      this.along = 0,
      this.width,
      super.color});

  final Pt a;
  final Pt b;
  final bool extendStart;
  final bool extendEnd;

  /// Replaces the style's dash.
  final LineDash? dash;

  /// How far into the pattern of the dash [a] is, in pixels: so the dashes of
  /// a line of many segments run on across its points.
  final double along;

  /// Replaces the style's line width.
  final double? width;
}

/// Points joined by lines.
final class Polyline extends Shape {
  const Polyline(this.points, {super.color});

  final List<Pt> points;
}

/// A closed outline.
final class Polygon extends Shape {
  const Polygon(this.points, {super.color});

  final List<Pt> points;
}

/// An outline around [center] with radii [rx] and [ry], turned by
/// [rotation] radians.
final class Ellipse extends Shape {
  const Ellipse(this.center, this.rx, this.ry,
      {this.rotation = 0, super.color});

  final Pt center;
  final double rx;
  final double ry;
  final double rotation;
}

/// Part of a circle from angle [start], [sweep] radians long. y grows down,
/// so a positive sweep turns clockwise on screen.
final class Arc extends Shape {
  const Arc(this.center, this.radius, this.start, this.sweep, {super.color});

  final Pt center;
  final double radius;
  final double start;
  final double sweep;
}

enum ShapeTextAlign { left, center, right }

/// Text of font [size] whose vertical middle is on [at]. It starts at, is
/// centred on or ends at `at.x` as [align] says. [background] and [border]
/// draw a box [padding] px around it. All of it is turned around [at] by
/// [turn], in radians to the right.
final class TextShape extends Shape {
  const TextShape(this.at, this.text,
      {required this.size,
      this.align = ShapeTextAlign.left,
      this.background,
      this.border,
      this.padding = 4,
      this.turn = 0,
      super.color});

  final Pt at;
  final String text;
  final double size;
  final ShapeTextAlign align;
  final int? background;
  final int? border;
  final double padding;
  final double turn;
}

/// A change of colour from one height (y in pixels) to another; above and
/// below them it stays.
typedef FillFade = ({double top, int topColor, double bottom, int bottomColor});

/// A filled area, no outline. With [fade] its colour changes from top to
/// bottom.
final class FillShape extends Shape {
  const FillShape(this.points, {this.over = false, this.fade, super.color});

  final List<Pt> points;
  final FillFade? fade;

  /// Of an indicator: drawn over the bars, in its turn among the other shapes.
  final bool over;
}

/// Points along an ellipse from angle [start], [sweep] radians long, about
/// one per 6 degrees. For curves and for filling circles.
List<Pt> ellipsePoints(Pt c, double rx, double ry,
    {double rotation = 0, double start = 0, double sweep = 2 * math.pi}) {
  final n = math.max(2, (sweep.abs() / (math.pi / 30)).ceil());
  final cr = math.cos(rotation), sr = math.sin(rotation);
  return [
    for (var k = 0; k <= n; k++)
      () {
        final a = start + sweep * k / n;
        final x = rx * math.cos(a), y = ry * math.sin(a);
        return (x: c.x + x * cr - y * sr, y: c.y + x * sr + y * cr);
      }()
  ];
}

/// [shapes] without those that have a coordinate that is not finite or too
/// large to draw: over 1e7 px for circles and arcs, over 1e12 for the rest.
/// Lines and areas reach far: a year of one-minute bars can be 5e7 px wide.
/// Clip them to the screen before drawing.
List<Shape> drawableShapes(List<Shape> shapes) =>
    [...shapes.where(_isDrawable)];

bool _isDrawable(Shape s) {
  // Both are false for NaN.
  bool ok(double v) => v.abs() <= 1e7;
  bool pt(Pt p) => p.x.abs() <= 1e12 && p.y.abs() <= 1e12;
  return switch (s) {
    Segment(:final a, :final b) => pt(a) && pt(b),
    Polyline(:final points) ||
    Polygon(:final points) ||
    FillShape(:final points) =>
      points.every(pt),
    Ellipse(:final center, :final rx, :final ry, :final rotation) =>
      ok(center.x) && ok(center.y) && ok(rx) && ok(ry) && ok(rotation),
    Arc(:final center, :final radius, :final start, :final sweep) =>
      ok(center.x) && ok(center.y) && ok(radius) && ok(start) && ok(sweep),
    TextShape(:final at, :final turn) => pt(at) && turn.isFinite,
  };
}

/// True when [p] is within [tolerance] px of any outline, inside a
/// [FillShape], or on a [TextShape]'s estimated box.
bool hitTest(List<Shape> shapes, Pt p, double tolerance) {
  for (final s in shapes) {
    if (_isDrawable(s) && _hit(s, p, tolerance)) return true;
  }
  return false;
}

/// The smallest box around [shapes]; infinite when a segment is extended.
/// Null for no shapes.
ShapeBox? shapeBounds(List<Shape> shapes) {
  if (shapes.isEmpty) return null;
  var l = double.infinity, t = double.infinity;
  var r = double.negativeInfinity, b = double.negativeInfinity;
  void add(double x, double y) {
    l = math.min(l, x);
    t = math.min(t, y);
    r = math.max(r, x);
    b = math.max(b, y);
  }

  for (final s in shapes) {
    if (!_isDrawable(s)) continue;
    switch (s) {
      case Segment(:final a, b: final e, :final extendStart, :final extendEnd):
        if (extendStart || extendEnd) {
          return (
            left: double.negativeInfinity,
            top: double.negativeInfinity,
            right: double.infinity,
            bottom: double.infinity
          );
        }
        add(a.x, a.y);
        add(e.x, e.y);
      case Polyline(:final points) ||
            Polygon(:final points) ||
            FillShape(:final points):
        for (final p in points) {
          add(p.x, p.y);
        }
      case Ellipse(:final center, :final rx, :final ry):
        final m = math.max(rx.abs(), ry.abs());
        add(center.x - m, center.y - m);
        add(center.x + m, center.y + m);
      case Arc(:final center, :final radius):
        add(center.x - radius, center.y - radius);
        add(center.x + radius, center.y + radius);
      case TextShape():
        final box = textBox(s);
        add(box.left, box.top);
        add(box.right, box.bottom);
    }
  }
  return l.isFinite ? (left: l, top: t, right: r, bottom: b) : null;
}

/// The box that is assumed for [t], around it when it is turned.
// ponytail: core cannot measure text; 0.6 x size per character and 1.2 x
// size per line. Measure in the widget if picking text feels off.
ShapeBox textBox(TextShape t) {
  final b = _straightBox(t);
  if (t.turn == 0) return b;
  final all = [
    for (final x in [b.left, b.right])
      for (final y in [b.top, b.bottom]) _turned((x: x, y: y), t.at, t.turn)
  ];
  final xs = all.map((p) => p.x), ys = all.map((p) => p.y);
  return (
    left: xs.reduce(math.min),
    top: ys.reduce(math.min),
    right: xs.reduce(math.max),
    bottom: ys.reduce(math.max)
  );
}

/// [p] turned around [c] by [turn].
Pt _turned(Pt p, Pt c, double turn) {
  final dx = p.x - c.x, dy = p.y - c.y;
  final cos = math.cos(turn), sin = math.sin(turn);
  return (x: c.x + dx * cos - dy * sin, y: c.y + dx * sin + dy * cos);
}

ShapeBox _straightBox(TextShape t) {
  final lines = t.text.split('\n');
  final w = lines.fold(0, (m, s) => math.max(m, s.length)) * t.size * 0.6;
  final h = lines.length * t.size * 1.2;
  final left = switch (t.align) {
    ShapeTextAlign.left => t.at.x,
    ShapeTextAlign.center => t.at.x - w / 2,
    ShapeTextAlign.right => t.at.x - w,
  };
  return (
    left: left,
    top: t.at.y - h / 2,
    right: left + w,
    bottom: t.at.y + h / 2
  );
}

bool _hit(Shape s, Pt p, double tol) => switch (s) {
      Segment(:final a, :final b, :final extendStart, :final extendEnd) =>
        _segmentDistance(p, a, b, extendStart ? double.negativeInfinity : 0,
                extendEnd ? double.infinity : 1) <=
            tol,
      Polyline(:final points) => _pathDistance(p, points, false) <= tol,
      Polygon(:final points) => _pathDistance(p, points, true) <= tol,
      FillShape(:final points) =>
        _inside(p, points) || _pathDistance(p, points, true) <= tol,
      Ellipse() => _ellipseDistance(p, s) <= tol,
      Arc() => _arcDistance(p, s) <= tol,
      TextShape(:final at, :final turn) =>
        _inBox(turn == 0 ? p : _turned(p, at, -turn), _straightBox(s), tol),
    };

double _distance(Pt p, double x, double y) =>
    math.sqrt((p.x - x) * (p.x - x) + (p.y - y) * (p.y - y));

/// Distance from [p] to `a + t (b - a)` with t in [lo]..[hi].
double _segmentDistance(Pt p, Pt a, Pt b, double lo, double hi) {
  final dx = b.x - a.x, dy = b.y - a.y;
  final len2 = dx * dx + dy * dy;
  if (len2 == 0) return _distance(p, a.x, a.y);
  final t = (((p.x - a.x) * dx + (p.y - a.y) * dy) / len2).clamp(lo, hi);
  return _distance(p, a.x + t * dx, a.y + t * dy);
}

double _pathDistance(Pt p, List<Pt> pts, bool closed) {
  if (pts.isEmpty) return double.infinity;
  if (pts.length == 1) return _distance(p, pts[0].x, pts[0].y);
  var d = double.infinity;
  final n = closed ? pts.length : pts.length - 1;
  for (var i = 0; i < n; i++) {
    d = math.min(
        d, _segmentDistance(p, pts[i], pts[(i + 1) % pts.length], 0, 1));
  }
  return d;
}

/// Even-odd rule.
bool _inside(Pt p, List<Pt> pts) {
  var inside = false;
  for (var i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    final a = pts[i], b = pts[j];
    if ((a.y > p.y) != (b.y > p.y) &&
        p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) {
      inside = !inside;
    }
  }
  return inside;
}

// ponytail: radial approximation of the distance to an ellipse, exact for
// circles and close enough for picking.
double _ellipseDistance(Pt p, Ellipse e) {
  final dx = p.x - e.center.x, dy = p.y - e.center.y;
  if (e.rx <= 0 || e.ry <= 0) return math.sqrt(dx * dx + dy * dy);
  final c = math.cos(e.rotation), s = math.sin(e.rotation);
  final x = dx * c + dy * s, y = -dx * s + dy * c;
  final r = math.sqrt(x * x / (e.rx * e.rx) + y * y / (e.ry * e.ry));
  return (r - 1).abs() * math.min(e.rx, e.ry);
}

double _arcDistance(Pt p, Arc a) {
  final dx = p.x - a.center.x, dy = p.y - a.center.y;
  final ring = (math.sqrt(dx * dx + dy * dy) - a.radius).abs();
  final sweep = a.sweep.abs();
  if (sweep >= 2 * math.pi) return ring;
  final t = ((math.atan2(dy, dx) - a.start) * a.sweep.sign) % (2 * math.pi);
  if (t <= sweep) return ring;
  final end = a.start + a.sweep;
  return math.min(
    _distance(p, a.center.x + a.radius * math.cos(a.start),
        a.center.y + a.radius * math.sin(a.start)),
    _distance(p, a.center.x + a.radius * math.cos(end),
        a.center.y + a.radius * math.sin(end)),
  );
}

bool _inBox(Pt p, ShapeBox b, double tol) =>
    p.x >= b.left - tol &&
    p.x <= b.right + tol &&
    p.y >= b.top - tol &&
    p.y <= b.bottom + tol;
