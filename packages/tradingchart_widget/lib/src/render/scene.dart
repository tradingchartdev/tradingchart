import 'dart:math' as math;
import 'dart:ui';

import 'package:tradingchart_core/tradingchart_core.dart';

import '../controller.dart';
import 'frame.dart';

/// What the painters share for one frame: layout, visible bars and scales.
final class ChartScene {
  const ChartScene._(
      this.frame, this.viewport, this.range, this.price, this.volumeMax);

  static ChartScene compute(TradingChartController c, Size size) {
    final frame = ChartFrame.of(size);
    final v = c.viewport.value;
    final range = v.visibleRange(frame.plot.width, c.bars.length);
    var low = double.infinity, high = double.negativeInfinity, volumeMax = 0.0;
    if (range != null) {
      final r = c.priceRange.query(range.first, range.last);
      low = r.low;
      high = r.high;
      for (var k = 0; k < c.indicatorCount; k++) {
        for (var p = 0; p < c.indicatorAt(k).plots.length; p++) {
          final q = c.plotRange(k, p).query(range.first, range.last);
          low = math.min(low, q.low);
          high = math.max(high, q.high);
        }
      }
      volumeMax = c.volumeRange.query(range.first, range.last).high;
    }
    if (!low.isFinite || !high.isFinite) {
      low = 0;
      high = 1;
    }
    final price = PriceScale.fit(
        top: frame.plot.top, bottom: frame.plot.bottom, low: low, high: high);
    return ChartScene._(
        frame, v, range, price, volumeMax.isFinite ? volumeMax : 0);
  }

  final ChartFrame frame;
  final ChartViewport viewport;
  final ({int first, int last})? range;
  final PriceScale price;
  final double volumeMax;

  /// Centre x (box coordinates) of bar [i].
  double xOf(int i) =>
      frame.plot.left + viewport.indexToX(i.toDouble(), frame.plot.width);
}

/// Bar under box x, clamped to the data. Null without bars or plot.
int? barIndexAt(TradingChartController c, double x, Size size) {
  final plot = ChartFrame.of(size).plot;
  if (c.bars.isEmpty || plot.width <= 0) return null;
  return c.viewport.value
      .xToIndex(x - plot.left, plot.width)
      .round()
      .clamp(0, c.bars.length - 1);
}
