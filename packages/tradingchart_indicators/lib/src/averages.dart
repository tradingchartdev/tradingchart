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

/// Goes [k] of the way from the value before to the price, for each bar from
/// [first] on. The first one starts at the price before it.
void _follow(m.Values price, Float64List o, int from, int n, int first,
    double Function(int i) k) {
  for (var i = from; i < n; i++) {
    if (i < first) {
      o[i] = double.nan;
      continue;
    }
    final before = i == first ? price(i - 1) : o[i - 1];
    o[i] = before + k(i) * (price(i) - before);
  }
}

/// Adaptive moving average (AMA) of Kaufman: quick in a straight move, slow in
/// a sideways market.
final class AdaptiveAverage extends MovingAverage {
  AdaptiveAverage(super.period,
      {this.fast = 2,
      this.slow = 30,
      super.source,
      super.color = 0xFFFFCA28,
      super.width,
      super.dash}) {
    checkPeriod(fast, 'fast');
    checkPeriod(slow, 'slow');
  }
  AdaptiveAverage.fromJson(Map<String, Object?> j)
      : fast = checkPeriod(intOf(j, 'fast', 2), 'fast'),
        slow = checkPeriod(intOf(j, 'slow', 30), 'slow'),
        super._json(j, 9, 0xFFFFCA28);

  final int fast;
  final int slow;

  @override
  String get type => 'ama';

  @override
  Map<String, Object> get inputs =>
      {'period': period, 'fast': fast, 'slow': slow, ...super.inputs};

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final v = prices(bars), n = bars.length;
    final way = m.sums((i) => (v(i) - v(i - 1)).abs(), period, 1);
    final quick = 2 / (fast + 1), calm = 2 / (slow + 1);
    _follow(v, out[0], fromIndex, n, period, (i) {
      final all = way(i);
      final straight = all == 0 ? 0 : (v(i) - v(i - period)).abs() / all;
      final k = straight * (quick - calm) + calm;
      return k * k;
    });
    if (fromIndex < period && n >= period) out[0][period - 1] = v(period - 1);
  }
}

/// Variable index dynamic average (VIDYA) of Chande: an exponential average
/// that is quicker the more the price moves in one direction.
final class Vidya extends MovingAverage {
  Vidya(super.period,
      {this.cmoPeriod = 9,
      super.source,
      super.color = 0xFF7E9BFF,
      super.width,
      super.dash}) {
    checkPeriod(cmoPeriod, 'cmoPeriod');
  }
  Vidya.fromJson(Map<String, Object?> j)
      : cmoPeriod = checkPeriod(intOf(j, 'cmoPeriod', 9), 'cmoPeriod'),
        super._json(j, 12, 0xFF7E9BFF);

  /// Bars of the momentum (Chande's) that sets the speed.
  final int cmoPeriod;

  @override
  String get type => 'vidya';

  @override
  Map<String, Object> get inputs =>
      {'period': period, 'cmoPeriod': cmoPeriod, ...super.inputs};

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final v = prices(bars);
    final way = m.sums((i) => (v(i) - v(i - 1)).abs(), cmoPeriod, 1);
    _follow(v, out[0], fromIndex, bars.length, cmoPeriod + period - 1, (i) {
      final all = way(i);
      // Rises less falls are what is left between the first and the last.
      return all == 0
          ? 0
          : 2 / (period + 1) * (v(i) - v(i - cmoPeriod)).abs() / all;
    });
  }
}

/// Fractal adaptive moving average (FRAMA) of Ehlers: quick when both halves of
/// the last bars go the same way, slow when they cover the same ground.
final class FractalAverage extends MovingAverage {
  FractalAverage(super.period,
      {super.source, super.color = 0xFF4DD0A6, super.width, super.dash});
  FractalAverage.fromJson(Map<String, Object?> j)
      : super._json(j, 14, 0xFF4DD0A6);

  @override
  String get type => 'frama';

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [o, high, low] = out;
    m.extreme(bars.high, high, fromIndex, n, period, 1);
    m.extreme(bars.low, low, fromIndex, n, period, -1);
    _follow(prices(bars), o, fromIndex, n, 2 * period - 1, (i) {
      final j = i - period;
      final halves = high[i] - low[i] + high[j] - low[j];
      final whole = math.max(high[i], high[j]) - math.min(low[i], low[j]);
      if (halves <= 0 || whole <= 0) return 1;
      final dimension = math.log(2 * halves / whole) / math.ln2;
      // A gap between the halves would make it go past the price.
      return math.min(1, math.exp(-4.6 * (dimension - 1)));
    });
  }
}
