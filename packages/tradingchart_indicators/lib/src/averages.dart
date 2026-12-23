import 'dart:math' as math;
import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';

import 'base.dart';
import 'math.dart' as m;

/// One line on the chart: an average of [source] over [period] bars.
sealed class MovingAverage extends CatalogIndicator {
  MovingAverage(this.period,
      {this.source = PriceSource.close,
      required this.color,
      this.width = 1.5,
      this.dash = LineDash.solid}) {
    checkPeriod(period, 'period');
  }

  MovingAverage._json(Map<String, Object?> j, int period, int color)
      : this(intOf(j, 'period', period),
            source: sourceOf(j),
            color: intOf(j, 'color', color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  final int period;
  final PriceSource source;
  final int color;
  final double width;
  final LineDash dash;

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'source': source.name,
        'color': color,
        'width': width,
        'dash': dash.name
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(
        name: '${type.toUpperCase()} $period',
        color: color,
        width: width,
        dash: dash),
  ];

  /// [source] of [bars].
  m.Values prices(BarData bars) => (i) => source.of(bars, i);
}

/// Weighted moving average: the newer a bar, the more it counts.
final class Wma extends MovingAverage {
  Wma(super.period,
      {super.source, super.color = 0xFFB07CF0, super.width, super.dash});
  Wma.fromJson(Map<String, Object?> j) : super._json(j, 9, 0xFFB07CF0);

  @override
  String get type => 'wma';

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      m.weighted(prices(bars), out[0], fromIndex, bars.length, period);
}

/// Hull moving average: smooth, with little delay.
final class Hma extends MovingAverage {
  Hma(super.period,
      {super.source, super.color = 0xFF26C6DA, super.width, super.dash});
  Hma.fromJson(Map<String, Object?> j) : super._json(j, 9, 0xFF26C6DA);

  @override
  String get type => 'hma';

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length, v = prices(bars);
    final [o, half, full] = out;
    m.weighted(v, half, fromIndex, n, math.max(1, period ~/ 2));
    m.weighted(v, full, fromIndex, n, period);
    m.weighted((i) => 2 * half[i] - full[i], o, fromIndex, n,
        math.sqrt(period).floor(), period - 1);
  }
}

/// Wilder's moving average, also called smoothed or SMMA.
final class Rma extends MovingAverage {
  Rma(super.period,
      {super.source, super.color = 0xFFEC6FA9, super.width, super.dash});
  Rma.fromJson(Map<String, Object?> j) : super._json(j, 7, 0xFFEC6FA9);

  @override
  String get type => 'rma';

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      m.rma(prices(bars), out[0], fromIndex, bars.length, period);
}

/// Double exponential moving average.
final class Dema extends MovingAverage {
  Dema(super.period,
      {super.source, super.color = 0xFF66BB6A, super.width, super.dash});
  Dema.fromJson(Map<String, Object?> j) : super._json(j, 9, 0xFF66BB6A);

  @override
  String get type => 'dema';

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [o, e1, e2] = out;
    m.ema(prices(bars), e1, fromIndex, n, period);
    m.ema((i) => e1[i], e2, fromIndex, n, period, period - 1);
    for (var i = fromIndex; i < n; i++) {
      o[i] = 2 * e1[i] - e2[i];
    }
  }
}

/// Triple exponential moving average.
final class Tema extends MovingAverage {
  Tema(super.period,
      {super.source, super.color = 0xFFFF8A65, super.width, super.dash});
  Tema.fromJson(Map<String, Object?> j) : super._json(j, 9, 0xFFFF8A65);

  @override
  String get type => 'tema';

  @override
  int get hiddenCount => 3;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [o, e1, e2, e3] = out;
    m.ema(prices(bars), e1, fromIndex, n, period);
    m.ema((i) => e1[i], e2, fromIndex, n, period, period - 1);
    m.ema((i) => e2[i], e3, fromIndex, n, period, 2 * period - 2);
    for (var i = fromIndex; i < n; i++) {
      o[i] = 3 * (e1[i] - e2[i]) + e3[i];
    }
  }
}

/// Volume weighted moving average. No value where the bars have no volume.
final class Vwma extends MovingAverage {
  Vwma(super.period,
      {super.source, super.color = 0xFFFFD54F, super.width, super.dash});
  Vwma.fromJson(Map<String, Object?> j) : super._json(j, 20, 0xFFFFD54F);

  @override
  String get type => 'vwma';

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final v = prices(bars);
    final traded = m.sums((i) => v(i) * bars.volume(i), period);
    final volume = m.sums(bars.volume, period);
    m.eachWindow(out[0], fromIndex, bars.length, period, 0, (i) {
      final t = traded(i), all = volume(i);
      return all > 0 ? t / all : double.nan;
    });
  }
}
