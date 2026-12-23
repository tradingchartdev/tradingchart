import 'dart:math' as math;
import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';

import 'base.dart';
import 'math.dart' as m;

const _band = 0xFF4C8DF6, _middle = 0xFFF2A93B;
const _up = 0xFF1DB98A, _down = 0xFFE5484D;

/// [color] as a light shade behind the bars.
int _shade(int color) => argbWithAlpha(color, 0x1F);

/// An upper, a middle and a lower line with the space between them shaded.
sealed class _Channel extends CatalogIndicator {
  _Channel(int bandColor, int middleColor, LineStyle? upper, LineStyle? middle,
      LineStyle? lower, int? fill)
      : upperLine = upper ?? LineStyle(color: bandColor),
        middleLine = middle ?? LineStyle(color: middleColor),
        lowerLine = lower ?? LineStyle(color: bandColor),
        fillColor = fill ?? _shade(bandColor);

  final LineStyle upperLine;
  final LineStyle middleLine;
  final LineStyle lowerLine;
  final int fillColor;

  int get bandColor => upperLine.color;
  int get middleColor => middleLine.color;

  /// How it looks, for [inputs].
  Map<String, Object> get _looks => {
        ...upperLine.inputs('upper'),
        ...middleLine.inputs('middle'),
        ...lowerLine.inputs('lower'),
        'fillColor': fillColor,
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    upperLine.plot('Upper'),
    middleLine.plot('Middle'),
    lowerLine.plot('Lower'),
  ];

  @override
  late final List<PlotFill> fills = [PlotFill.plots(0, 2, color: fillColor)];
}

/// The line [name] of a channel. Charts saved before each had its own have one
/// colour for both bands.
LineStyle _channelLine(Map<String, Object?> j, String name) =>
    LineStyle.fromJson(
        j, name, LineStyle.fromJson(j, 'band', const LineStyle(color: _band)));

/// Bollinger bands: an average with lines [multiplier] standard deviations
/// above and below.
final class Bollinger extends _Channel {
  Bollinger(this.period,
      {this.multiplier = 2,
      this.source = PriceSource.close,
      int bandColor = _band,
      int middleColor = _middle,
      LineStyle? upperLine,
      LineStyle? middleLine,
      LineStyle? lowerLine,
      int? fillColor})
      : super(bandColor, middleColor, upperLine, middleLine, lowerLine,
            fillColor) {
    checkPeriod(period, 'period');
    positive(multiplier, 'multiplier');
  }

  Bollinger.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 20),
            multiplier: numOf(j, 'multiplier', 2),
            source: sourceOf(j),
            bandColor: intOf(j, 'bandColor', _band),
            upperLine: _channelLine(j, 'upper'),
            middleLine: LineStyle.fromJson(
                j, 'middle', const LineStyle(color: _middle)),
            lowerLine: _channelLine(j, 'lower'),
            fillColor:
                j.containsKey('fillColor') ? intOf(j, 'fillColor', 0) : null);

  final int period;
  final double multiplier;
  final PriceSource source;

  @override
  String get type => 'boll';

  @override
  String get title => 'BB $period ${idText(multiplier)}';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'multiplier': multiplier,
        'source': source.name,
        ..._looks,
      };

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    double v(int i) => source.of(bars, i);
    final [up, mid, down] = out;
    m.average(v, mid, fromIndex, bars.length, period);
    final deviation = m.deviation(v, fromIndex, bars.length, period);
    for (var i = fromIndex; i < bars.length; i++) {
      final d = mid[i].isNaN ? double.nan : multiplier * deviation(i, mid[i]);
      up[i] = mid[i] + d;
      down[i] = mid[i] - d;
    }
  }
}

