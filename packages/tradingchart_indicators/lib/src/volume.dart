import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';

import 'base.dart';
import 'math.dart' as m;

const _color = 0xFF4C8DF6;

/// Opens in its own pane.
sealed class _VolumeStudy extends CatalogIndicator {
  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;
}

/// The running total of [step].
sealed class _Total extends _VolumeStudy {
  _Total(this.color, this.width, this.dash);

  final int color;
  final double width;
  final LineDash dash;

  @override
  Map<String, Object> get inputs =>
      {'color': color, 'width': width, 'dash': dash.name};

  @override
  late final List<PlotSpec> plots = [
    LinePlot(
        name: type == 'ad' ? 'A/D' : type.toUpperCase(),
        color: color,
        width: width,
        dash: dash),
  ];

  /// What bar [i] adds.
  double step(BarData bars, int i);

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final o = out[0];
    for (var i = fromIndex; i < bars.length; i++) {
      o[i] = (i == 0 ? 0 : o[i - 1]) + step(bars, i);
    }
  }
}

/// On balance volume: adds the volume of rising bars, takes off that of
/// falling ones.
final class Obv extends _Total {
  Obv({int color = _color, double width = 1.5, LineDash dash = LineDash.solid})
      : super(color, width, dash);
  Obv.fromJson(Map<String, Object?> j)
      : this(
            color: intOf(j, 'color', _color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  @override
  String get type => 'obv';

  @override
  double step(BarData bars, int i) =>
      i == 0 ? 0 : bars.volume(i) * bars.close(i).compareTo(bars.close(i - 1));
}

/// Price volume trend: adds volume times the change of the price.
final class Pvt extends _Total {
  Pvt({int color = _color, double width = 1.5, LineDash dash = LineDash.solid})
      : super(color, width, dash);
  Pvt.fromJson(Map<String, Object?> j)
      : this(
            color: intOf(j, 'color', _color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  @override
  String get type => 'pvt';

  @override
  double step(BarData bars, int i) {
    if (i == 0 || bars.close(i - 1) == 0) return 0;
    final before = bars.close(i - 1);
    return (bars.close(i) - before) / before * bars.volume(i);
  }
}

/// Accumulation/distribution: adds volume by where the close is in the bar.
final class AccumulationDistribution extends _Total {
  AccumulationDistribution(
      {int color = _color, double width = 1.5, LineDash dash = LineDash.solid})
      : super(color, width, dash);
  AccumulationDistribution.fromJson(Map<String, Object?> j)
      : this(
            color: intOf(j, 'color', _color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  @override
  String get type => 'ad';

  @override
  double step(BarData bars, int i) => _flow(bars, i);
}

/// All of the volume when bar [i] closes at its high, less all of it at its
/// low, nothing in the middle.
double _flow(BarData bars, int i) =>
    (2 * m.place(bars.close(i), bars.low(i), bars.high(i)) - 1) *
    bars.volume(i);

/// Money flow index: like the RSI, with volume.
final class Mfi extends _VolumeStudy {
  Mfi(this.period,
      {this.upper = 80,
      this.lower = 20,
      this.upperLine = levelLine,
      this.lowerLine = levelLine,
      this.color = _color,
      this.width = 1.5,
      this.dash = LineDash.solid}) {
    checkPeriod(period, 'period');
    finite(upper, 'upper');
    finite(lower, 'lower');
  }

  Mfi.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 14),
            upper: numOf(j, 'upper', 80),
            lower: numOf(j, 'lower', 20),
            upperLine: LineStyle.fromJson(j, 'upper'),
            lowerLine: LineStyle.fromJson(j, 'lower'),
            color: intOf(j, 'color', _color),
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
  String get type => 'mfi';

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
    LinePlot(name: 'MFI $period', color: color, width: width, dash: dash),
  ];

  @override
  late final List<Level> levels = [upperLine.at(upper), lowerLine.at(lower)];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    double price(int i) => PriceSource.hlc3.of(bars, i);
    double flow(int i, bool rising) {
      final change = price(i) - price(i - 1);
      return (rising ? change > 0 : change < 0) ? price(i) * bars.volume(i) : 0;
    }

    final rising = m.sums((i) => flow(i, true), period, 1);
    final falling = m.sums((i) => flow(i, false), period, 1);
    m.eachWindow(out[0], fromIndex, bars.length, period, 1, (i) {
      final up = rising(i), down = falling(i);
      if (down == 0) return 100;
      // Prices below zero can make the two cancel out.
      return up + down == 0 ? 50 : 100 * up / (up + down);
    });
  }
}

/// Chaikin money flow: whether volume comes with closes near the high (up to
/// 1) or near the low (down to -1).
final class ChaikinMoneyFlow extends _VolumeStudy {
  ChaikinMoneyFlow(this.period,
      {this.color = _color,
      this.width = 1.5,
      this.dash = LineDash.solid,
      this.zeroLine = levelLine}) {
    checkPeriod(period, 'period');
  }

  ChaikinMoneyFlow.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 20),
            color: intOf(j, 'color', _color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid),
            zeroLine: LineStyle.fromJson(j, 'zero'));

  final int period;
  final int color;
  final double width;
  final LineDash dash;
  final LineStyle zeroLine;

  @override
  String get type => 'cmf';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'color': color,
        'width': width,
        'dash': dash.name,
        ...zeroLine.inputs('zero')
      };

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'CMF $period', color: color, width: width, dash: dash),
  ];

  @override
  late final List<Level> levels = [zeroLine.at(0)];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final flow = m.sums((i) => _flow(bars, i), period);
    final volume = m.sums(bars.volume, period);
    m.eachWindow(out[0], fromIndex, bars.length, period, 0, (i) {
      final f = flow(i), all = volume(i);
      return all == 0 ? 0 : f / all;
    });
  }
}

