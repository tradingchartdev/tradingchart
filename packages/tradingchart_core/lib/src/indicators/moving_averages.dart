import 'dart:math' as math;
import 'dart:typed_data';

import '../bar_series.dart';
import '../drawings/drawing.dart' show LineDash;
import '../json.dart';
import 'indicator.dart';

/// Charts saved before there was a width have none.
double _widthOf(Map<String, Object?> j) {
  final v = j['width'] == null ? 1.5 : readNum(j, 'width');
  return v.isFinite && v > 0
      ? v
      : throw const FormatException('"width" must be above 0');
}

LineDash _dashOf(Map<String, Object?> j) =>
    j['dash'] == null ? LineDash.solid : readEnum(j, 'dash', LineDash.values);

/// Simple moving average.
final class Sma extends Indicator {
  Sma(this.period,
      {this.source = PriceSource.close,
      this.color = 0xFFF2A93B,
      this.width = 1.5,
      this.dash = LineDash.solid}) {
    if (period < 1) {
      throw ArgumentError.value(period, 'period', 'must be >= 1');
    }
  }

  factory Sma.fromJson(Map<String, Object?> j) => Sma(readInt(j, 'period'),
      source: readEnum(j, 'source', PriceSource.values),
      color: readInt(j, 'color'),
      width: _widthOf(j),
      dash: _dashOf(j));

  final int period;
  final PriceSource source;
  final int color;
  final double width;
  final LineDash dash;

  @override
  String get id => 'sma_${period}_${source.name}';

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'SMA $period', color: color, width: width, dash: dash),
  ];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final o = out[0];
    final s0 = math.max(0, fromIndex - period + 1);
    var sum = 0.0;
    for (var i = s0; i < fromIndex; i++) {
      sum += source.of(bars, i);
    }
    for (var i = fromIndex; i < bars.length; i++) {
      sum += source.of(bars, i);
      if (i - period >= s0) sum -= source.of(bars, i - period);
      o[i] = i >= period - 1 ? sum / period : double.nan;
    }
  }

  @override
  Map<String, Object?> toJson() => {
        'type': 'sma',
        'period': period,
        'source': source.name,
        'color': color,
        'width': width,
        'dash': dash.name
      };
}

/// Exponential moving average, seeded with the SMA of the first [period] bars.
final class Ema extends Indicator {
  Ema(this.period,
      {this.source = PriceSource.close,
      this.color = 0xFF4C8DF6,
      this.width = 1.5,
      this.dash = LineDash.solid}) {
    if (period < 1) {
      throw ArgumentError.value(period, 'period', 'must be >= 1');
    }
  }

  factory Ema.fromJson(Map<String, Object?> j) => Ema(readInt(j, 'period'),
      source: readEnum(j, 'source', PriceSource.values),
      color: readInt(j, 'color'),
      width: _widthOf(j),
      dash: _dashOf(j));

  final int period;
  final PriceSource source;
  final int color;
  final double width;
  final LineDash dash;

  @override
  String get id => 'ema_${period}_${source.name}';

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'EMA $period', color: color, width: width, dash: dash),
  ];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final o = out[0];
    final n = bars.length;
    var start = fromIndex;
    if (start <= period - 1) {
      var sum = 0.0;
      for (var i = 0; i < math.min(n, period); i++) {
        sum += source.of(bars, i);
        o[i] = double.nan;
      }
      if (n < period) return;
      o[period - 1] = sum / period;
      start = period;
    }
    for (var i = start; i < n; i++) {
      o[i] = (2 * source.of(bars, i) + (period - 1) * o[i - 1]) / (period + 1);
    }
  }

  @override
  Map<String, Object?> toJson() => {
        'type': 'ema',
        'period': period,
        'source': source.name,
        'color': color,
        'width': width,
        'dash': dash.name
      };
}