/// Keltner channels: an exponential average with lines [multiplier] average
/// true ranges above and below.
final class Keltner extends _Channel {
  Keltner(this.period,
      {this.multiplier = 2,
      this.atrPeriod = 10,
      this.source = PriceSource.close,
      int bandColor = _band,
      int middleColor = _middle,
      LineStyle? upperLine,
      LineStyle? middleLine,
      LineStyle? lowerLine,
      int? fillColor})
      : super(bandColor, middleColor, upperLine, middleLine, lowerLine,
            fillColor) {
    checkPeriod(period, 'period');
    checkPeriod(atrPeriod, 'atrPeriod');
    positive(multiplier, 'multiplier');
  }

  Keltner.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 20),
            multiplier: numOf(j, 'multiplier', 2),
            atrPeriod: intOf(j, 'atrPeriod', 10),
            source: sourceOf(j),
            bandColor: intOf(j, 'bandColor', _band),
            upperLine: _channelLine(j, 'upper'),
            middleLine: LineStyle.fromJson(
                j, 'middle', const LineStyle(color: _middle)),
            lowerLine: _channelLine(j, 'lower'),
            fillColor:
                j.containsKey('fillColor') ? intOf(j, 'fillColor', 0) : null);

  final int period;
  final double multiplier;
  final int atrPeriod;
  final PriceSource source;

  @override
  String get type => 'keltner';

  @override
  String get title => 'KC $period ${idText(multiplier)}';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'multiplier': multiplier,
        'atrPeriod': atrPeriod,
        'source': source.name,
        ..._looks,
      };

  @override
  int get hiddenCount => 2;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [up, mid, down, average, atr] = out;
    m.ema((i) => source.of(bars, i), average, fromIndex, n, period);
    m.rma((i) => m.trueRange(bars, i), atr, fromIndex, n, atrPeriod);
    for (var i = fromIndex; i < n; i++) {
      up[i] = average[i] + multiplier * atr[i];
      down[i] = average[i] - multiplier * atr[i];
      mid[i] = atr[i].isNaN ? double.nan : average[i];
    }
  }
}

/// Donchian channels: the highest high, the lowest low and their middle.
final class Donchian extends _Channel {
  Donchian(this.period,
      {int bandColor = _band,
      int middleColor = _middle,
      LineStyle? upperLine,
      LineStyle? middleLine,
      LineStyle? lowerLine,
      int? fillColor})
      : super(bandColor, middleColor, upperLine, middleLine, lowerLine,
            fillColor) {
    checkPeriod(period, 'period');
  }

  Donchian.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 20),
            bandColor: intOf(j, 'bandColor', _band),
            upperLine: _channelLine(j, 'upper'),
            middleLine: LineStyle.fromJson(
                j, 'middle', const LineStyle(color: _middle)),
            lowerLine: _channelLine(j, 'lower'),
            fillColor:
                j.containsKey('fillColor') ? intOf(j, 'fillColor', 0) : null);

  final int period;

  @override
  String get type => 'donchian';

  @override
  String get title => 'DC $period';

  @override
  Map<String, Object> get inputs => {
        'period': period,
        ..._looks,
      };

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [up, mid, down] = out;
    m.extreme(bars.high, up, fromIndex, n, period, 1);
    m.extreme(bars.low, down, fromIndex, n, period, -1);
    for (var i = fromIndex; i < n; i++) {
      mid[i] = (up[i] + down[i]) / 2;
    }
  }
}

/// Parabolic SAR: dots under a rising market and above a falling one.
final class ParabolicSar extends CatalogIndicator {
  ParabolicSar(
      {this.start = 0.02,
      this.step = 0.02,
      this.max = 0.2,
      this.color = _band,
      this.width = 3}) {
    positive(start, 'start');
    positive(step, 'step');
    positive(max, 'max');
  }

  ParabolicSar.fromJson(Map<String, Object?> j)
      : this(
            start: numOf(j, 'start', 0.02),
            step: numOf(j, 'step', 0.02),
            max: numOf(j, 'max', 0.2),
            color: intOf(j, 'color', _band),
            width: widthOf(j, 'width', 3));

  final double start;
  final double step;
  final double max;
  final int color;
  final double width;

  @override
  String get type => 'sar';

  @override
  String get title => 'SAR';

