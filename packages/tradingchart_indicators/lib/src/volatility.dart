import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';

import 'base.dart';
import 'math.dart' as m;

const _color = 0xFF4C8DF6;

/// Average true range: how far the price moves in a bar, on average.
final class Atr extends CatalogIndicator {
  Atr(this.period,
      {this.color = _color, this.width = 1.5, this.dash = LineDash.solid}) {
    checkPeriod(period, 'period');
  }

  Atr.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 14),
            color: intOf(j, 'color', _color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  final int period;
  final int color;
  final double width;
  final LineDash dash;

  @override
  String get type => 'atr';

  @override
  Map<String, Object> get inputs =>
      {'period': period, 'color': color, 'width': width, 'dash': dash.name};

  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;

  @override
  ValueFormat get format => ValueFormat.price;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'ATR $period', color: color, width: width, dash: dash),
  ];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) => m.rma(
      (i) => m.trueRange(bars, i), out[0], fromIndex, bars.length, period);
}

/// One line worked out from the Bollinger bands.
sealed class _FromBands extends CatalogIndicator {
  _FromBands(this.period, this.multiplier, this.source, this.color, this.width,
      this.dash) {
    checkPeriod(period, 'period');
    positive(multiplier, 'multiplier');
  }

  final int period;
  final double multiplier;
  final PriceSource source;
  final int color;
  final double width;
  final LineDash dash;

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'multiplier': multiplier,
        'source': source.name,
        'color': color,
        'width': width,
        'dash': dash.name,
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;

  /// The value for a price, the middle of the bands and the distance from
  /// there to each band.
  double _value(double price, double middle, double distance);

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    double v(int i) => source.of(bars, i);
    final sum = m.sums(v, period);
    final deviation = m.deviation(v, fromIndex, bars.length, period);
    m.eachWindow(out[0], fromIndex, bars.length, period, 0, (i) {
      final mean = sum(i) / period;
      return _value(v(i), mean, multiplier * deviation(i, mean));
    });
  }
}

/// Bollinger %B: 1 on the upper band, 0 on the lower.
final class BollingerPercentB extends _FromBands {
  BollingerPercentB(int period,
      {double multiplier = 2,
      PriceSource source = PriceSource.close,
      int color = _color,
      double width = 1.5,
      LineDash dash = LineDash.solid,
      this.upperLine = levelLine,
      this.lowerLine = levelLine})
      : super(period, multiplier, source, color, width, dash);

  BollingerPercentB.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 20),
            multiplier: numOf(j, 'multiplier', 2),
            source: sourceOf(j),
            color: intOf(j, 'color', _color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid),
            upperLine: LineStyle.fromJson(j, 'upper'),
            lowerLine: LineStyle.fromJson(j, 'lower'));

  final LineStyle upperLine;
  final LineStyle lowerLine;

  @override
  Map<String, Object> get inputs => {
        ...super.inputs,
        ...upperLine.inputs('upper'),
        ...lowerLine.inputs('lower')
      };

  @override
  String get type => 'bollb';

  @override
  late final List<PlotSpec> plots = [
    LinePlot(
        name: 'BB %B $period ${idText(multiplier)}',
        color: color,
        width: width,
        dash: dash),
  ];

  @override
  late final List<Level> levels = [upperLine.at(1), lowerLine.at(0)];

  @override
  double _value(double price, double middle, double distance) =>
      m.negligible(distance, middle)
          ? 0.5
          : (price - middle + distance) / (2 * distance);
}

/// Bollinger band width in percent of the middle band.
final class BollingerWidth extends _FromBands {
  BollingerWidth(int period,
      {double multiplier = 2,
      PriceSource source = PriceSource.close,
      int color = _color,
      double width = 1.5,
      LineDash dash = LineDash.solid})
      : super(period, multiplier, source, color, width, dash);

  BollingerWidth.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 20),
            multiplier: numOf(j, 'multiplier', 2),
            source: sourceOf(j),
            color: intOf(j, 'color', _color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  @override
  String get type => 'bollw';

  @override
  ValueFormat get format => ValueFormat.fine;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(
        name: 'BB width $period ${idText(multiplier)}',
        color: color,
        width: width,
        dash: dash),
  ];

  @override
  double _value(double price, double middle, double distance) =>
      middle == 0 ? 0 : 2 * distance / middle * 100;
}

/// Standard deviation: how far prices are from their average.
final class StandardDeviation extends CatalogIndicator {
  StandardDeviation(this.period,
      {this.source = PriceSource.close,
      this.color = _color,
      this.width = 1.5,
      this.dash = LineDash.solid}) {
    checkPeriod(period, 'period');
  }

  StandardDeviation.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 20),
            source: sourceOf(j),
            color: intOf(j, 'color', _color),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  final int period;
  final PriceSource source;
  final int color;
  final double width;
  final LineDash dash;

  @override
  String get type => 'stddev';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'source': source.name,
        'color': color,
        'width': width,
        'dash': dash.name
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;

  @override
  ValueFormat get format => ValueFormat.price;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'StdDev $period', color: color, width: width, dash: dash),
  ];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    double v(int i) => source.of(bars, i);
    final sum = m.sums(v, period);
    final deviation = m.deviation(v, fromIndex, bars.length, period);
    m.eachWindow(out[0], fromIndex, bars.length, period, 0,
        (i) => deviation(i, sum(i) / period));
  }
}
