import 'dart:math' as math;
import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';

import 'base.dart';
import 'math.dart' as m;

const _blue = 0xFF4C8DF6, _orange = 0xFFF2A93B, _purple = 0xFFB07CF0;
const _up = 0xFF1DB98A, _down = 0xFFE5484D;

/// Opens in its own pane.
sealed class _Oscillator extends CatalogIndicator {
  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;
}

/// Relative strength index: 0 to 100, high after rises, low after falls.
final class Rsi extends _Oscillator {
  Rsi(this.period,
      {this.source = PriceSource.close,
      this.upper = 70,
      this.lower = 30,
      this.upperLine = levelLine,
      this.lowerLine = levelLine,
      this.color = _purple,
      this.width = 1.5,
      this.dash = LineDash.solid}) {
    checkPeriod(period, 'period');
    finite(upper, 'upper');
    finite(lower, 'lower');
  }

  Rsi.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 14),
            source: sourceOf(j),
            upper: numOf(j, 'upper', 70),
            lower: numOf(j, 'lower', 30),
            upperLine: LineStyle.fromJson(j, 'upper'),
            lowerLine: LineStyle.fromJson(j, 'lower'),
            color: intOf(j, 'color', _purple),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  final int period;
  final PriceSource source;
  final double upper;
  final double lower;
  final LineStyle upperLine;
  final LineStyle lowerLine;
  final int color;
  final double width;
  final LineDash dash;

  @override
  String get type => 'rsi';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'source': source.name,
        'upper': upper,
        ...upperLine.inputs('upper'),
        'lower': lower,
        ...lowerLine.inputs('lower'),
        'color': color,
        'width': width,
        'dash': dash.name,
      };

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'RSI $period', color: color, width: width, dash: dash),
  ];

  @override
  late final List<Level> levels = [upperLine.at(upper), lowerLine.at(lower)];

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final [o, gains, losses] = out;
    _rsi((i) => source.of(bars, i), o, gains, losses, fromIndex, bars.length,
        period);
  }
}

void _rsi(m.Values v, Float64List o, Float64List gains, Float64List losses,
    int from, int n, int p) {
  m.rma((i) => math.max(0, v(i) - v(i - 1)), gains, from, n, p, 1);
  m.rma((i) => math.max(0, v(i - 1) - v(i)), losses, from, n, p, 1);
  for (var i = from; i < n; i++) {
    o[i] = losses[i] == 0 ? 100 : 100 - 100 / (1 + gains[i] / losses[i]);
  }
}

/// Moving average convergence divergence: a fast average less a slow one,
/// its own average, and the difference of both as a histogram.
final class Macd extends _Oscillator {
  Macd(
      {this.fast = 12,
      this.slow = 26,
      this.signal = 9,
      this.source = PriceSource.close,
      this.macdColor = _blue,
      this.macdWidth = 1.5,
      this.macdDash = LineDash.solid,
      this.signalColor = _orange,
      this.signalWidth = 1.5,
      this.signalDash = LineDash.solid,
      this.upColor = _up,
      this.downColor = _down}) {
    checkPeriod(fast, 'fast');
    checkPeriod(slow, 'slow');
    checkPeriod(signal, 'signal');
  }

  Macd.fromJson(Map<String, Object?> j)
      : this(
            fast: intOf(j, 'fast', 12),
            slow: intOf(j, 'slow', 26),
            signal: intOf(j, 'signal', 9),
            source: sourceOf(j),
            macdColor: intOf(j, 'macdColor', _blue),
            macdWidth: widthOf(j, 'macdWidth', 1.5),
            macdDash: enumOf(j, 'macdDash', LineDash.values, LineDash.solid),
            signalColor: intOf(j, 'signalColor', _orange),
            signalWidth: widthOf(j, 'signalWidth', 1.5),
            signalDash:
                enumOf(j, 'signalDash', LineDash.values, LineDash.solid),
            upColor: intOf(j, 'upColor', _up),
            downColor: intOf(j, 'downColor', _down));

  final int fast;
  final int slow;
  final int signal;
  final PriceSource source;
  final int macdColor;
  final double macdWidth;
  final LineDash macdDash;
  final int signalColor;
  final double signalWidth;
  final LineDash signalDash;
  final int upColor;
  final int downColor;