  @override
  Map<String, Object> get inputs => {
        'start': start,
        'step': step,
        'max': max,
        'color': color,
        'width': width
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'SAR', color: color, width: width, dots: true),
  ];

  @override
  int get hiddenCount => 3;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final [sar, extremes, speeds, trend] = out;
    for (var i = fromIndex; i < bars.length; i++) {
      if (i == 0) {
        sar[0] = extremes[0] = speeds[0] = trend[0] = double.nan;
        continue;
      }
      final high = bars.high(i), low = bars.low(i);
      final begins = i == 1;
      var up = begins ? bars.close(1) > bars.close(0) : trend[i - 1] > 0;
      var s = begins ? (up ? bars.low(0) : bars.high(0)) : sar[i - 1];
      var extreme = begins ? (up ? high : low) : extremes[i - 1];
      var speed = begins ? start : speeds[i - 1];
      s += speed * (extreme - s);
      if (up ? s > low : s < high) {
        s = up ? math.max(high, extreme) : math.min(low, extreme);
        up = !up;
        extreme = up ? high : low;
        speed = start;
      } else if (!begins && (up ? high > extreme : low < extreme)) {
        extreme = up ? high : low;
        speed = math.min(speed + step, max);
      }
      for (var j = i - 1; j >= math.max(0, i - 2); j--) {
        s = up ? math.min(s, bars.low(j)) : math.max(s, bars.high(j));
      }
      sar[i] = s;
      extremes[i] = extreme;
      speeds[i] = speed;
      trend[i] = up ? 1 : -1;
    }
  }
}

/// Supertrend: a line under the bars in an up-trend, above them in a
/// down-trend, [multiplier] average true ranges away.
final class Supertrend extends CatalogIndicator {
  Supertrend(this.period,
      {this.multiplier = 3,
      this.upColor = _up,
      this.upWidth = 2,
      this.upDash = LineDash.solid,
      this.downColor = _down,
      this.downWidth = 2,
      this.downDash = LineDash.solid}) {
    checkPeriod(period, 'atrPeriod');
    positive(multiplier, 'multiplier');
  }

  Supertrend.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'atrPeriod', 10),
            multiplier: numOf(j, 'multiplier', 3),
            upColor: intOf(j, 'upColor', _up),
            upWidth: widthOf(j, 'upWidth', 2),
            upDash: enumOf(j, 'upDash', LineDash.values, LineDash.solid),
            downColor: intOf(j, 'downColor', _down),
            downWidth: widthOf(j, 'downWidth', 2),
            downDash: enumOf(j, 'downDash', LineDash.values, LineDash.solid));

  final int period;
  final double multiplier;
  final int upColor;
  final double upWidth;
  final LineDash upDash;
  final int downColor;
  final double downWidth;
  final LineDash downDash;

  @override
  String get type => 'supertrend';

  @override
  String get title => 'Supertrend $period ${idText(multiplier)}';

  @override
  Map<String, Object> get inputs => {
        'atrPeriod': period,
        'multiplier': multiplier,
        'upColor': upColor,
        'upWidth': upWidth,
        'upDash': upDash.name,
        'downColor': downColor,
        'downWidth': downWidth,
        'downDash': downDash.name,
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'Up', color: upColor, width: upWidth, dash: upDash),
    LinePlot(name: 'Down', color: downColor, width: downWidth, dash: downDash),
  ];

  @override
  int get hiddenCount => 3;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final [up, down, atr, upper, lower] = out;
    m.rma((i) => m.trueRange(bars, i), atr, fromIndex, bars.length, period);
    for (var i = fromIndex; i < bars.length; i++) {
      final mid = (bars.high(i) + bars.low(i)) / 2;
      var hi = mid + multiplier * atr[i], lo = mid - multiplier * atr[i];
      final goesOn = i > 0 && upper[i - 1].isFinite;
      if (goesOn) {
        // A band only moves towards the price, until a close crosses it.
        final before = bars.close(i - 1);
        if (hi >= upper[i - 1] && before <= upper[i - 1]) hi = upper[i - 1];
        if (lo <= lower[i - 1] && before >= lower[i - 1]) lo = lower[i - 1];
      }
      final wasUp = goesOn && up[i - 1].isFinite;
      final isUp = goesOn && (wasUp ? bars.close(i) >= lo : bars.close(i) > hi);
      upper[i] = hi;
      lower[i] = lo;
      up[i] = isUp ? lo : double.nan;
      down[i] = isUp ? double.nan : hi;
    }
  }
}

