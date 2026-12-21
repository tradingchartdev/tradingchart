/// Maps price to y (pixels, growing down) for one pane. Immutable.
final class PriceScale {
  const PriceScale({
    required this.top,
    required this.bottom,
    required this.min,
    required this.max,
  });

  /// Fits [low]..[high] between [top] and [bottom], with [margin] (a share of
  /// the range) above and below. A flat range gets +-1% of the price (+-1 at
  /// zero), so nothing divides by zero.
  factory PriceScale.fit({
    required double top,
    required double bottom,
    required double low,
    required double high,
    double margin = 0.1,
  }) {
    final pad = high == low
        ? (low == 0 ? 1.0 : low.abs() * 0.01)
        : (high - low) * margin;
    return PriceScale(
        top: top, bottom: bottom, min: low - pad, max: high + pad);
  }

  final double top;
  final double bottom;
  final double min;
  final double max;

  double priceToY(double price) =>
      bottom - (price - min) / (max - min) * (bottom - top);

  double yToPrice(double y) =>
      min + (bottom - y) / (bottom - top) * (max - min);
}