  @override
  String get type => 'macd';

  @override
  String get title => 'MACD $fast $slow $signal';

  @override
  ValueFormat get format => ValueFormat.price;

  @override
  Map<String, Object> get inputs => {
        'fast': fast,
        'slow': slow,
        'signal': signal,
        'source': source.name,
        'macdColor': macdColor,
        'macdWidth': macdWidth,
        'macdDash': macdDash.name,
        'signalColor': signalColor,
        'signalWidth': signalWidth,
        'signalDash': signalDash.name,
        'upColor': upColor,
        'downColor': downColor,
      };

  @override
  late final List<PlotSpec> plots = [
    HistogramPlot(
        name: 'Histogram',
        up: upColor,
        down: downColor,
        upFading: argbWithAlpha(upColor, 0x80),
        downFading: argbWithAlpha(downColor, 0x80)),
    LinePlot(name: 'MACD', color: macdColor, width: macdWidth, dash: macdDash),
    LinePlot(
        name: 'Signal',
        color: signalColor,
        width: signalWidth,
        dash: signalDash),
  ];

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [histogram, macd, average, quick, calm] = out;
    double v(int i) => source.of(bars, i);
    m.ema(v, quick, fromIndex, n, fast);
    m.ema(v, calm, fromIndex, n, slow);
    for (var i = fromIndex; i < n; i++) {
      macd[i] = quick[i] - calm[i];
    }
    m.ema((i) => macd[i], average, fromIndex, n, signal,
        math.max(fast, slow) - 1);
    for (var i = fromIndex; i < n; i++) {
      histogram[i] = macd[i] - average[i];
    }
  }
}

/// Two lines from 0 to 100 with an upper and a lower level.
sealed class _TwoLines extends _Oscillator {
  _TwoLines(this.upper, this.lower, this.kColor, this.dColor, this.kWidth,
      this.dWidth, this.kDash, this.dDash, this.upperLine, this.lowerLine) {
    finite(upper, 'upper');
    finite(lower, 'lower');
  }

  final double upper;
  final double lower;
  final LineStyle upperLine;
  final LineStyle lowerLine;
  final int kColor;
  final double kWidth;
  final LineDash kDash;
  final int dColor;
  final double dWidth;
  final LineDash dDash;

  /// The settings all of them share.
  Map<String, Object> get _shared => {
        'upper': upper,
        ...upperLine.inputs('upper'),
        'lower': lower,
        ...lowerLine.inputs('lower'),
        'kColor': kColor,
        'kWidth': kWidth,
        'kDash': kDash.name,
        'dColor': dColor,
        'dWidth': dWidth,
        'dDash': dDash.name,
      };

  @override
  List<PlotSpec> get plots => _lines;
  late final List<PlotSpec> _lines = [
    LinePlot(name: '%K', color: kColor, width: kWidth, dash: kDash),
    LinePlot(name: '%D', color: dColor, width: dWidth, dash: dDash),
  ];

  @override
  late final List<Level> levels = [upperLine.at(upper), lowerLine.at(lower)];
}

/// Stochastic: where the close is in the range of the last bars.
final class Stochastic extends _TwoLines {
  Stochastic(
      {this.period = 14,
      this.smooth = 3,
      this.dPeriod = 3,
      double upper = 80,
      double lower = 20,
      LineStyle upperLine = levelLine,
      LineStyle lowerLine = levelLine,
      int kColor = _blue,
      double kWidth = 1.5,
      LineDash kDash = LineDash.solid,
      int dColor = _orange,
      double dWidth = 1.5,
      LineDash dDash = LineDash.solid})
      : super(upper, lower, kColor, dColor, kWidth, dWidth, kDash, dDash,
            upperLine, lowerLine) {
    checkPeriod(period, 'period');
    checkPeriod(smooth, 'smooth');
    checkPeriod(dPeriod, 'dPeriod');
  }