/// Ichimoku cloud. The two spans are drawn [displacement] bars ahead and the
/// closes as many back, counting the current bar as the first.
final class Ichimoku extends CatalogIndicator {
  Ichimoku(
      {this.conversionPeriod = 9,
      this.basePeriod = 26,
      this.spanPeriod = 52,
      this.displacement = 26,
      this.conversionColor = _band,
      this.conversionWidth = 1.5,
      this.conversionDash = LineDash.solid,
      this.baseColor = _middle,
      this.baseWidth = 1.5,
      this.baseDash = LineDash.solid,
      this.laggingColor = 0xFFB07CF0,
      this.laggingWidth = 1,
      this.laggingDash = LineDash.solid,
      this.upColor = _up,
      this.upWidth = 1,
      this.upDash = LineDash.solid,
      this.downColor = _down,
      this.downWidth = 1,
      this.downDash = LineDash.solid,
      int? cloudUpColor,
      int? cloudDownColor})
      : cloudUpColor = cloudUpColor ?? _shade(upColor),
        cloudDownColor = cloudDownColor ?? _shade(downColor) {
    checkPeriod(conversionPeriod, 'conversionPeriod');
    checkPeriod(basePeriod, 'basePeriod');
    checkPeriod(spanPeriod, 'spanPeriod');
    checkPeriod(displacement, 'displacement');
  }

  Ichimoku.fromJson(Map<String, Object?> j)
      : this(
            conversionPeriod: intOf(j, 'conversionPeriod', 9),
            basePeriod: intOf(j, 'basePeriod', 26),
            spanPeriod: intOf(j, 'spanPeriod', 52),
            displacement: intOf(j, 'displacement', 26),
            conversionColor: intOf(j, 'conversionColor', _band),
            conversionWidth: widthOf(j, 'conversionWidth', 1.5),
            conversionDash:
                enumOf(j, 'conversionDash', LineDash.values, LineDash.solid),
            baseColor: intOf(j, 'baseColor', _middle),
            baseWidth: widthOf(j, 'baseWidth', 1.5),
            baseDash: enumOf(j, 'baseDash', LineDash.values, LineDash.solid),
            laggingColor: intOf(j, 'laggingColor', 0xFFB07CF0),
            laggingWidth: widthOf(j, 'laggingWidth', 1),
            laggingDash:
                enumOf(j, 'laggingDash', LineDash.values, LineDash.solid),
            upColor: intOf(j, 'upColor', _up),
            upWidth: widthOf(j, 'upWidth', 1),
            upDash: enumOf(j, 'upDash', LineDash.values, LineDash.solid),
            downColor: intOf(j, 'downColor', _down),
            downWidth: widthOf(j, 'downWidth', 1),
            downDash: enumOf(j, 'downDash', LineDash.values, LineDash.solid),
            cloudUpColor: j.containsKey('cloudUpColor')
                ? intOf(j, 'cloudUpColor', 0)
                : null,
            cloudDownColor: j.containsKey('cloudDownColor')
                ? intOf(j, 'cloudDownColor', 0)
                : null);

  final int conversionPeriod;
  final int basePeriod;
  final int spanPeriod;
  final int displacement;
  final int conversionColor;
  final double conversionWidth;
  final LineDash conversionDash;
  final int baseColor;
  final double baseWidth;
  final LineDash baseDash;
  final int laggingColor;
  final double laggingWidth;
  final LineDash laggingDash;
  final int upColor;
  final double upWidth;
  final LineDash upDash;
  final int downColor;
  final double downWidth;
  final LineDash downDash;

