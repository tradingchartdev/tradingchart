import 'dart:math' as math;
import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';

import 'base.dart';
import 'math.dart' as m;

/// One line on the chart: an average of [source] over [length] bars.
sealed class MovingAverage extends CatalogIndicator {
  MovingAverage(this.length,
      {this.source = PriceSource.close, required this.color}) {
    period(length, 'period');
  }

  MovingAverage._json(Map<String, Object?> j, int length, int color)
      : this(intOf(j, 'period', length),
            source: sourceOf(j), color: intOf(j, 'color', color));

  final int length;
  final PriceSource source;
  final int color;

  @override
  Map<String, Object> get inputs =>
      {'period': length, 'source': source.name, 'color': color};

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: '${type.toUpperCase()} $length', color: color),
  ];

  /// [source] of [bars].
  m.Values prices(BarData bars) => (i) => source.of(bars, i);
}

/// Weighted moving average: the newer a bar, the more it counts.
final class Wma extends MovingAverage {
  Wma(super.length, {super.source, super.color = 0xFFB07CF0});
  Wma.fromJson(Map<String, Object?> j) : super._json(j, 9, 0xFFB07CF0);

  @override
  String get type => 'wma';

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      m.weighted(prices(bars), out[0], fromIndex, bars.length, length);
}

/// Hull moving average: smooth, with little delay.
final class Hma extends MovingAverage {
  Hma(super.length, {super.source, super.color = 0xFF26C6DA});
  Hma.fromJson(Map<String, Object?> j) : super._json(j, 9, 0xFF26C6DA);

  @override
  String get type => 'hma';

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length, v = prices(bars);
    final [o, half, full] = out;
    m.weighted(v, half, fromIndex, n, math.max(1, length ~/ 2));
    m.weighted(v, full, fromIndex, n, length);
    m.weighted((i) => 2 * half[i] - full[i], o, fromIndex, n,
        math.sqrt(length).floor(), length - 1);
  }
}

/// Wilder's moving average, also called smoothed or SMMA.
final class Rma extends MovingAverage {
  Rma(super.length, {super.source, super.color = 0xFFEC6FA9});
  Rma.fromJson(Map<String, Object?> j) : super._json(j, 7, 0xFFEC6FA9);

  @override
  String get type => 'rma';

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      m.rma(prices(bars), out[0], fromIndex, bars.length, length);
}

/// Double exponential moving average.
final class Dema extends MovingAverage {
  Dema(super.length, {super.source, super.color = 0xFF66BB6A});
  Dema.fromJson(Map<String, Object?> j) : super._json(j, 9, 0xFF66BB6A);

  @override
  String get type => 'dema';

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [o, e1, e2] = out;
    m.ema(prices(bars), e1, fromIndex, n, length);
    m.ema((i) => e1[i], e2, fromIndex, n, length, length - 1);
    for (var i = fromIndex; i < n; i++) {
      o[i] = 2 * e1[i] - e2[i];
    }
  }
}

/// Triple exponential moving average.
final class Tema extends MovingAverage {
  Tema(super.length, {super.source, super.color = 0xFFFF8A65});
  Tema.fromJson(Map<String, Object?> j) : super._json(j, 9, 0xFFFF8A65);

  @override
  String get type => 'tema';

  @override
  int get hiddenCount => 3;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [o, e1, e2, e3] = out;
    m.ema(prices(bars), e1, fromIndex, n, length);
    m.ema((i) => e1[i], e2, fromIndex, n, length, length - 1);
    m.ema((i) => e2[i], e3, fromIndex, n, length, 2 * length - 2);
    for (var i = fromIndex; i < n; i++) {
      o[i] = 3 * (e1[i] - e2[i]) + e3[i];
    }
  }
}

/// Volume weighted moving average. No value where the bars have no volume.
final class Vwma extends MovingAverage {
  Vwma(super.length, {super.source, super.color = 0xFFFFD54F});
  Vwma.fromJson(Map<String, Object?> j) : super._json(j, 20, 0xFFFFD54F);

  @override
  String get type => 'vwma';

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final v = prices(bars);
    m.eachWindow(out[0], fromIndex, bars.length, length, 0, (i) {
      final volume = m.windowSum(bars.volume, i, length);
      return volume > 0
          ? m.windowSum((j) => v(j) * bars.volume(j), i, length) / volume
          : double.nan;
    });
  }
}
