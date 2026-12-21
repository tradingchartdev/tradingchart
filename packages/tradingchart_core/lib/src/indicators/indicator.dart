import 'dart:typed_data';

import '../bar_series.dart';

/// Where an indicator draws. Separate panes come in v0.2.
enum IndicatorPlacement { overlay }

/// How a plot is drawn. More kinds come in v0.2.
enum PlotKind { line }

/// One output line (or later histogram, shape...) of an indicator.
final class PlotSpec {
  const PlotSpec({
    required this.name,
    required this.color,
    this.kind = PlotKind.line,
    this.width = 1.5,
  });

  final String name;
  final int color;
  final PlotKind kind;
  final double width;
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

/// Turns bars into plots. Built-ins and (later) user scripts both implement
/// this, so the renderer cannot tell them apart.
abstract interface class Indicator {
  /// Unique on one chart, e.g. `ema_20_close`.
  String get id;

  IndicatorPlacement get placement;

  List<PlotSpec> get plots;

  /// Writes values for bars `fromIndex..bars.length - 1` into `out[plot][i]`
  /// (NaN = no value). Values before [fromIndex] are from earlier calls and
  /// may be read. Each `out[plot]` is at least `bars.length` long.
  void compute(BarData bars, int fromIndex, List<Float64List> out);

  /// Must include a `type` key known to the [IndicatorRegistry].
  Map<String, Object?> toJson();
}
