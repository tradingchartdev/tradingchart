import 'dart:math' as math;

import 'package:tradingchart_widget/tradingchart_widget.dart';

/// The parts of a [DrawingStyle] a tool can use. [stroke] is the line's width
/// and dash, [extend] its two ends.
enum StylePart { line, fill, text, textSize, stroke, extend }

/// The parts that change what [tool] draws for [d], found by drawing it with
/// each part changed. Works for an app's own tools too.
Set<StylePart> stylePartsOf(DrawingTool tool, Drawing d, BarData bars) {
  if (d.anchors.length < tool.minAnchors) return const {};
  final space = _spaceFor(tool, d, bars);
  List<Object?> look(DrawingStyle s) => [
        for (final shape in tool.build(d.copyWith(style: s), space))
          ..._look(shape, s)
      ];
  bool same(List<Object?> a, List<Object?> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);

  const base = DrawingStyle(
      lineColor: 0xFF000001, fillColor: 0xFF000002, textColor: 0xFF000003);
  final plain = look(base);
  bool uses(DrawingStyle changed) => !same(plain, look(changed));
  return {
    if (uses(base.copyWith(lineColor: 0xFF000009))) StylePart.line,
    if (uses(base.copyWith(fillColor: 0xFF000009))) StylePart.fill,
    if (uses(base.copyWith(textColor: 0xFF000009))) StylePart.text,
    if (uses(base.copyWith(textSize: 30))) StylePart.textSize,
    if (uses(base.copyWith(lineWidth: 9))) StylePart.stroke,
    if (uses(base.copyWith(extendStart: true)) ||
        uses(base.copyWith(extendEnd: true)))
      StylePart.extend,
  };
}

/// Whether what [tool] draws for [d] can be seen from [time] on: an anchor is
/// there, or a line goes on to the right.
bool reachesPast(DrawingTool tool, Drawing d, BarData bars, double time) =>
    d.anchors.any((a) => a.time >= time) ||
    tool.build(d, _spaceFor(tool, d, bars)).any((s) =>
        s is Segment &&
        (s.a.x <= s.b.x ? s.extendEnd : s.extendStart || s.a.x == s.b.x));

/// Everything of [s] that can differ, in the colours of [style].
List<Object?> _look(Shape s, DrawingStyle style) {
  List<Object?> outline() =>
      [s.color ?? style.lineColor, style.lineWidth, style.dash];
  return switch (s) {
    Segment() => [
        s.a, s.b, s.extendStart, s.extendEnd, ...outline() //
      ],
    Polyline(:final points) || Polygon(:final points) => [
        ...points,
        ...outline()
      ],
    Ellipse() => [s.center, s.rx, s.ry, s.rotation, ...outline()],
    Arc() => [s.center, s.radius, s.start, s.sweep, ...outline()],
    FillShape(:final points) => [...points, s.color ?? style.fillColor],
    TextShape() => [
        s.at, s.text, s.size, s.background, s.border, //
        s.color ?? style.textColor
      ],
  };
}

/// A pane around [d]'s anchors.
PaneSpace _spaceFor(DrawingTool tool, Drawing d, BarData bars) {
  final prices = [for (final a in d.anchors) a.price];
  final lo = prices.reduce(math.min), hi = prices.reduce(math.max);
  final pad = hi > lo ? (hi - lo) * 0.2 : math.max(hi.abs() * 0.01, 1e-6);
  PaneSpace at(double rightIndex) => PaneSpace(
      bars: bars,
      viewport: ChartViewport(rightIndex: rightIndex),
      width: 1000,
      scale: PriceScale(top: 0, bottom: 500, min: lo - pad, max: hi + pad),
      interval: bars.length < 2 ? null : bars.time(1) - bars.time(0));
  final last = [for (final a in d.anchors) at(0).indexOf(a.time)];
  return at(last.reduce(math.max) + 20).fixedIf(tool.paneFixed);
}