  Stochastic.fromJson(Map<String, Object?> j)
      : this(
            period: intOf(j, 'period', 14),
            smooth: intOf(j, 'smooth', 3),
            dPeriod: intOf(j, 'dPeriod', 3),
            upper: numOf(j, 'upper', 80),
            lower: numOf(j, 'lower', 20),
            upperLine: LineStyle.fromJson(j, 'upper'),
            lowerLine: LineStyle.fromJson(j, 'lower'),
            kColor: intOf(j, 'kColor', _blue),
            kWidth: widthOf(j, 'kWidth', 1.5),
            kDash: enumOf(j, 'kDash', LineDash.values, LineDash.solid),
            dColor: intOf(j, 'dColor', _orange),
            dWidth: widthOf(j, 'dWidth', 1.5),
            dDash: enumOf(j, 'dDash', LineDash.values, LineDash.solid));

  final int period;
  final int smooth;
  final int dPeriod;

  @override
  String get type => 'stoch';

  @override
  String get title => 'Stoch $period $smooth $dPeriod';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'smooth': smooth,
        'dPeriod': dPeriod,
        ..._shared,
      };

  @override
  int get hiddenCount => 3;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [k, d, high, low, raw] = out;
    m.extreme(bars.high, high, fromIndex, n, period, 1);
    m.extreme(bars.low, low, fromIndex, n, period, -1);
    for (var i = fromIndex; i < n; i++) {
      raw[i] = 100 * m.place(bars.close(i), low[i], high[i]);
    }
    m.average((i) => raw[i], k, fromIndex, n, smooth, period - 1);
    m.average((i) => k[i], d, fromIndex, n, dPeriod, period + smooth - 2);
  }
}

/// Stochastic RSI: where the RSI is in its own range of the last bars.
final class StochRsi extends _TwoLines {
  StochRsi(
      {this.rsiPeriod = 14,
      this.stochPeriod = 14,
      this.smooth = 3,
      this.dPeriod = 3,
      this.source = PriceSource.close,
      double upper = 80,
      double lower = 20,
      LineStyle upperLine = levelLine,
      LineStyle lowerLine = levelLine,
      int kColor = _blue,
      double kWidth = 1.5,
      LineDash kDash = LineDash.solid,
      int dColor = _orange,
      double dWidth = 1.5,
      LineDash dDash = LineDash.solid})
      : super(upper, lower, kColor, dColor, kWidth, dWidth, kDash, dDash,
            upperLine, lowerLine) {
    checkPeriod(rsiPeriod, 'rsiPeriod');
    checkPeriod(stochPeriod, 'stochPeriod');
    checkPeriod(smooth, 'smooth');
    checkPeriod(dPeriod, 'dPeriod');
  }

  StochRsi.fromJson(Map<String, Object?> j)
      : this(
            rsiPeriod: intOf(j, 'rsiPeriod', 14),
            stochPeriod: intOf(j, 'stochPeriod', 14),
            smooth: intOf(j, 'smooth', 3),
            dPeriod: intOf(j, 'dPeriod', 3),
            source: sourceOf(j),
            upper: numOf(j, 'upper', 80),
            lower: numOf(j, 'lower', 20),
            upperLine: LineStyle.fromJson(j, 'upper'),
            lowerLine: LineStyle.fromJson(j, 'lower'),
            kColor: intOf(j, 'kColor', _blue),
            kWidth: widthOf(j, 'kWidth', 1.5),
            kDash: enumOf(j, 'kDash', LineDash.values, LineDash.solid),
            dColor: intOf(j, 'dColor', _orange),
            dWidth: widthOf(j, 'dWidth', 1.5),
            dDash: enumOf(j, 'dDash', LineDash.values, LineDash.solid));

  final int rsiPeriod;
  final int stochPeriod;
  final int smooth;
  final int dPeriod;
  final PriceSource source;

  @override
  String get type => 'stochrsi';

  @override
  String get title => 'Stoch RSI $rsiPeriod $stochPeriod $smooth $dPeriod';

  @override
  Map<String, Object> get inputs => {
        'rsiPeriod': rsiPeriod,
        'stochPeriod': stochPeriod,
        'smooth': smooth,
        'dPeriod': dPeriod,
        'source': source.name,
        ..._shared,
      };

