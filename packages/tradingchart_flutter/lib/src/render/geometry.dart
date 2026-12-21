import 'dart:math' as math;
import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';

import 'frame.dart';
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

  void _room(int n) {
    if (length + n <= _data.length) return;
    final next = Float32List(math.max(_data.length * 2, length + n));
    next.setRange(0, length, _data);
    _data = next;
  }
}

/// Candle, wick and volume geometry for one frame, split by colour.
final class SeriesGeometry {
  final upBodies = FloatBuffer();
  final downBodies = FloatBuffer();
  final upWicks = FloatBuffer();
  final downWicks = FloatBuffer();
  final upVolume = FloatBuffer();
  final downVolume = FloatBuffer();

  void build(BarData bars, ChartScene scene) {
    upBodies.clear();
    downBodies.clear();
    upWicks.clear();
    downWicks.clear();
    upVolume.clear();
    downVolume.clear();
    final range = scene.range;
    if (range == null) return;
    if (scene.viewport.barSpacing < 2) {
      _compressed(bars, scene, range.first, range.last);
      return;
    }
    final s = scene.price;
    final plot = scene.frame.plot;
    final half =
        math.max(0.5, (scene.viewport.barSpacing * 0.8).floorToDouble() / 2);
    final volHeight = plot.height * ChartFrame.volumeShare;
    for (var i = range.first; i <= range.last; i++) {
      final x = scene.xOf(i);
      final o = bars.open(i), c = bars.close(i);
      final up = c >= o;
      final yo = s.priceToY(o), yc = s.priceToY(c);
      final top = math.min(yo, yc);
      final bottom = math.max(math.max(yo, yc), top + 1);
      (up ? upBodies : downBodies).rect(x - half, top, x + half, bottom);
      (up ? upWicks : downWicks)
          .line(x, s.priceToY(bars.high(i)), x, s.priceToY(bars.low(i)));
      if (scene.volumeMax > 0) {
        final h = bars.volume(i) / scene.volumeMax * volHeight;
        (up ? upVolume : downVolume)
            .rect(x - half, plot.bottom - h, x + half, plot.bottom);
      }
    }
  }

  /// Several bars per pixel: one high-low line per pixel column.
  void _compressed(BarData bars, ChartScene scene, int first, int last) {
    final s = scene.price;
    final plot = scene.frame.plot;
    final volHeight = plot.height * ChartFrame.volumeShare;
    var col = scene.xOf(first).floor();
    var open = bars.open(first), close = bars.close(first);
    var high = bars.high(first), low = bars.low(first);
    var volume = bars.volume(first);

    void flush() {
      final up = close >= open;
      final x = col + 0.5;
      final yh = s.priceToY(high);
      final yl = math.max(s.priceToY(low), yh + 1);
      (up ? upWicks : downWicks).line(x, yh, x, yl);
      if (scene.volumeMax > 0) {
        final h = volume / scene.volumeMax * volHeight;
        (up ? upVolume : downVolume)
            .rect(col.toDouble(), plot.bottom - h, col + 1.0, plot.bottom);
      }
    }

    for (var i = first + 1; i <= last; i++) {
      final c = scene.xOf(i).floor();
      if (c != col) {
        flush();
        col = c;
        open = bars.open(i);
        high = bars.high(i);
        low = bars.low(i);
        volume = bars.volume(i);
      } else {
        high = math.max(high, bars.high(i));
        low = math.min(low, bars.low(i));
        volume = math.max(volume, bars.volume(i));
      }
      close = bars.close(i);
    }
    flush();
  }
}

/// Segments between neighbouring finite values of one plot.
void buildLine(FloatBuffer out, Float64List values, ChartScene scene) {
  out.clear();
  final range = scene.range;
  if (range == null) return;
  final s = scene.price;
  for (var i = range.first; i < range.last; i++) {
    final a = values[i], b = values[i + 1];
    if (a.isFinite && b.isFinite) {
      out.line(scene.xOf(i), s.priceToY(a), scene.xOf(i + 1), s.priceToY(b));
    }
  }
}
