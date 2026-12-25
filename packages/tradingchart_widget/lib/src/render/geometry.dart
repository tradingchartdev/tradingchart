import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Path;

import 'package:tradingchart_core/tradingchart_core.dart';

import 'scene.dart';

/// Growable float buffer reused across frames, so drawing allocates nothing
/// per bar.
final class FloatBuffer {
  Float32List _data = Float32List(4096);
  int length = 0;

  bool get isEmpty => length == 0;

  /// The filled part, without copying.
  Float32List get view => Float32List.sublistView(_data, 0, length);

  void clear() => length = 0;

  void line(double x1, double y1, double x2, double y2) {
    _room(4);
    _data[length++] = x1;
    _data[length++] = y1;
    _data[length++] = x2;
    _data[length++] = y2;
  }

  void point(double x, double y) {
    _room(2);
    _data[length++] = x;
    _data[length++] = y;
  }

  /// Two triangles: (l,t) (r,t) (r,b) and (l,t) (r,b) (l,b).
  void rect(double l, double t, double r, double b) {
    _room(12);
    final d = _data;
    var n = length;
    d[n++] = l;
    d[n++] = t;
    d[n++] = r;
    d[n++] = t;
    d[n++] = r;
    d[n++] = b;
    d[n++] = l;
    d[n++] = t;
    d[n++] = r;
    d[n++] = b;
    d[n++] = l;
    d[n++] = b;
    length = n;
  }

  void triangle(
      double x1, double y1, double x2, double y2, double x3, double y3) {
    _room(6);
    final d = _data;
    var n = length;
    d[n++] = x1;
    d[n++] = y1;
    d[n++] = x2;
    d[n++] = y2;
    d[n++] = x3;
    d[n++] = y3;
    length = n;
  }

  void _room(int n) {
    if (length + n <= _data.length) return;
    final next = Float32List(math.max(_data.length * 2, length + n));
    next.setRange(0, length, _data);
    _data = next;
  }
}

/// Candle-family geometry for one frame in the main pane, split by colour:
/// candles (also Heikin Ashi, given its bars), hollow candles and OHLC bars.
final class SeriesGeometry {
  final upBodies = FloatBuffer();
  final downBodies = FloatBuffer();
  final upWicks = FloatBuffer();
  final downWicks = FloatBuffer();
  final upBorders = FloatBuffer();
  final downBorders = FloatBuffer();

  /// Bars with a colour of their own, by that colour.
  final own = <int, ({FloatBuffer bodies, FloatBuffer lines})>{};

  /// [ChartType.bars]: a high-low line, open tick left, close tick right,
  /// coloured by close vs open. [ChartType.hollowCandles]: coloured by close
  /// vs previous close, hollow when close > open. Anything else: candles.
  /// [style] can colour bars and candles by the previous close too, and leave
  /// parts out. A bar with a [colorOf] is all in that colour, in [own].
  void build(BarData bars, ChartScene scene,
      {ChartType type = ChartType.candles,
      SeriesStyle style = const SeriesStyle(),
      int? Function(int i)? colorOf}) {
    if (own.length > 100) own.clear();
    for (final o in own.values) {
      o.bodies.clear();
      o.lines.clear();
    }
    ({FloatBuffer bodies, FloatBuffer lines})? ownOf(int i) =>
        switch (colorOf?.call(i)) {
          final c? => own[c] ??= (bodies: FloatBuffer(), lines: FloatBuffer()),
          null => null,
        };
    upBodies.clear();
    downBodies.clear();
    upWicks.clear();
    downWicks.clear();
    upBorders.clear();
    downBorders.clear();
    final range = scene.range;
    if (range == null) return;
    final s = scene.main.price;
    if (scene.viewport.barSpacing < 2) {
      _compressed(bars, scene, s, range.first, range.last, style, ownOf);
      return;
    }
    final half = barHalfWidth(scene);
    for (var i = range.first; i <= range.last; i++) {
      final x = scene.xOf(i);
      final o = bars.open(i), c = bars.close(i);
      final yo = s.priceToY(o), yc = s.priceToY(c);
      final yh = s.priceToY(bars.high(i)), yl = s.priceToY(bars.low(i));
      final top = math.min(yo, yc);
      final bottom = math.max(math.max(yo, yc), top + 1);
      final mine = ownOf(i);
      switch (type) {
        case ChartType.bars:
          final w = mine?.lines ?? (style.rises(bars, i) ? upWicks : downWicks);
          w.line(x, yh, x, yl);
          if (!style.hlc) w.line(x - half, yo, x, yo);
          w.line(x, yc, x + half, yc);
        case ChartType.hollowCandles:
          final up = c >= (i > 0 ? bars.close(i - 1) : o);
          final w = mine?.lines ?? (up ? upWicks : downWicks);
          w
            ..line(x, math.min(yh, yl), x, top)
            ..line(x, bottom, x, math.max(yh, yl));
          if (c > o) {
            _outline(w, x, half, top, bottom);
          } else {
            (mine?.bodies ?? (up ? upBodies : downBodies))
                .rect(x - half, top, x + half, bottom);
          }
        default:
          final up = style.rises(bars, i);
          if (style.body) {
            (mine?.bodies ?? (up ? upBodies : downBodies))
                .rect(x - half, top, x + half, bottom);
          }
          if (style.borders) {
            _outline(mine?.lines ?? (up ? upBorders : downBorders), x, half,
                top, bottom);
          }
          if (!style.wick) continue;
          final w = mine?.lines ?? (up ? upWicks : downWicks);
          if (style.body) {
            w.line(x, yh, x, yl);
          } else {
            // Not through an empty body.
            w
              ..line(x, math.min(yh, yl), x, top)
              ..line(x, bottom, x, math.max(yh, yl));
          }
      }
    }
  }