  @override
  int get hiddenCount => 6;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [k, d, gains, losses, rsi, high, low, raw] = out;
    _rsi(
        (i) => source.of(bars, i), rsi, gains, losses, fromIndex, n, rsiPeriod);
    final first = rsiPeriod + stochPeriod - 1;
    m.extreme((i) => rsi[i], high, fromIndex, n, stochPeriod, 1, rsiPeriod);
    m.extreme((i) => rsi[i], low, fromIndex, n, stochPeriod, -1, rsiPeriod);
    for (var i = fromIndex; i < n; i++) {
      // On prices that stopped moving the RSI still changes by rounding.
      raw[i] = m.negligible(high[i] - low[i], 100)
          ? 50
          : 100 * m.place(rsi[i], low[i], high[i]);
    }
    m.average((i) => raw[i], k, fromIndex, n, smooth, first);
    m.average((i) => k[i], d, fromIndex, n, dPeriod, first + smooth - 1);
  }
}

/// KDJ: a stochastic with exponential smoothing and a faster third line, J.
final class Kdj extends _TwoLines {
  Kdj(
      {this.period = 9,
      this.kPeriod = 3,
      this.dPeriod = 3,
      double upper = 80,
      double lower = 20,
      LineStyle upperLine = levelLine,
      LineStyle lowerLine = levelLine,
      int kColor = _blue,
      double kWidth = 1.5,
      LineDash kDash = LineDash.solid,
      int dColor = _orange,
      double dWidth = 1.5,
      LineDash dDash = LineDash.solid,
      this.jColor = _purple,
      this.jWidth = 1.5,
      this.jDash = LineDash.solid})
      : super(upper, lower, kColor, dColor, kWidth, dWidth, kDash, dDash,
            upperLine, lowerLine) {
    checkPeriod(period, 'period');
    checkPeriod(kPeriod, 'kPeriod');
    checkPeriod(dPeriod, 'dPeriod');
  }

  Kdj.fromJson(Map<String, Object?> j)
      : this(
            period: intOf(j, 'period', 9),
            kPeriod: intOf(j, 'kPeriod', 3),
            dPeriod: intOf(j, 'dPeriod', 3),
            upper: numOf(j, 'upper', 80),
            lower: numOf(j, 'lower', 20),
            upperLine: LineStyle.fromJson(j, 'upper'),
            lowerLine: LineStyle.fromJson(j, 'lower'),
            kColor: intOf(j, 'kColor', _blue),
            kWidth: widthOf(j, 'kWidth', 1.5),
            kDash: enumOf(j, 'kDash', LineDash.values, LineDash.solid),
            dColor: intOf(j, 'dColor', _orange),
            dWidth: widthOf(j, 'dWidth', 1.5),
            dDash: enumOf(j, 'dDash', LineDash.values, LineDash.solid),
            jColor: intOf(j, 'jColor', _purple),
            jWidth: widthOf(j, 'jWidth', 1.5),
            jDash: enumOf(j, 'jDash', LineDash.values, LineDash.solid));

  final int period;
  final int kPeriod;
  final int dPeriod;
  final int jColor;
  final double jWidth;
  final LineDash jDash;

  @override
  String get type => 'kdj';

  @override
  String get title => 'KDJ $period $kPeriod $dPeriod';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'kPeriod': kPeriod,
        'dPeriod': dPeriod,
        ..._shared,
        'jColor': jColor,
        'jWidth': jWidth,
        'jDash': jDash.name,
      };

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'K', color: kColor, width: kWidth, dash: kDash),
    LinePlot(name: 'D', color: dColor, width: dWidth, dash: dDash),
    LinePlot(name: 'J', color: jColor, width: jWidth, dash: jDash),
  ];

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [k, d, j, high, low] = out;
    m.extreme(bars.high, high, fromIndex, n, period, 1);
    m.extreme(bars.low, low, fromIndex, n, period, -1);
    for (var i = fromIndex; i < n; i++) {
      if (i < period - 1) {
        k[i] = d[i] = j[i] = double.nan;
        continue;
      }
      // Both lines start from 50.
      final starts = i == period - 1;
      final raw = 100 * m.place(bars.close(i), low[i], high[i]);
      k[i] = ((kPeriod - 1) * (starts ? 50 : k[i - 1]) + raw) / kPeriod;
      d[i] = ((dPeriod - 1) * (starts ? 50 : d[i - 1]) + k[i]) / dPeriod;
      j[i] = 3 * k[i] - 2 * d[i];
    }
  }
}

