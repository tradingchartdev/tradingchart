import '../bar_series.dart';
import '../scale/chart_viewport.dart';
import '../scale/price_scale.dart';
import 'drawing.dart';
import 'shape.dart';

/// Time and price to pixels and back, for one pane in one frame.
///
/// Time maps to a fractional bar index: exact at bar times, linear between
/// two bars, and in steps of [interval] before the first and after the last
/// bar.
final class PaneSpace {
  const PaneSpace({
    required this.bars,
    required this.viewport,
    required this.width,
    required this.scale,
    double? interval,
  }) : interval = interval != null && interval > 0 ? interval : defaultInterval;

  /// Used when the interval is unknown (fewer than 2 bars).
  static const defaultInterval = 60000.0;

  /// Tools that read bars (regression trend) use these.
  final BarData bars;
  final ChartViewport viewport;

  /// Plot width in pixels.
  final double width;
  final PriceScale scale;

  /// Bar length in ms.
  final double interval;

  double indexOf(double time) {
    final n = bars.length;
    if (n == 0) return time / interval;
    final first = bars.time(0), last = bars.time(n - 1);
    if (time <= first) return (time - first) / interval;
    if (time >= last) return n - 1 + (time - last) / interval;
    var lo = 0, hi = n - 1; // time(lo) <= time < time(hi)
    while (hi - lo > 1) {
      final mid = (lo + hi) >> 1;
      if (bars.time(mid) <= time) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final t0 = bars.time(lo);
    return lo + (time - t0) / (bars.time(hi) - t0);
  }

  double timeOf(double index) {
    final n = bars.length;
    if (n == 0) return index * interval;
    if (index <= 0) return bars.time(0) + index * interval;
    if (index >= n - 1) return bars.time(n - 1) + (index - (n - 1)) * interval;
    final i = index.floor();
    final t0 = bars.time(i);
    return t0 + (index - i) * (bars.time(i + 1) - t0);
  }

  Pt toPixel(Anchor a) => (
        x: viewport.indexToX(indexOf(a.time), width),
        y: scale.priceToY(a.price)
      );

  /// The anchor at [p]. With [snap] its time is a bar's time (a whole
  /// interval step outside the bars).
  Anchor toAnchor(Pt p, {bool snap = true}) {
    var i = viewport.xToIndex(p.x, width);
    if (snap) i = i.roundToDouble();
    return (time: timeOf(i), price: scale.yToPrice(p.y));
  }
}
