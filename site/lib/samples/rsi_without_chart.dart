import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

/// The RSI at the last of [bars], or NaN when there are too few.
double lastRsi(List<Bar> bars) {
  final series = BarSeries()..setAll(bars);
  final rsi = Rsi(14);
  final out = [
    for (var i = 0; i < rsi.plots.length + rsi.hiddenCount; i++)
      Float64List(series.length),
  ];
  rsi.compute(series, 0, out);
  return out[0].last;
}