/// Force index of Elder, as MetaTrader has it: the change of an average price
/// times the volume of the bar.
final class ForceIndex extends _VolumeStudy {
  ForceIndex(this.period,
      {this.source = PriceSource.close,
      this.color = _color,
      this.width = 1.5,
      this.dash = LineDash.solid,
      this.zeroLine = levelLine}) {
    checkPeriod(period, 'period');
  }

  ForceIndex.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 13),
            source: sourceOf(j),
            color: intOf(j, 'color', _color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid),
            zeroLine: LineStyle.fromJson(j, 'zero'));

  final int period;
  final PriceSource source;
  final int color;
  final double width;
  final LineDash dash;
  final LineStyle zeroLine;

  @override
  String get type => 'force';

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
  late final List<PlotSpec> plots = [
    LinePlot(name: 'Force $period', color: color, width: width, dash: dash),
  ];

  @override
  late final List<Level> levels = [zeroLine.at(0)];

  // An average moves by what comes in less what goes out.
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      m.eachWindow(
          out[0],
          fromIndex,
          bars.length,
          1,
          period,
          (i) =>
              (source.of(bars, i) - source.of(bars, i - period)) /
              period *
              bars.volume(i));
}

/// Chaikin oscillator: a quick less a slow average of [AccumulationDistribution].
final class ChaikinOscillator extends _VolumeStudy {
  ChaikinOscillator(
      {this.fast = 3,
      this.slow = 10,
      this.color = _color,
      this.width = 1.5,
      this.dash = LineDash.solid,
      this.zeroLine = levelLine}) {
    checkPeriod(fast, 'fast');
    checkPeriod(slow, 'slow');
  }

  ChaikinOscillator.fromJson(Map<String, Object?> j)
      : this(
            fast: intOf(j, 'fast', 3),
            slow: intOf(j, 'slow', 10),
            color: intOf(j, 'color', _color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid),
            zeroLine: LineStyle.fromJson(j, 'zero'));

  final int fast;
  final int slow;
  final int color;
  final double width;
  final LineDash dash;
  final LineStyle zeroLine;

  @override
  String get type => 'chaikin';

  @override
  Map<String, Object> get inputs => {
        'fast': fast,
        'slow': slow,
        'color': color,
        'width': width,
        'dash': dash.name,
        ...zeroLine.inputs('zero')
      };

  @override
  late final List<PlotSpec> plots = [
    LinePlot(
        name: 'Chaikin $fast $slow', color: color, width: width, dash: dash),
  ];

  @override
  late final List<Level> levels = [zeroLine.at(0)];

  @override
  int get hiddenCount => 3;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [o, total, quick, calm] = out;
    for (var i = fromIndex; i < n; i++) {
      total[i] = (i == 0 ? 0 : total[i - 1]) + _flow(bars, i);
    }
    m.ema((i) => total[i], quick, fromIndex, n, fast);
    m.ema((i) => total[i], calm, fromIndex, n, slow);
    for (var i = fromIndex; i < n; i++) {
      o[i] = quick[i] - calm[i];
    }
  }
}

/// Market facilitation index of Bill Williams: how far the price goes per
/// volume, in 0.00001. The colours tell whether it and the volume rose.
final class MarketFacilitation extends _VolumeStudy {
  MarketFacilitation(
      {this.greenColor = 0xFF1DB98A,
      this.fadeColor = 0xFFA1744F,
      this.fakeColor = _color,
      this.squatColor = 0xFFEC6FA9});

  MarketFacilitation.fromJson(Map<String, Object?> j)
      : this(
            greenColor: intOf(j, 'greenColor', 0xFF1DB98A),
            fadeColor: intOf(j, 'fadeColor', 0xFFA1744F),
            fakeColor: intOf(j, 'fakeColor', _color),
            squatColor: intOf(j, 'squatColor', 0xFFEC6FA9));

  /// Both rose.
  final int greenColor;

  /// Neither did.
  final int fadeColor;

  /// Only the index did.
  final int fakeColor;

  /// Only the volume did.
  final int squatColor;

  @override
  String get type => 'bwmfi';

  @override
  String get title => 'BW MFI';

  @override
  Map<String, Object> get inputs => {
        'greenColor': greenColor,
        'fadeColor': fadeColor,
        'fakeColor': fakeColor,
        'squatColor': squatColor,
      };

  @override
  late final List<PlotSpec> plots = [
    for (final (name, color) in [
      ('Green', greenColor),
      ('Fade', fadeColor),
      ('Fake', fakeColor),
      ('Squat', squatColor),
    ])
      HistogramPlot(name: name, up: color, down: color),
  ];

  static double _size(BarData b, int i) =>
      b.volume(i) == 0 ? 0 : (b.high(i) - b.low(i)) / b.volume(i) * 100000;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    for (var i = fromIndex; i < bars.length; i++) {
      final size = _size(bars, i);
      final more = i == 0 || size > _size(bars, i - 1);
      final busier = i == 0 || bars.volume(i) > bars.volume(i - 1);
      final at = more ? (busier ? 0 : 2) : (busier ? 3 : 1);
      for (var p = 0; p < 4; p++) {
        out[p][i] = p == at ? size : double.nan;
      }
    }
  }
}