  /// Between the spans, where A is above B and where it is below.
  final int cloudUpColor;
  final int cloudDownColor;

  @override
  String get type => 'ichimoku';

  @override
  String get title => 'Ichimoku $conversionPeriod $basePeriod $spanPeriod';

  @override
  Map<String, Object> get inputs => {
        'conversionPeriod': conversionPeriod,
        'basePeriod': basePeriod,
        'spanPeriod': spanPeriod,
        'displacement': displacement,
        'conversionColor': conversionColor,
        'conversionWidth': conversionWidth,
        'conversionDash': conversionDash.name,
        'baseColor': baseColor,
        'baseWidth': baseWidth,
        'baseDash': baseDash.name,
        'laggingColor': laggingColor,
        'laggingWidth': laggingWidth,
        'laggingDash': laggingDash.name,
        'upColor': upColor,
        'upWidth': upWidth,
        'upDash': upDash.name,
        'downColor': downColor,
        'downWidth': downWidth,
        'downDash': downDash.name,
        'cloudUpColor': cloudUpColor,
        'cloudDownColor': cloudDownColor,
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(
        name: 'Conversion',
        color: conversionColor,
        width: conversionWidth,
        dash: conversionDash),
    LinePlot(name: 'Base', color: baseColor, width: baseWidth, dash: baseDash),
    LinePlot(
        name: 'Span A',
        color: upColor,
        width: upWidth,
        dash: upDash,
        shift: displacement - 1),
    LinePlot(
        name: 'Span B',
        color: downColor,
        width: downWidth,
        dash: downDash,
        shift: displacement - 1),
    LinePlot(
        name: 'Lagging',
        color: laggingColor,
        width: laggingWidth,
        dash: laggingDash,
        shift: 1 - displacement),
  ];

  @override
  late final List<PlotFill> fills = [
    PlotFill.plots(2, 3, color: cloudUpColor, colorBelow: cloudDownColor),
  ];

  @override
  int get hiddenCount => 6;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [conversion, base, spanA, spanB, lagging, ...hidden] = out;
    for (final (k, (line, period)) in [
      (conversion, conversionPeriod),
      (base, basePeriod),
      (spanB, spanPeriod),
    ].indexed) {
      final high = hidden[2 * k], low = hidden[2 * k + 1];
      m.extreme(bars.high, high, fromIndex, n, period, 1);
      m.extreme(bars.low, low, fromIndex, n, period, -1);
      for (var i = fromIndex; i < n; i++) {
        line[i] = (high[i] + low[i]) / 2;
      }
    }
    for (var i = fromIndex; i < n; i++) {
      spanA[i] = (conversion[i] + base[i]) / 2;
      lagging[i] = bars.close(i);
    }
  }
}

/// When a [Vwap] starts again.
enum VwapAnchor { day, week, month }

/// Volume weighted average price since the start of the day, week (Monday) or
/// month: midnight UTC, moved [hourOffset] hours. With 2, days start at 22:00
/// UTC. No value while there is no volume.
final class Vwap extends CatalogIndicator {
  Vwap(
      {this.anchor = VwapAnchor.day,
      this.hourOffset = 0,
      this.source = PriceSource.hlc3,
      this.color = _middle,
      this.width = 1.5,
      this.dash = LineDash.solid}) {
    if (hourOffset < -12 || hourOffset > 14) {
      throw ArgumentError.value(hourOffset, 'hourOffset', 'must be -12 to 14');
    }
  }

  Vwap.fromJson(Map<String, Object?> j)
      : this(
            anchor: enumOf(j, 'anchor', VwapAnchor.values, VwapAnchor.day),
            hourOffset: intOf(j, 'hourOffset', 0),
            source: sourceOf(j, PriceSource.hlc3),
            color: intOf(j, 'color', _middle),
            width: widthOf(j, 'width', 1.5),
            dash: enumOf(j, 'dash', LineDash.values, LineDash.solid));

  final VwapAnchor anchor;
  final int hourOffset;
  final PriceSource source;
  final int color;
  final double width;
  final LineDash dash;