/// Commodity channel index: how far the price is from its average, compared
/// with its usual distance.
final class Cci extends _Oscillator {
  Cci(this.period,
      {this.source = PriceSource.hlc3,
      this.upper = 100,
      this.lower = -100,
      this.upperLine = levelLine,
      this.lowerLine = levelLine,
      this.color = _blue,
      this.width = 1.5,
      this.dash = LineDash.solid}) {
    checkPeriod(period, 'period');
    finite(upper, 'upper');
    finite(lower, 'lower');
  }

  Cci.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 20),
            source: sourceOf(j, PriceSource.hlc3),
            upper: numOf(j, 'upper', 100),
            lower: numOf(j, 'lower', -100),
            upperLine: LineStyle.fromJson(j, 'upper'),
            lowerLine: LineStyle.fromJson(j, 'lower'),
            color: intOf(j, 'color', _blue),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  final int period;
  final PriceSource source;
  final double upper;
  final double lower;
  final LineStyle upperLine;
  final LineStyle lowerLine;
  final int color;
  final double width;
  final LineDash dash;

  @override
  String get type => 'cci';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'source': source.name,
        'upper': upper,
        ...upperLine.inputs('upper'),
        'lower': lower,
        ...lowerLine.inputs('lower'),
        'color': color,
        'width': width,
        'dash': dash.name,
      };

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'CCI $period', color: color, width: width, dash: dash),
  ];

  @override
  late final List<Level> levels = [upperLine.at(upper), lowerLine.at(lower)];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    double v(int i) => source.of(bars, i);
    final sum = m.sums(v, period);
    final (x, start) = m.recent(v, fromIndex, bars.length, period);
    m.eachWindow(out[0], fromIndex, bars.length, period, 0, (i) {
      final mean = sum(i) / period, end = i - start;
      var usual = 0.0;
      for (var j = end - period + 1; j <= end; j++) {
        usual += (x[j] - mean).abs();
      }
      usual /= period;
      return m.negligible(usual, mean) ? 0 : (x[end] - mean) / (0.015 * usual);
    });
  }
}

/// Williams %R: how far the close is below the highest high, 0 to -100.
final class WilliamsR extends _Oscillator {
  WilliamsR(this.period,
      {this.upper = -20,
      this.lower = -80,
      this.upperLine = levelLine,
      this.lowerLine = levelLine,
      this.color = _blue,
      this.width = 1.5,
      this.dash = LineDash.solid}) {
    checkPeriod(period, 'period');
    finite(upper, 'upper');
    finite(lower, 'lower');
  }

  WilliamsR.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 14),
            upper: numOf(j, 'upper', -20),
            lower: numOf(j, 'lower', -80),
            upperLine: LineStyle.fromJson(j, 'upper'),
            lowerLine: LineStyle.fromJson(j, 'lower'),
            color: intOf(j, 'color', _blue),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  final int period;
  final double upper;
  final double lower;
  final LineStyle upperLine;
  final LineStyle lowerLine;
  final int color;
  final double width;
  final LineDash dash;

  @override
  String get type => 'willr';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'upper': upper,
        ...upperLine.inputs('upper'),
        'lower': lower,
        ...lowerLine.inputs('lower'),
        'color': color,
        'width': width,
        'dash': dash.name
      };

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: '%R $period', color: color, width: width, dash: dash),
  ];

  @override
  late final List<Level> levels = [upperLine.at(upper), lowerLine.at(lower)];

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [o, high, low] = out;
    m.extreme(bars.high, high, fromIndex, n, period, 1);
    m.extreme(bars.low, low, fromIndex, n, period, -1);
    for (var i = fromIndex; i < n; i++) {
      o[i] = 100 * (m.place(bars.close(i), low[i], high[i]) - 1);
    }
  }
}

/// One line around 0 with a period and a price source.
sealed class _AroundZero extends _Oscillator {
  _AroundZero(this.period, this.source, this.color, this.width, this.dash,
      this.zeroLine) {
    checkPeriod(period, 'period');
  }

  final int period;
  final PriceSource source;
  final int color;
  final LineStyle zeroLine;
  final double width;
  final LineDash dash;

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'source': source.name,
        'color': color,
        'width': width,
        'dash': dash.name,
        ...zeroLine.inputs('zero')
      };

  @override
  late final List<Level> levels = [zeroLine.at(0)];
}

