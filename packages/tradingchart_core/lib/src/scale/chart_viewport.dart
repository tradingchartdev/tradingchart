import 'dart:math' as math;

/// Horizontal view state: how wide a bar is and which bar sits at the right
/// edge. Immutable; every change returns a new value.
///
/// Bar `i` is centred at `x = width - (rightIndex - i + 0.5) * barSpacing`,
/// with x measured from the plot's left edge.
final class ChartViewport {
  const ChartViewport({this.barSpacing = 8, this.rightIndex = 0});

  static const minBarSpacing = 0.5;
  static const maxBarSpacing = 100.0;

  /// Empty bars kept right of the last bar by [followLast].
  static const rightMarginBars = 5.0;

  final double barSpacing;
  final double rightIndex;

  /// Same zoom, scrolled so the last of [length] bars is visible.
  ChartViewport followLast(int length) => ChartViewport(
      barSpacing: barSpacing, rightIndex: length - 1 + rightMarginBars);

  double indexToX(double i, double width) =>
      width - (rightIndex - i + 0.5) * barSpacing;

  double xToIndex(double x, double width) =>
      rightIndex + 0.5 - (width - x) / barSpacing;

  /// Bars to draw (one extra each side), clamped to the data. Null when none.
  /// With [shift], the bars whose values are visible when each is drawn
  /// [shift] bars to the right of its own place.
  ({int first, int last})? visibleRange(double width, int length,
      {int shift = 0}) {
    if (length == 0 || width <= 0) return null;
    final first = math.max(0, xToIndex(0, width).floor() - 1 - shift);
    final last = math.min(length - 1, rightIndex.ceil() + 1 - shift);
    return first <= last ? (first: first, last: last) : null;
  }

  /// Positive [dx] (finger moves right) shows older bars.
  ChartViewport pan(double dx) => ChartViewport(
      barSpacing: barSpacing, rightIndex: rightIndex - dx / barSpacing);

  /// Multiplies bar spacing by [factor], keeping the bar under [anchorX] fixed.
  ChartViewport zoom(double factor, double anchorX, double width) {
    final spacing =
        (barSpacing * factor).clamp(minBarSpacing, maxBarSpacing).toDouble();
    final anchor = xToIndex(anchorX, width);
    return ChartViewport(
        barSpacing: spacing,
        rightIndex: anchor - 0.5 + (width - anchorX) / spacing);
  }

  /// Keeps at least 3 bars on screen.
  ChartViewport clamp(int length, double width) {
    if (length == 0 || width <= 0) return this;
    final lo = math.min(2.0, length - 1.0);
    final hi = math.max(lo, length - 1 + width / barSpacing - 3);
    final r = rightIndex.clamp(lo, hi).toDouble();
    return r == rightIndex
        ? this
        : ChartViewport(barSpacing: barSpacing, rightIndex: r);
  }

  @override
  bool operator ==(Object other) =>
      other is ChartViewport &&
      other.barSpacing == barSpacing &&
      other.rightIndex == rightIndex;

  @override
  int get hashCode => Object.hash(barSpacing, rightIndex);

  @override
  String toString() =>
      'ChartViewport(barSpacing: $barSpacing, rightIndex: $rightIndex)';
}