  @override
  String get type => 'vwap';

  @override
  Map<String, Object> get inputs => {
        'anchor': anchor.name,
        'hourOffset': hourOffset,
        'source': source.name,
        'color': color,
        'width': width,
        'dash': dash.name,
      };

  @override
  Map<String, List<String>> get choices => {
        'anchor': [for (final a in VwapAnchor.values) a.name],
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: 'VWAP', color: color, width: width, dash: dash)
  ];

  @override
  int get hiddenCount => 2;

  /// The number of the day, week or month [time] is in.
  int _span(double time) {
    final t = time.toInt() + hourOffset * Duration.millisecondsPerHour;
    final day = (t / Duration.millisecondsPerDay).floor();
    return switch (anchor) {
      VwapAnchor.day => day,
      // Day 0, 1970-01-01, was a Thursday.
      VwapAnchor.week => ((day + 3) / 7).floor(),
      VwapAnchor.month => _month(t),
    };
  }

  static int _month(int t) {
    final d = DateTime.fromMillisecondsSinceEpoch(t, isUtc: true);
    return d.year * 12 + d.month;
  }

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final [o, money, volume] = out;
    var before = fromIndex > 0 ? _span(bars.time(fromIndex - 1)) : null;
    for (var i = fromIndex; i < bars.length; i++) {
      final span = _span(bars.time(i));
      final goesOn = span == before;
      final v = bars.volume(i);
      money[i] = (goesOn ? money[i - 1] : 0) + source.of(bars, i) * v;
      volume[i] = (goesOn ? volume[i - 1] : 0) + v;
      o[i] = volume[i] > 0 ? money[i] / volume[i] : double.nan;
      before = span;
    }
  }
}

/// Average directional index with +DI and -DI: how strong a trend is, and
/// which side leads.
final class Adx extends CatalogIndicator {
  Adx(
      {this.diPeriod = 14,
      this.adxPeriod = 14,
      this.plusColor = _up,
      this.plusWidth = 1.5,
      this.plusDash = LineDash.solid,
      this.minusColor = _down,
      this.minusWidth = 1.5,
      this.minusDash = LineDash.solid,
      this.adxColor = _middle,
      this.adxWidth = 1.5,
      this.adxDash = LineDash.solid}) {
    checkPeriod(diPeriod, 'diPeriod');
    checkPeriod(adxPeriod, 'adxPeriod');
  }

  Adx.fromJson(Map<String, Object?> j)
      : this(
            diPeriod: intOf(j, 'diPeriod', 14),
            adxPeriod: intOf(j, 'adxPeriod', 14),
            plusColor: intOf(j, 'plusColor', _up),
            plusWidth: widthOf(j, 'plusWidth', 1.5),
            plusDash: enumOf(j, 'plusDash', LineDash.values, LineDash.solid),
            minusColor: intOf(j, 'minusColor', _down),
            minusWidth: widthOf(j, 'minusWidth', 1.5),
            minusDash: enumOf(j, 'minusDash', LineDash.values, LineDash.solid),
            adxColor: intOf(j, 'adxColor', _middle),
            adxWidth: widthOf(j, 'adxWidth', 1.5),
            adxDash: enumOf(j, 'adxDash', LineDash.values, LineDash.solid));

  final int diPeriod;
  final int adxPeriod;
  final int plusColor;
  final double plusWidth;
  final LineDash plusDash;
  final int minusColor;
  final double minusWidth;
  final LineDash minusDash;
  final int adxColor;
  final double adxWidth;
  final LineDash adxDash;

  @override
  String get type => 'adx';

  @override
  String get title => 'ADX $diPeriod $adxPeriod';