/// Rate of change: percent from the price [period] bars ago.
final class Roc extends _AroundZero {
  Roc(int period,
      {PriceSource source = PriceSource.close,
      int color = _blue,
      double width = 1.5,
      LineDash dash = LineDash.solid,
      LineStyle zeroLine = levelLine})
      : super(period, source, color, width, dash, zeroLine);

  Roc.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 9),
            source: sourceOf(j),
            color: intOf(j, 'color', _blue),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid),
            zeroLine: LineStyle.fromJson(j, 'zero'));

  @override
  String get type => 'roc';

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'ROC $period', color: color, width: width, dash: dash),
  ];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      m.eachWindow(out[0], fromIndex, bars.length, period + 1, 0, (i) {
        final before = source.of(bars, i - period);
        return before == 0 ? 0 : (source.of(bars, i) - before) / before * 100;
      });
}

/// Momentum: the price less the price [period] bars ago.
final class Momentum extends _AroundZero {
  Momentum(int period,
      {PriceSource source = PriceSource.close,
      int color = _blue,
      double width = 1.5,
      LineDash dash = LineDash.solid,
      LineStyle zeroLine = levelLine})
      : super(period, source, color, width, dash, zeroLine);

  Momentum.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 10),
            source: sourceOf(j),
            color: intOf(j, 'color', _blue),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid),
            zeroLine: LineStyle.fromJson(j, 'zero'));

  @override
  String get type => 'mom';

  @override
  ValueFormat get format => ValueFormat.price;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'Mom $period', color: color, width: width, dash: dash),
  ];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      m.eachWindow(out[0], fromIndex, bars.length, period + 1, 0,
          (i) => source.of(bars, i) - source.of(bars, i - period));
}

/// Awesome oscillator: a fast average of the bar middles less a slow one,
/// coloured by whether it rises or falls.
final class AwesomeOscillator extends _Oscillator {
  AwesomeOscillator(
      {this.fast = 5,
      this.slow = 34,
      this.upColor = _up,
      this.downColor = _down}) {
    checkPeriod(fast, 'fast');
    checkPeriod(slow, 'slow');
  }

  AwesomeOscillator.fromJson(Map<String, Object?> j)
      : this(
            fast: intOf(j, 'fast', 5),
            slow: intOf(j, 'slow', 34),
            upColor: intOf(j, 'upColor', _up),
            downColor: intOf(j, 'downColor', _down));

  final int fast;
  final int slow;
  final int upColor;
  final int downColor;

  @override
  String get type => 'ao';

  @override
  String get title => 'AO $fast $slow';

  @override
  ValueFormat get format => ValueFormat.price;

  @override
  Map<String, Object> get inputs => {
        'fast': fast,
        'slow': slow,
        'upColor': upColor,
        'downColor': downColor,
      };

  @override
  late final List<PlotSpec> plots = [
    HistogramPlot(
        name: 'AO',
        up: upColor,
        down: downColor,
        colorBy: HistogramColorBy.change),
  ];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    double v(int i) => PriceSource.hl2.of(bars, i);
    final short = m.sums(v, fast), long = m.sums(v, slow);
    m.eachWindow(out[0], fromIndex, bars.length, math.max(fast, slow), 0,
        (i) => short(i) / fast - long(i) / slow);
  }
}

/// TRIX: percent change per bar of a price smoothed three times.
final class Trix extends _AroundZero {
  Trix(int period,
      {PriceSource source = PriceSource.close,
      int color = _blue,
      double width = 1.5,
      LineDash dash = LineDash.solid,
      LineStyle zeroLine = levelLine})
      : super(period, source, color, width, dash, zeroLine);

  Trix.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 18),
            source: sourceOf(j),
            color: intOf(j, 'color', _blue),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid),
            zeroLine: LineStyle.fromJson(j, 'zero'));

  @override
  String get type => 'trix';

  @override
  ValueFormat get format => ValueFormat.fine;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'TRIX $period', color: color, width: width, dash: dash),
  ];

  @override
  int get hiddenCount => 3;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [o, e1, e2, e3] = out;
    m.ema((i) => source.of(bars, i), e1, fromIndex, n, period);
    m.ema((i) => e1[i], e2, fromIndex, n, period, period - 1);
    m.ema((i) => e2[i], e3, fromIndex, n, period, 2 * period - 2);
    m.eachWindow(o, fromIndex, n, 2, 3 * period - 3, (i) {
      final before = e3[i - 1];
      return before == 0 ? 0 : (e3[i] - before) / before * 100;
    });
  }
}