  static void _outline(
          FloatBuffer b, double x, double half, double top, double bottom) =>
      b
        ..line(x - half, top, x + half, top)
        ..line(x + half, top, x + half, bottom)
        ..line(x + half, bottom, x - half, bottom)
        ..line(x - half, bottom, x - half, top);

  /// Several bars per pixel: one high-low line per pixel column.
  void _compressed(
      BarData bars,
      ChartScene scene,
      PriceScale s,
      int first,
      int last,
      SeriesStyle style,
      ({FloatBuffer bodies, FloatBuffer lines})? Function(int i) ownOf) {
    var before = first > 0 ? bars.close(first - 1) : bars.open(first);
    var col = scene.xOf(first).floor();
    var open = bars.open(first), close = bars.close(first);
    var high = bars.high(first), low = bars.low(first);

    void flush(int i) {
      final x = col + 0.5;
      final yh = s.priceToY(high);
      final yl = math.max(s.priceToY(low), yh + 1);
      final up = close >= (style.byPreviousClose ? before : open);
      (ownOf(i)?.lines ?? (up ? upWicks : downWicks)).line(x, yh, x, yl);
      before = close;
    }

    for (var i = first + 1; i <= last; i++) {
      final c = scene.xOf(i).floor();
      if (c != col) {
        flush(i - 1);
        col = c;
        open = bars.open(i);
        high = bars.high(i);
        low = bars.low(i);
      } else {
        high = math.max(high, bars.high(i));
        low = math.min(low, bars.low(i));
      }
      close = bars.close(i);
    }
    flush(last);
  }
}

/// Half the width of a candle body or histogram bar.
double barHalfWidth(ChartScene scene) =>
    math.max(0.5, (scene.viewport.barSpacing * 0.8).floorToDouble() / 2);

/// Columns from [bottom] (y) to each close, coloured by close vs previous
/// close (the first bar compares with its open).
void buildColumns(FloatBuffer up, FloatBuffer down, BarData bars,
    ChartScene scene, PriceScale s, double bottom) {
  up.clear();
  down.clear();
  final range = scene.range;
  if (range == null) return;
  final half = barHalfWidth(scene);
  for (var i = range.first; i <= range.last; i++) {
    final c = bars.close(i);
    final rising = c >= (i > 0 ? bars.close(i - 1) : bars.open(i));
    final x = scene.xOf(i), y = s.priceToY(c);
    (rising ? up : down)
        .rect(x - half, math.min(y, bottom), x + half, math.max(y, bottom));
  }
}

/// One body from high to low per bar (at least 1 px tall).
void buildHighLow(
    FloatBuffer out, BarData bars, ChartScene scene, PriceScale s) {
  out.clear();
  final range = scene.range;
  if (range == null) return;
  final half = barHalfWidth(scene);
  for (var i = range.first; i <= range.last; i++) {
    final x = scene.xOf(i);
    final a = s.priceToY(bars.high(i)), b = s.priceToY(bars.low(i));
    final top = math.min(a, b);
    out.rect(x - half, top, x + half, math.max(math.max(a, b), top + 1));
  }
}