  @override
  Map<String, Object> get inputs => {
        'diPeriod': diPeriod,
        'adxPeriod': adxPeriod,
        'plusColor': plusColor,
        'plusWidth': plusWidth,
        'plusDash': plusDash.name,
        'minusColor': minusColor,
        'minusWidth': minusWidth,
        'minusDash': minusDash.name,
        'adxColor': adxColor,
        'adxWidth': adxWidth,
        'adxDash': adxDash.name,
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(name: '+DI', color: plusColor, width: plusWidth, dash: plusDash),
    LinePlot(
        name: '-DI', color: minusColor, width: minusWidth, dash: minusDash),
    LinePlot(name: 'ADX', color: adxColor, width: adxWidth, dash: adxDash),
  ];

  @override
  int get hiddenCount => 3;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length;
    final [plus, minus, adx, up, down, range] = out;
    double rise(int i) => bars.high(i) - bars.high(i - 1);
    double fall(int i) => bars.low(i - 1) - bars.low(i);
    // The first bar has no bar before it, so everything starts at bar 1.
    m.rma((i) => rise(i) > fall(i) && rise(i) > 0 ? rise(i) : 0, up, fromIndex,
        n, diPeriod, 1);
    m.rma((i) => fall(i) > rise(i) && fall(i) > 0 ? fall(i) : 0, down,
        fromIndex, n, diPeriod, 1);
    m.rma((i) => m.trueRange(bars, i), range, fromIndex, n, diPeriod, 1);
    for (var i = fromIndex; i < n; i++) {
      plus[i] = range[i] == 0 ? 0 : 100 * up[i] / range[i];
      minus[i] = range[i] == 0 ? 0 : 100 * down[i] / range[i];
    }
    m.rma((i) {
      final sum = plus[i] + minus[i];
      return sum == 0 ? 0 : 100 * (plus[i] - minus[i]).abs() / sum;
    }, adx, fromIndex, n, adxPeriod, diPeriod);
  }
}

/// How [Envelopes] average prices. Smoothed is the average of Wilder.
enum AverageKind { simple, exponential, smoothed, weighted }

/// Envelopes: an average with lines [percent] of it above and below.
final class Envelopes extends _Channel {
  Envelopes(this.period,
      {this.percent = 0.1,
      this.average = AverageKind.simple,
      this.source = PriceSource.close,
      int bandColor = _band,
      int middleColor = _middle,
      LineStyle? upperLine,
      LineStyle? middleLine,
      LineStyle? lowerLine,
      int? fillColor})
      : super(bandColor, middleColor, upperLine, middleLine, lowerLine,
            fillColor) {
    checkPeriod(period, 'period');
    positive(percent, 'percent');
  }

  Envelopes.fromJson(Map<String, Object?> j)
      : this(intOf(j, 'period', 14),
            percent: numOf(j, 'percent', 0.1),
            average:
                enumOf(j, 'average', AverageKind.values, AverageKind.simple),
            source: sourceOf(j),
            bandColor: intOf(j, 'bandColor', _band),
            upperLine: _channelLine(j, 'upper'),
            middleLine: LineStyle.fromJson(
                j, 'middle', const LineStyle(color: _middle)),
            lowerLine: _channelLine(j, 'lower'),
            fillColor:
                j.containsKey('fillColor') ? intOf(j, 'fillColor', 0) : null);

  final int period;
  final double percent;
  final AverageKind average;
  final PriceSource source;

  @override
  String get type => 'envelopes';

  @override
  String get title => 'Envelopes $period ${idText(percent)}%';

  @override
  Map<String, List<String>> get choices => {
        'average': [for (final a in AverageKind.values) a.name],
      };

  @override
  Map<String, Object> get inputs => {
        'period': period,
        'percent': percent,
        'average': average.name,
        'source': source.name,
        ..._looks,
      };

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final [up, mid, down] = out;
    (switch (average) {
      AverageKind.simple => m.average,
      AverageKind.exponential => m.ema,
      AverageKind.smoothed => m.rma,
      AverageKind.weighted => m.weighted,
    })((i) => source.of(bars, i), mid, fromIndex, bars.length, period);
    for (var i = fromIndex; i < bars.length; i++) {
      up[i] = mid[i] * (1 + percent / 100);
      down[i] = mid[i] * (1 - percent / 100);
    }
  }
}
