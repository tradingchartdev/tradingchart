import 'dart:math' as math;

import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../props.dart';
import '../shape.dart';
import 'helpers.dart';

/// Account size and percent of it at risk: when both are set, a position
/// shows the quantity.
const _sizing = <String, Object?>{'account': 0, 'risk': 0};

/// Distances in price and time, and trades with a target and a stop.
const measureTools = <DrawingTool>[
  FunctionTool('priceRange', 2, _priceRange),
  FunctionTool('dateRange', 2, _dateRange),
  FunctionTool('datePriceRange', 2, _datePriceRange),
  FunctionTool('longPosition', 1, _position,
      minAnchors: 3, complete: _completeLong, props: _sizing),
  FunctionTool('shortPosition', 1, _position,
      minAnchors: 3, complete: _completeShort, props: _sizing),
];

FillShape _between(Pt a, Pt b, {int? color}) =>
    FillShape([a, (x: b.x, y: a.y), b, (x: a.x, y: b.y)], color: color);

String _priceText(Drawing d, PaneSpace s) =>
    changeText(s, d.anchors[0].price, d.anchors[1].price);

/// `10 bars, 1d 2h`.
String _timeText(PaneSpace s, Anchor from, Anchor to) {
  final ms = to.time - from.time;
  if (!ms.isFinite) return barsText(s, from, to);
  final m = (ms.abs() / 60000).floor();
  final parts = [
    if (m >= 1440) '${m ~/ 1440}d',
    if (m ~/ 60 % 24 > 0) '${m ~/ 60 % 24}h',
    if (m % 60 > 0) '${m % 60}m',
    if (m == 0) '${(ms.abs() / 1000).round()}s',
  ];
  return '${barsText(s, from, to)}, ${ms < 0 ? '-' : ''}${parts.join(' ')}';
}

/// The way between two anchors, in two lines: `2.00 (4.00%), 20.0 pips` and
/// `10 bars, 1d 2h`.
String measureText(PaneSpace s, Anchor from, Anchor to) =>
    '${changeText(s, from.price, to.price)}\n${_timeText(s, from, to)}';

List<Shape> _acrossArrow(Pt a, Pt b) {
  final y = (a.y + b.y) / 2;
  return [
    Segment((x: a.x, y: y), (x: b.x, y: y)),
    ...arrowHead((x: a.x, y: y), (x: b.x, y: y)),
  ];
}

List<Shape> _upArrow(Pt a, Pt b) {
  final x = (a.x + b.x) / 2;
  return [
    Segment((x: x, y: a.y), (x: x, y: b.y)),
    ...arrowHead((x: x, y: a.y), (x: x, y: b.y)),
  ];
}

/// Beyond the second anchor, away from the first.
TextShape _result(Pt a, Pt b, String text) =>
    label((x: (a.x + b.x) / 2, y: b.y + (b.y > a.y ? 18 : -18)), text);

List<Shape> _priceRange(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  return [
    _between(a, b),
    Segment(a, (x: b.x, y: a.y)),
    Segment((x: a.x, y: b.y), b),
    ..._upArrow(a, b),
    _result(a, b, _priceText(d, s)),
  ];
}

List<Shape> _dateRange(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  return [
    _between(a, b),
    Segment(a, (x: a.x, y: b.y)),
    Segment((x: b.x, y: a.y), b),
    ..._acrossArrow(a, b),
    _result(a, b, _timeText(s, d.anchors[0], d.anchors[1])),
  ];
}

List<Shape> _datePriceRange(Drawing d, PaneSpace s) {
  final [a, b] = pixels(d, s, 2);
  return [
    _between(a, b),
    Polygon([a, (x: b.x, y: a.y), b, (x: a.x, y: b.y)]),
    ..._upArrow(a, b),
    ..._acrossArrow(a, b),
    _result(a, b, measureText(s, d.anchors[0], d.anchors[1])),
  ];
}

List<Anchor> _completeLong(List<Anchor> a, PaneSpace s) => _trade(a[0], s, 1);
List<Anchor> _completeShort(List<Anchor> a, PaneSpace s) => _trade(a[0], s, -1);

/// Entry, target and stop: 20 bars wide, each 15% of the visible price range
/// away. A positive entry keeps both above zero.
List<Anchor> _trade(Anchor entry, PaneSpace s, int sign) {
  final p = entry.price;
  final range = (s.scale.yToPrice(s.top) - s.scale.yToPrice(s.bottom)).abs();
  final d = p > 0 ? math.min(range * 0.15, p / 2) : range * 0.15;
  final end = s.timeOf(s.indexOf(entry.time) + 20);
  return [
    entry,
    (time: end, price: p + d * sign),
    (time: end, price: p - d * sign),
  ];
}

const _green = 0xFF1DB98A, _red = 0xFFE5484D;

/// Anchors: entry, target (its time is the right edge) and stop.
List<Shape> _position(Drawing d, PaneSpace s) {
  final [entry, target, stop] = pixels(d, s, 3);
  final [e, t, x, ...] = d.anchors;
  final right = target.x, middleX = (entry.x + right) / 2;
  final risk = (e.price - x.price).abs();
  final ratio = (t.price - e.price).abs() / risk;
  final quantity =
      numProp(d, 'account', 0) * numProp(d, 'risk', 0) / 100 / risk;
  final size = quantity > 0 && quantity.isFinite
      ? ', Qty ${quantity.toStringAsFixed(2)}'
      : '';
  double outside(double y) => y + (y < entry.y ? -10 : 10);
  return [
    _between(entry, target, color: argbWithAlpha(_green, 0x33)),
    _between(entry, (x: right, y: stop.y), color: argbWithAlpha(_red, 0x33)),
    Segment((x: entry.x, y: target.y), target, color: _green),
    Segment((x: entry.x, y: stop.y), (x: right, y: stop.y), color: _red),
    Segment(entry, (x: right, y: entry.y)),
    label((
      x: middleX,
      y: outside(target.y)
    ), 'Target ${changeText(s, e.price, t.price)}', color: _green),
    label((
      x: middleX,
      y: outside(stop.y)
    ), 'Stop ${changeText(s, e.price, x.price)}', color: _red),
    if (ratio.isFinite)
      label((x: middleX, y: entry.y - 10),
          'Risk/reward ${ratio.toStringAsFixed(2)}$size'),
  ];
}
