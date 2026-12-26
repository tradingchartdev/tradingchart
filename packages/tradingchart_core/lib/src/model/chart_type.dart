import '../bricks.dart';

/// How the main pane draws the bars. Every type draws one shape per bar.
enum ChartType {
  bars,
  candles,
  hollowCandles,
  line,
  lineWithMarkers,
  stepLine,
  area,
  hlcArea,
  baseline,
  columns,
  highLow,
  heikinAshi,

  /// Bricks of one size, without time; see [Bricks].
  renko,

  /// Bars that all have the same height; see [Bricks].
  range;

  /// The bars come from moves of the price, not from time.
  bool get isBricks => this == ChartType.renko || this == ChartType.range;

  /// Autoscale fits closes only (the line family), not highs and lows.
  bool get fitsCloses => switch (this) {
        ChartType.line ||
        ChartType.lineWithMarkers ||
        ChartType.stepLine ||
        ChartType.area ||
        ChartType.baseline ||
        ChartType.columns =>
          true,
        _ => false,
      };
}
