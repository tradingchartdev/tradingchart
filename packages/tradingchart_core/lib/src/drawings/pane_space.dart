import 'dart:math' as math;

import '../bar_series.dart';
import '../bricks.dart';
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
    this.formatPrice = _twoDecimals,
    this.pip,
    this.paneFixed = false,
    this.guest = false,
  }) : interval = interval != null && interval > 0 ? interval : defaultInterval;

  static String _twoDecimals(double price) => price.toStringAsFixed(2);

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

  /// Price as text, as the chart shows it.
  final String Function(double price) formatPrice;

  /// Price of one pip, for texts that measure; null: they show no pips.
  final double? pip;

  /// Anchors are shares (0 to 1) of the pane's width (time) and height from
  /// the top (price), instead of a time and a price.
  final bool paneFixed;

  /// The main pane, for an indicator that also draws there
  /// (`Indicator.drawsOnMain`).
  final bool guest;

  /// The pane's edges in pixels.
  double get top => scale.top;
  double get bottom => scale.bottom;

  /// This space with [paneFixed] set to [fixed].
  PaneSpace fixedIf(bool fixed) => fixed == paneFixed
      ? this
      : PaneSpace(
          bars: bars,
          viewport: viewport,
          width: width,
          scale: scale,
          interval: interval,
          formatPrice: formatPrice,
          pip: pip,
          paneFixed: fixed,
          guest: guest);

  double indexOf(double time) =>
      bars.isEmpty ? time / interval : bars.indexAt(time, interval);

  double timeOf(double index) =>
      bars.isEmpty ? index * interval : bars.timeAt(index, interval);

  Pt toPixel(Anchor a) => paneFixed
      ? (x: a.time * width, y: top + a.price * (bottom - top))
      : (
          x: viewport.indexToX(indexOf(a.time), width),
          y: scale.priceToY(a.price)
        );

  /// The anchor at [p]. With [snap] its time is a bar's time (a whole
  /// interval step outside the bars).
  Anchor toAnchor(Pt p, {bool snap = true}) {
    if (paneFixed) {
      return (time: p.x / width, price: (p.y - top) / (bottom - top));
    }
    var i = viewport.xToIndex(p.x, width);
    if (snap) i = i.roundToDouble();
    return (time: timeOf(i), price: scale.yToPrice(p.y));
  }

  /// The bar whose high or low is at most [reach] px from [a], for
  /// [Drawing.anchorBars]. Null: there is none, or the bars are bricks.
  AnchorBar? barAt(Anchor a, {double reach = 10}) {
    if (paneFixed || bars.isEmpty || bars is Bricks) return null;
    final i = bars.countUntil(a.time) - 1;
    if (i < 0 || bars.time(i) != a.time) return null;
    double off(double price) =>
        (scale.priceToY(price) - scale.priceToY(a.price)).abs();
    final up = off(bars.high(i)), down = off(bars.low(i));
    if (!(math.min(up, down) <= reach)) return null;
    const day = Duration.millisecondsPerDay;
    // A month has up to 31 days; the next bar tells.
    final length = interval >= 28 * day ? 31.0 * day : interval;
    final next = i + 1 < bars.length ? bars.time(i + 1) - a.time : length;
    return (
      high: up <= down,
      price: up <= down ? bars.high(i) : bars.low(i),
      length: math.min(length, next).round(),
    );
  }

  /// [a] moved by ([dx], [dy]) px. Its time moves by whole bars, so anchors
  /// moved together keep their distances.
  Anchor shift(Anchor a, double dx, double dy) {
    if (paneFixed) {
      final p = toPixel(a);
      return toAnchor((x: p.x + dx, y: p.y + dy));
    }
    final steps = (dx / viewport.barSpacing).round();
    return (
      time: steps == 0 ? a.time : timeOf(indexOf(a.time) + steps),
      price: dy == 0 ? a.price : scale.yToPrice(scale.priceToY(a.price) + dy),
    );
  }
}
