import 'dart:math' as math;
import 'dart:ui';

/// Where the plot and the axes go inside the chart box.
final class ChartFrame {
  const ChartFrame._(this.plot, this.priceAxis, this.timeAxis);

  factory ChartFrame.of(Size size) {
    final w = math.max(0.0, size.width - priceAxisWidth);
    final h = math.max(0.0, size.height - timeAxisHeight);
    return ChartFrame._(
      Rect.fromLTWH(0, 0, w, h),
      Rect.fromLTWH(w, 0, size.width - w, h),
      Rect.fromLTWH(0, h, size.width, size.height - h),
    );
  }

  static const priceAxisWidth = 64.0;
  static const timeAxisHeight = 24.0;

  /// Share of the plot height used by volume bars at the bottom.
  static const volumeShare = 0.2;

  final Rect plot;
  final Rect priceAxis;
  final Rect timeAxis;
}