/// The segments in [b] as one path, joined where one starts at the end of the
/// one before. Many segments draw about three times faster this way than as
/// separate lines.
Path linePath(FloatBuffer b) {
  final path = Path();
  final v = b.view;
  for (var i = 0; i < v.length; i += 4) {
    if (i == 0 || v[i] != v[i - 2] || v[i + 1] != v[i - 1]) {
      path.moveTo(v[i], v[i + 1]);
    }
    path.lineTo(v[i + 2], v[i + 3]);
  }
  return path;
}

/// Segments between neighbouring finite values of one plot, drawn [shift]
/// bars to the right.
void buildLine(
        FloatBuffer out, Float64List values, ChartScene scene, PriceScale s,
        [int shift = 0]) =>
    buildPolyline(out, (i) => values[i], scene, s, shift);

/// Segments between neighbouring finite values of [v].
void buildPolyline(
    FloatBuffer out, double Function(int i) v, ChartScene scene, PriceScale s,
    [int shift = 0]) {
  out.clear();
  final range = scene.rangeOf(shift);
  if (range == null) return;
  for (var i = range.first; i < range.last; i++) {
    final a = v(i), b = v(i + 1);
    if (a.isFinite && b.isFinite) {
      out.line(scene.xOf(i + shift), s.priceToY(a), scene.xOf(i + shift + 1),
          s.priceToY(b));
    }
  }
}

/// Horizontal to the next bar, then vertical to its value.
void buildSteps(
    FloatBuffer out, double Function(int i) v, ChartScene scene, PriceScale s) {
  out.clear();
  final range = scene.range;
  if (range == null) return;
  for (var i = range.first; i < range.last; i++) {
    final a = v(i), b = v(i + 1);
    if (!(a.isFinite && b.isFinite)) continue;
    final x0 = scene.xOf(i), x1 = scene.xOf(i + 1);
    final ya = s.priceToY(a);
    out
      ..line(x0, ya, x1, ya)
      ..line(x1, ya, x1, s.priceToY(b));
  }
}

/// One (x, y) pair per finite value of [v].
void buildPoints(
    FloatBuffer out, double Function(int i) v, ChartScene scene, PriceScale s,
    [int shift = 0]) {
  out.clear();
  final range = scene.rangeOf(shift);
  if (range == null) return;
  for (var i = range.first; i <= range.last; i++) {
    final a = v(i);
    if (a.isFinite) out.point(scene.xOf(i + shift), s.priceToY(a));
  }
}

/// Histogram bars from zero to each value, grouped by ARGB colour in [out]
/// (every buffer in [out] is cleared first). Below 2 px per bar, one bar per
/// pixel column: the largest value in that column.
void buildHistogram(
    Map<int, FloatBuffer> out,
    Float64List values,
    HistogramPlot plot,
    BarData bars,
    ChartScene scene,
    PriceScale s,
    ChartTheme theme) {
  for (final b in out.values) {
    b.clear();
  }
  final range = scene.rangeOf(plot.shift);
  if (range == null) return;
  final base = s.priceToY(0).clamp(s.top, s.bottom).toDouble();

  void bar(int i, double left, double right) {
    final v = values[i];
    if (!v.isFinite) return;
    final barUp = bars.close(i) >= bars.open(i);
    final prev = i > 0 ? values[i - 1] : double.nan;
    final color = plot.colorOf(v, prev, barUp) ??
        (plot.isUp(v, prev, barUp)
            ? theme.volumeUpColor
            : theme.volumeDownColor);
    final y = s.priceToY(v);
    out
        .putIfAbsent(color, FloatBuffer.new)
        .rect(left, math.min(y, base), right, math.max(y, base));
  }

  if (scene.viewport.barSpacing >= 2) {
    final half = barHalfWidth(scene);
    for (var i = range.first; i <= range.last; i++) {
      final x = scene.xOf(i + plot.shift);
      bar(i, x - half, x + half);
    }
    return;
  }
  var col = scene.xOf(range.first + plot.shift).floor();
  var best = range.first;
  for (var i = range.first + 1; i <= range.last; i++) {
    final c = scene.xOf(i + plot.shift).floor();
    if (c != col) {
      bar(best, col.toDouble(), col + 1.0);
      col = c;
      best = i;
    } else if (!(values[best].abs() >= values[i].abs())) {
      best = i;
    }
  }
  bar(best, col.toDouble(), col + 1.0);
}