/// Columns from an exponential average of the closes to one end of the bar.
sealed class _Power extends _Oscillator {
  _Power(this.period, {this.upColor = _up, this.downColor = _down}) {
    checkPeriod(period, 'period');
  }

  _Power._json(Map<String, Object?> j)
      : this(intOf(j, 'period', 13),
            upColor: intOf(j, 'upColor', _up),
            downColor: intOf(j, 'downColor', _down));

  final int period;
  final int upColor;
  final int downColor;

  @override
  Map<String, Object> get inputs =>
      {'period': period, 'upColor': upColor, 'downColor': downColor};

  @override
  ValueFormat get format => ValueFormat.price;

  @override
  late final List<PlotSpec> plots = [
    HistogramPlot(name: title, up: upColor, down: downColor),
  ];

  @override
  int get hiddenCount => 1;

  double _price(BarData bars, int i);

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final [o, average] = out;
    m.ema(bars.close, average, fromIndex, bars.length, period);
    for (var i = fromIndex; i < bars.length; i++) {
      o[i] = _price(bars, i) - average[i];
    }
  }
}

/// Bulls power of Elder: how far buyers push the high above the average.
final class BullsPower extends _Power {
  BullsPower(super.period, {super.upColor, super.downColor});
  BullsPower.fromJson(super.j) : super._json();

  @override
  String get type => 'bulls';

  @override
  String get title => 'Bulls $period';

  @override
  double _price(BarData bars, int i) => bars.high(i);
}

/// Bears power of Elder: how far sellers push the low below the average.
final class BearsPower extends _Power {
  BearsPower(super.period, {super.upColor, super.downColor});
  BearsPower.fromJson(super.j) : super._json();

  @override
  String get type => 'bears';

  @override
  String get title => 'Bears $period';

  @override
  double _price(BarData bars, int i) => bars.low(i);
}

/// DeMarker: 0 to 1, high when highs rise more than lows fall.
final class DeMarker extends _Oscillator {
  DeMarker(this.period,
      {this.upper = 0.7,
      this.lower = 0.3,
      this.upperLine = levelLine,
      this.lowerLine = levelLine,
      this.color = _blue,
      this.width = 1.5,
      this.dash = LineDash.solid}) {
    checkPeriod(period, 'period');
    finite(upper, 'upper');
    finite(lower, 'lower');
  }

  DeMarker.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 14),
            upper: numOf(j, 'upper', 0.7),
            lower: numOf(j, 'lower', 0.3),
            upperLine: LineStyle.fromJson(j, 'upper'),
            lowerLine: LineStyle.fromJson(j, 'lower'),
            color: intOf(j, 'color', _blue),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  final int period;
  final double upper;
  final double lower;
  final LineStyle upperLine;
  final LineStyle lowerLine;
  final int color;
  final double width;
  final LineDash dash;

  @override
  String get type => 'demarker';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'upper': upper,
        'lower': lower,
        'color': color,
        'width': width,
        'dash': dash.name,
        ...upperLine.inputs('upper'),
        ...lowerLine.inputs('lower'),
      };

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'DeM $period', color: color, width: width, dash: dash),
  ];

  @override
  late final List<Level> levels = [upperLine.at(upper), lowerLine.at(lower)];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final up =
        m.sums((i) => math.max(bars.high(i) - bars.high(i - 1), 0), period, 1);
    final down =
        m.sums((i) => math.max(bars.low(i - 1) - bars.low(i), 0), period, 1);
    m.eachWindow(out[0], fromIndex, bars.length, period, 1, (i) {
      final rise = up(i);
      return m.place(rise, 0, rise + down(i));
    });
  }
}

/// Relative vigor index (RVI): whether bars close far from where they opened,
/// for their size, with a signal line.
final class RelativeVigor extends _Oscillator {
  RelativeVigor(this.period,
      {this.rviColor = _up,
      this.rviWidth = 1.5,
      this.rviDash = LineDash.solid,
      this.signalColor = _down,
      this.signalWidth = 1.5,
      this.signalDash = LineDash.solid,
      this.zeroLine = levelLine}) {
    checkPeriod(period, 'period');
  }

