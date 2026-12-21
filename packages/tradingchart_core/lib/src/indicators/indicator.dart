import 'dart:typed_data';

import '../bar_series.dart';

/// Where an indicator goes when added without a pane: on the main pane or in
/// a new pane below. Users can move it anywhere later.
enum IndicatorPlacement { overlay, pane }

/// One output of an indicator. Each plot has one output array.
sealed class PlotSpec {
  const PlotSpec({required this.name});

  final String name;
}

final class LinePlot extends PlotSpec {
  const LinePlot({required super.name, required this.color, this.width = 1.5});

  final int color;
  final double width;
}

/// How a histogram bar picks up/down colour: by the value's sign, or by the
/// bar's direction (close >= open), as volume does.
enum HistogramColorBy { sign, bar }

/// Bars from zero to each value. A null colour means the theme's volume
/// colour for that direction. Fading colours (MACD style) are used when the
/// value is smaller in size than the previous one.
final class HistogramPlot extends PlotSpec {
  const HistogramPlot({
    required super.name,
    this.up,
    this.down,
    this.upFading,
    this.downFading,
    this.colorBy = HistogramColorBy.sign,
  });

  final int? up;
  final int? down;
  final int? upFading;
  final int? downFading;
  final HistogramColorBy colorBy;

  /// Whether value [v] on a bar that closed up ([barUp]) uses the up colour.
  bool isUp(double v, bool barUp) =>
      colorBy == HistogramColorBy.bar ? barUp : v >= 0;

  /// Colour of [v] after [prev]; null = the theme's volume colour.
  int? colorOf(double v, double prev, bool barUp) {
    final fading = prev.isFinite && v.abs() < prev.abs();
    return isUp(v, barUp)
        ? (fading ? upFading ?? up : up)
        : (fading ? downFading ?? down : down);
  }
}

/// A horizontal line at a fixed value, such as RSI 70 and 30.
final class Level {
  const Level(this.value,
      {required this.color, this.width = 1, this.dashed = true});

  final double value;
  final int color;
  final double width;
  final bool dashed;
}

/// Shading between plot [plotA] and either plot [plotB] or level [levelB]
/// (indexes into the indicator's plots and levels).
final class PlotFill {
  const PlotFill.plots(this.plotA, int this.plotB, {required this.color})
      : levelB = null;
  const PlotFill.level(this.plotA, int this.levelB, {required this.color})
      : plotB = null;

  final int plotA;
  final int? plotB;
  final int? levelB;
  final int color;
}

/// Which price of a bar an indicator reads.
enum PriceSource {
  open,
  high,
  low,
  close,
  hl2,
  hlc3;

  double of(BarData b, int i) => switch (this) {
        PriceSource.open => b.open(i),
        PriceSource.high => b.high(i),
        PriceSource.low => b.low(i),
        PriceSource.close => b.close(i),
        PriceSource.hl2 => (b.high(i) + b.low(i)) / 2,
        PriceSource.hlc3 => (b.high(i) + b.low(i) + b.close(i)) / 3,
      };
}

/// Turns bars into plots. Built-ins and (later) user scripts both extend
/// this, so the renderer cannot tell them apart.
abstract class Indicator {
  const Indicator();

  /// Unique on one chart, e.g. `ema_20_close`.
  String get id;

  IndicatorPlacement get placement;

  List<PlotSpec> get plots;

  /// Name shown in the pane legend.
  String get title => plots.isEmpty ? id : plots.first.name;

  List<Level> get levels => const [];

  List<PlotFill> get fills => const [];

  /// True: drawn on its own scale in the bottom 20% of a pane it shares with
  /// other series (volume). Alone in a pane it uses the pane's scale.
  bool get ownScale => false;

  /// Writes values for bars `fromIndex..bars.length - 1` into `out[plot][i]`
  /// (NaN = no value). Values before [fromIndex] are from earlier calls and
  /// may be read. Each `out[plot]` is at least `bars.length` long.
  void compute(BarData bars, int fromIndex, List<Float64List> out);

  /// Must include a `type` key known to the [IndicatorRegistry].
  Map<String, Object?> toJson();
}