/// Triangles shading between [a] and either [b] or a fixed [level].
void buildFill(FloatBuffer out, Float64List a, ChartScene scene, PriceScale s,
        {Float64List? b, double? level, FloatBuffer? below, int shift = 0}) =>
    buildBand(out, (i) => a[i],
        b != null ? (i) => b[i] : (_) => level ?? double.nan, scene, s,
        below: below, shift: shift);

/// Triangles shading between [a] and [b] wherever both are finite. With
/// [below], the parts where [a] is the smaller value go there.
void buildBand(FloatBuffer out, double Function(int i) a,
    double Function(int i) b, ChartScene scene, PriceScale s,
    {FloatBuffer? below, int shift = 0}) {
  out.clear();
  below?.clear();
  final under = below ?? out;
  final range = scene.rangeOf(shift);
  if (range == null) return;
  for (var i = range.first; i < range.last; i++) {
    final a0 = a(i), a1 = a(i + 1), b0 = b(i), b1 = b(i + 1);
    if (!(a0.isFinite && a1.isFinite && b0.isFinite && b1.isFinite)) continue;
    final x0 = scene.xOf(i + shift), x1 = scene.xOf(i + shift + 1);
    final ya0 = s.priceToY(a0), ya1 = s.priceToY(a1);
    final yb0 = s.priceToY(b0), yb1 = s.priceToY(b1);
    final d0 = ya0 - yb0, d1 = ya1 - yb1;
    if (d0 * d1 < 0) {
      // The lines cross: one triangle each side, meeting at the crossing,
      // so neither side's fill spills over into the other.
      final t = d0 / (d0 - d1);
      final xc = x0 + (x1 - x0) * t, yc = ya0 + (ya1 - ya0) * t;
      (a0 > b0 ? out : under).triangle(x0, ya0, xc, yc, x0, yb0);
      (a1 > b1 ? out : under).triangle(xc, yc, x1, ya1, x1, yb1);
      continue;
    }
    (a0 + a1 >= b0 + b1 ? out : under)
      ..triangle(x0, ya0, x1, ya1, x1, yb1)
      ..triangle(x0, ya0, x1, yb1, x0, yb0);
  }
}

/// A dashed line ([on] px on, then off until [period]) appended to [out],
/// starting [phase] px (0 to [period]) into the pattern.
void dashLine(FloatBuffer out, double x1, double y1, double x2, double y2,
    {double on = 4, double period = 8, double phase = 0}) {
  final length = math.sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1));
  if (length == 0) return;
  final dx = (x2 - x1) / length, dy = (y2 - y1) / length;
  for (var d = -phase; d < length; d += period) {
    final s = math.max(d, 0.0), e = math.min(d + on, length);
    if (e <= s) continue;
    out.line(x1 + dx * s, y1 + dy * s, x1 + dx * e, y1 + dy * e);
  }
}

/// How a [dash]ed line of [width] goes: this many px on, in every so many.
/// Dots are drawn as almost nothing with round ends.
(double on, double period) dashPattern(LineDash dash, double width) =>
    dash == LineDash.dotted ? (0.1, 2 + width * 2) : (3 + width, 6 + width * 2);

/// The segments of [line] as dashes in [out]. The pattern goes on over the
/// joints. Only from [top] to [bottom]: a line can go far outside the pane.
void dashSegments(FloatBuffer line, FloatBuffer out,
    {required double on,
    required double period,
    required double top,
    required double bottom}) {
  out.clear();
  final v = line.view;
  var along = 0.0;
  for (var i = 0; i < v.length; i += 4) {
    final x1 = v[i], y1 = v[i + 1], x2 = v[i + 2], y2 = v[i + 3];
    if (i > 0 && (x1 != v[i - 2] || y1 != v[i - 1])) along = 0;
    final dx = x2 - x1, dy = y2 - y1;
    final length = math.sqrt(dx * dx + dy * dy);
    var from = 0.0, to = 1.0;
    if (dy != 0) {
      final a = (top - y1) / dy, b = (bottom - y1) / dy;
      from = math.max(from, math.min(a, b));
      to = math.min(to, math.max(a, b));
    } else if (y1 < top || y1 > bottom) {
      to = 0;
    }
    if (from < to) {
      dashLine(out, x1 + dx * from, y1 + dy * from, x1 + dx * to, y1 + dy * to,
          on: on, period: period, phase: (along + length * from) % period);
    }
    along += length;
  }
}
