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
  heikinAshi;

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
