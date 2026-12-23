import 'dart:math' as math;
import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';

import 'base.dart';
import 'math.dart' as m;

const _up = 0xFF1DB98A, _down = 0xFFE5484D;
const _jaw = LineStyle(color: 0xFF4C8DF6);
const _teeth = LineStyle(color: _down);
const _lips = LineStyle(color: _up);

/// Three smoothed averages of the middle of the bars, each drawn some bars to
/// the right.
sealed class _Mouth extends CatalogIndicator {
  _Mouth(this.jawPeriod, this.jawShift, this.teethPeriod, this.teethShift,
      this.lipsPeriod, this.lipsShift) {
    for (final (v, name) in [
      (jawPeriod, 'jawPeriod'),
      (jawShift, 'jawShift'),
      (teethPeriod, 'teethPeriod'),
      (teethShift, 'teethShift'),
      (lipsPeriod, 'lipsPeriod'),
      (lipsShift, 'lipsShift'),
    ]) {
      checkPeriod(v, name);
    }
  }

  final int jawPeriod;
  final int jawShift;
  final int teethPeriod;
  final int teethShift;
  final int lipsPeriod;
  final int lipsShift;

  @override
  Map<String, Object> get inputs => {
        'jawPeriod': jawPeriod,
        'jawShift': jawShift,
        'teethPeriod': teethPeriod,
        'teethShift': teethShift,
        'lipsPeriod': lipsPeriod,
        'lipsShift': lipsShift,
      };

  void _averages(BarData bars, int from, Float64List jaw, Float64List teeth,
      Float64List lips) {
    for (final (o, period) in [
      (jaw, jawPeriod),
      (teeth, teethPeriod),
      (lips, lipsPeriod),
    ]) {
      m.rma((i) => PriceSource.hl2.of(bars, i), o, from, bars.length, period);
    }
  }
}

/// Alligator of Bill Williams: its lines lie together while the market sleeps
/// and open like a mouth in a trend.
final class Alligator extends _Mouth {
  Alligator(
      {int jawPeriod = 13,
      int jawShift = 8,
      int teethPeriod = 8,
      int teethShift = 5,
      int lipsPeriod = 5,
      int lipsShift = 3,
      this.jawLine = _jaw,
      this.teethLine = _teeth,
      this.lipsLine = _lips})
      : super(jawPeriod, jawShift, teethPeriod, teethShift, lipsPeriod,
            lipsShift);

  Alligator.fromJson(Map<String, Object?> j)
      : this(
            jawPeriod: intOf(j, 'jawPeriod', 13),
            jawShift: intOf(j, 'jawShift', 8),
            teethPeriod: intOf(j, 'teethPeriod', 8),
            teethShift: intOf(j, 'teethShift', 5),
            lipsPeriod: intOf(j, 'lipsPeriod', 5),
            lipsShift: intOf(j, 'lipsShift', 3),
            jawLine: LineStyle.fromJson(j, 'jaw', _jaw),
            teethLine: LineStyle.fromJson(j, 'teeth', _teeth),
            lipsLine: LineStyle.fromJson(j, 'lips', _lips));

  final LineStyle jawLine;
  final LineStyle teethLine;
  final LineStyle lipsLine;

  @override
  String get type => 'alligator';

  @override
  String get title => 'Alligator $jawPeriod $teethPeriod $lipsPeriod';

  @override
  Map<String, Object> get inputs => {
        ...super.inputs,
        ...jawLine.inputs('jaw'),
        ...teethLine.inputs('teeth'),
        ...lipsLine.inputs('lips'),
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    for (final (name, line, shift) in [
      ('Jaw', jawLine, jawShift),
      ('Teeth', teethLine, teethShift),
      ('Lips', lipsLine, lipsShift),
    ])
      LinePlot(
          name: name,
          color: line.color,
          width: line.width,
          dash: line.dash,
          shift: shift),
  ];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      _averages(bars, fromIndex, out[0], out[1], out[2]);
}

/// Gator oscillator: how far the [Alligator] opens its mouth, jaw to teeth
/// above zero and teeth to lips below. [upColor] while it opens further.
final class Gator extends _Mouth {
  Gator(
      {int jawPeriod = 13,
      int jawShift = 8,
      int teethPeriod = 8,
      int teethShift = 5,
      int lipsPeriod = 5,
      int lipsShift = 3,
      this.upColor = _up,
      this.downColor = _down})
      : super(jawPeriod, jawShift, teethPeriod, teethShift, lipsPeriod,
            lipsShift);

  Gator.fromJson(Map<String, Object?> j)
      : this(
            jawPeriod: intOf(j, 'jawPeriod', 13),
            jawShift: intOf(j, 'jawShift', 8),
            teethPeriod: intOf(j, 'teethPeriod', 8),
            teethShift: intOf(j, 'teethShift', 5),
            lipsPeriod: intOf(j, 'lipsPeriod', 5),
            lipsShift: intOf(j, 'lipsShift', 3),
            upColor: intOf(j, 'upColor', _up),
            downColor: intOf(j, 'downColor', _down));

  final int upColor;
  final int downColor;

  @override
  String get type => 'gator';

  @override
  String get title => 'Gator $jawPeriod $teethPeriod $lipsPeriod';

