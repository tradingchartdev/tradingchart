import 'dart:typed_data';

import '../bar_series.dart';
import '../json.dart';
import 'indicator.dart';

/// Bar volume as a histogram coloured by bar direction. Null colours use the
/// theme's volume colours.
final class Volume extends Indicator {
  Volume({this.up, this.down});

  factory Volume.fromJson(Map<String, Object?> j) =>
      Volume(up: readOptInt(j, 'up'), down: readOptInt(j, 'down'));

  final int? up;
  final int? down;

  @override
  String get id => 'volume';

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  bool get ownScale => true;

  @override
  late final List<PlotSpec> plots = [
    HistogramPlot(
        name: 'Vol', up: up, down: down, colorBy: HistogramColorBy.bar),
  ];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final o = out[0];
    for (var i = fromIndex; i < bars.length; i++) {
      o[i] = bars.volume(i);
    }
  }

  @override
  Map<String, Object?> toJson() => {
        'type': 'volume',
        if (up != null) 'up': up,
        if (down != null) 'down': down,
      };
}