  RelativeVigor.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 10),
            rviColor: intOf(j, 'rviColor', _up),
            rviWidth: widthOf(j, 'rviWidth', 1.5),
            rviDash: enumOf(j, 'rviDash', LineDash.values, LineDash.solid),
            signalColor: intOf(j, 'signalColor', _down),
            signalWidth: widthOf(j, 'signalWidth', 1.5),
            signalDash:
                enumOf(j, 'signalDash', LineDash.values, LineDash.solid),
            zeroLine: LineStyle.fromJson(j, 'zero'));

  final int period;
  final int rviColor;
  final double rviWidth;
  final LineDash rviDash;
  final int signalColor;
  final double signalWidth;
  final LineDash signalDash;
  final LineStyle zeroLine;

  @override
  String get type => 'rvi';

  @override
  String get title => 'RVI $period';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'rviColor': rviColor,
        'rviWidth': rviWidth,
        'rviDash': rviDash.name,
        'signalColor': signalColor,
        'signalWidth': signalWidth,
        'signalDash': signalDash.name,
        ...zeroLine.inputs('zero')
      };

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'RVI', color: rviColor, width: rviWidth, dash: rviDash),
    LinePlot(
        name: 'Signal',
        color: signalColor,
        width: signalWidth,
        dash: signalDash),
  ];

  @override
  late final List<Level> levels = [zeroLine.at(0)];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [main, signal] = out;
    // The two bars in the middle count twice.
    double four(m.Values v, int i) =>
        (v(i) + 2 * v(i - 1) + 2 * v(i - 2) + v(i - 3)) / 6;
    final move =
        m.sums((i) => four((k) => bars.close(k) - bars.open(k), i), period, 3);
    final range =
        m.sums((i) => four((k) => bars.high(k) - bars.low(k), i), period, 3);
    m.eachWindow(main, fromIndex, n, period, 3, (i) {
      final top = move(i), all = range(i);
      return all == 0 ? 0 : top / all;
    });
    m.eachWindow(
        signal, fromIndex, n, 1, period + 5, (i) => four((k) => main[k], i));
  }
}

/// Moving average of oscillator (OsMA): the MACD line less its plain average,
/// as in MetaTrader. The columns of [Macd] use an exponential one.
final class Osma extends _Oscillator {
  Osma(
      {this.fast = 12,
      this.slow = 26,
      this.signal = 9,
      this.source = PriceSource.close,
      this.upColor = _up,
      this.downColor = _down}) {
    checkPeriod(fast, 'fast');
    checkPeriod(slow, 'slow');
    checkPeriod(signal, 'signal');
  }

  Osma.fromJson(Map<String, Object?> j)
      : this(
            fast: intOf(j, 'fast', 12),
            slow: intOf(j, 'slow', 26),
            signal: intOf(j, 'signal', 9),
            source: sourceOf(j),
            upColor: intOf(j, 'upColor', _up),
            downColor: intOf(j, 'downColor', _down));

  final int fast;
  final int slow;
  final int signal;
  final PriceSource source;
  final int upColor;
  final int downColor;

  @override
  String get type => 'osma';

  @override
  String get title => 'OsMA $fast $slow $signal';

  @override
  ValueFormat get format => ValueFormat.price;

  @override
  Map<String, Object> get inputs => {
        'fast': fast,
        'slow': slow,
        'signal': signal,
        'source': source.name,
        'upColor': upColor,
        'downColor': downColor,
      };

  @override
  late final List<PlotSpec> plots = [
    HistogramPlot(name: 'OsMA', up: upColor, down: downColor),
  ];

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [o, quick, calm] = out;
    double v(int i) => source.of(bars, i);
    m.ema(v, quick, fromIndex, n, fast);
    m.ema(v, calm, fromIndex, n, slow);
    double macd(int i) => quick[i] - calm[i];
    final first = math.max(fast, slow) - 1;
    final sum = m.sums(macd, signal, first);
    m.eachWindow(
        o, fromIndex, n, signal, first, (i) => macd(i) - sum(i) / signal);
  }
}