  @override
  Map<String, Object> get inputs =>
      {...super.inputs, 'upColor': upColor, 'downColor': downColor};

  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;

  @override
  ValueFormat get format => ValueFormat.price;

  // Each side ends where the line that is drawn less far to the right does.
  late final int _upper = math.min(jawShift, teethShift);
  late final int _lower = math.min(teethShift, lipsShift);

  @override
  late final List<PlotSpec> plots = [
    HistogramPlot(
        name: 'Upper',
        up: upColor,
        down: downColor,
        colorBy: HistogramColorBy.change,
        shift: _upper),
    // Below zero it opens when the value falls.
    HistogramPlot(
        name: 'Lower',
        up: downColor,
        down: upColor,
        colorBy: HistogramColorBy.change,
        shift: _lower),
  ];

  @override
  int get hiddenCount => 3;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final [upper, lower, jaw, teeth, lips] = out;
    _averages(bars, fromIndex, jaw, teeth, lips);
    double at(Float64List line, int i) => i < 0 ? double.nan : line[i];
    for (var i = fromIndex; i < bars.length; i++) {
      final a = i + _upper, b = i + _lower;
      upper[i] = (at(jaw, a - jawShift) - at(teeth, a - teethShift)).abs();
      lower[i] = -(at(teeth, b - teethShift) - at(lips, b - lipsShift)).abs();
    }
  }
}

/// Fractals of Bill Williams: a dot on a high with two lower highs on each side,
/// and on a low with two higher lows. Known two bars later.
final class Fractals extends CatalogIndicator {
  Fractals(
      {this.upColor = _up,
      this.upWidth = 5,
      this.downColor = _down,
      this.downWidth = 5});

  Fractals.fromJson(Map<String, Object?> j)
      : this(
            upColor: intOf(j, 'upColor', _up),
            upWidth: widthOf(j, 'upWidth', 5),
            downColor: intOf(j, 'downColor', _down),
            downWidth: widthOf(j, 'downWidth', 5));

  final int upColor;
  final double upWidth;
  final int downColor;
  final double downWidth;

  @override
  String get type => 'fractals';

  @override
  String get title => 'Fractals';

  @override
  Map<String, Object> get inputs => {
        'upColor': upColor,
        'upWidth': upWidth,
        'downColor': downColor,
        'downWidth': downWidth,
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [
    LinePlot(
        name: 'High', color: upColor, width: upWidth, dots: true, shift: -2),
    LinePlot(
        name: 'Low', color: downColor, width: downWidth, dots: true, shift: -2),
  ];

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    // Of two that are the same the last one counts.
    bool top(m.Values v, int i) =>
        v(i) > v(i + 1) &&
        v(i) > v(i + 2) &&
        v(i) >= v(i - 1) &&
        v(i) >= v(i - 2);
    for (var i = fromIndex; i < bars.length; i++) {
      final k = i - 2; // the plots are drawn there
      out[0][i] = k >= 2 && top(bars.high, k) ? bars.high(k) : double.nan;
      out[1][i] =
          k >= 2 && top((i) => -bars.low(i), k) ? bars.low(k) : double.nan;
    }
  }
}

/// Accelerator oscillator of Bill Williams: the awesome oscillator less its
/// average, which turns earlier.
final class AcceleratorOscillator extends CatalogIndicator {
  AcceleratorOscillator(
      {this.fast = 5,
      this.slow = 34,
      this.signal = 5,
      this.upColor = _up,
      this.downColor = _down}) {
    checkPeriod(fast, 'fast');
    checkPeriod(slow, 'slow');
    checkPeriod(signal, 'signal');
  }

  AcceleratorOscillator.fromJson(Map<String, Object?> j)
      : this(
            fast: intOf(j, 'fast', 5),
            slow: intOf(j, 'slow', 34),
            signal: intOf(j, 'signal', 5),
            upColor: intOf(j, 'upColor', _up),
            downColor: intOf(j, 'downColor', _down));

  final int fast;
  final int slow;
  final int signal;
  final int upColor;
  final int downColor;

  @override
  String get type => 'ac';

  @override
  String get title => 'AC $fast $slow $signal';

  @override
  Map<String, Object> get inputs => {
        'fast': fast,
        'slow': slow,
        'signal': signal,
        'upColor': upColor,
        'downColor': downColor,
      };

  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;

  @override
  ValueFormat get format => ValueFormat.price;

  @override
  late final List<PlotSpec> plots = [
    HistogramPlot(
        name: 'AC',
        up: upColor,
        down: downColor,
        colorBy: HistogramColorBy.change),
  ];

  @override
  int get hiddenCount => 1;

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    final n = bars.length, first = math.max(fast, slow) - 1;
    final [o, ao] = out;
    double v(int i) => PriceSource.hl2.of(bars, i);
    final short = m.sums(v, fast), long = m.sums(v, slow);
    m.eachWindow(ao, fromIndex, n, first + 1, 0,
        (i) => short(i) / fast - long(i) / slow);
    final sum = m.sums((i) => ao[i], signal, first);
    m.eachWindow(
        o, fromIndex, n, signal, first, (i) => ao[i] - sum(i) / signal);
  }
}
