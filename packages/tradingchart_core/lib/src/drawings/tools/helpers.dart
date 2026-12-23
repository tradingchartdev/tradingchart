import 'dart:math' as math;

import '../../scale/price_scale.dart';
import '../drawing.dart';
import '../pane_space.dart';
import '../shape.dart';

/// Size of the texts tools add by themselves.
const labelSize = 12.0;

/// The first [n] anchors in pixels.
List<Pt> pixels(Drawing d, PaneSpace s, int n) =>
    [for (var i = 0; i < n; i++) s.toPixel(d.anchors[i])];

/// The point [t] of the way from [a] to [b].
Pt between(Pt a, Pt b, double t) =>
    (x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t);

Pt middle(Pt a, Pt b) => between(a, b, 0.5);

double distance(Pt a, Pt b) =>
    math.sqrt((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y));

Pt offset(Pt p, double dx, double dy) => (x: p.x + dx, y: p.y + dy);

/// The full-height line at [x].
Segment vertical(double x, {int? color, LineDash? dash}) =>
    Segment((x: x, y: 0), (x: x, y: 1),
        extendStart: true, extendEnd: true, color: color, dash: dash);

/// Settings of a tool whose info box shows only while it is placed or
/// selected.
const infoOff = <String, Object?>{'info': false};

TextShape label(Pt at, String text,
        {ShapeTextAlign align = ShapeTextAlign.center, int? color}) =>
    TextShape(at, text, size: labelSize, align: align, color: color);

/// `2.00 (4.00%), 20.0 pips`; no percent of a zero price, no pips without
/// [PaneSpace.pip].
String changeText(PaneSpace s, double from, double to) {
  final percent = (to - from) / from.abs() * 100;
  final pips = s.pip == null
      ? null
      : ((to - from) / s.pip!)
          .toStringAsFixed(1)
          .replaceFirst(RegExp(r'^-0\.0$'), '0.0');
  return [
    s.formatPrice(to - from),
    if (percent.isFinite) ' (${percent.toStringAsFixed(2)}%)',
    if (pips != null) ', $pips pips',
  ].join();
}

String barsText(PaneSpace s, Anchor from, Anchor to) {
  final n = (s.indexOf(to.time) - s.indexOf(from.time)).round();
  return n.abs() == 1 ? '$n bar' : '$n bars';
}

/// A level without trailing zeros: 0.618, 0.5, 1.
String levelText(double v) =>
    v.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

/// y of [price], or null where a log scale has none.
double? levelY(PaneSpace s, double price) =>
    s.scale.mode == ScaleMode.log && price <= 0
        ? null
        : s.scale.priceToY(price);

/// How far the line [a]-[b] must move to pass through [p]: up or down, or
/// sideways when it is vertical.
Pt shiftThrough(Pt a, Pt b, Pt p) {
  final dx = b.x - a.x;
  if (dx.abs() < 1e-6) return (x: p.x - a.x, y: 0);
  return (x: 0, y: p.y - (a.y + (b.y - a.y) * (p.x - a.x) / dx));
}

/// The two sides of an arrowhead at [tip], coming from [from]: 12 px at 30
/// degrees. Nothing when they are the same point.
List<Shape> arrowHead(Pt from, Pt tip) {
  final length = distance(from, tip);
  if (!(length > 1e-6)) return const [];
  final back = math.atan2(from.y - tip.y, from.x - tip.x);
  Pt side(double turn) =>
      offset(tip, 12 * math.cos(back + turn), 12 * math.sin(back + turn));
  return [
    Polyline([side(math.pi / 6), tip, side(-math.pi / 6)])
  ];
}
