import 'dart:math' as math;

import '../json.dart';

/// How a price axis maps and labels prices. Percent and indexed map like
/// linear; only their ticks and labels differ.
enum ScaleMode { linear, log, percent, indexed }

/// A pane's price axis settings. With [auto] false, [min] and [max] (prices)
/// are used as they are, and with [locked] only the user's unlocking or a new
/// range changes them, not a gesture or other bars. Immutable.
final class PriceScaleSettings {
  const PriceScaleSettings({
    this.mode = ScaleMode.linear,
    this.auto = true,
    this.inverted = false,
    this.min,
    this.max,
    this.locked = false,
  });

  /// Throws [FormatException] for anything that is not valid settings.
  factory PriceScaleSettings.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('scale must be a JSON object');
    }
    final auto = readField<bool>(json, 'auto');
    final s = PriceScaleSettings(
      mode: readEnum(json, 'mode', ScaleMode.values),
      auto: auto,
      inverted: readField<bool>(json, 'inverted'),
      min: readOptNum(json, 'min'),
      max: readOptNum(json, 'max'),
      locked:
          !auto && json['locked'] != null && readField<bool>(json, 'locked'),
    );
    final error = s.check();
    if (error != null) throw FormatException(error);
    return s;
  }

  final ScaleMode mode;
  final bool auto;
  final bool inverted;
  final double? min;
  final double? max;
  final bool locked;

  /// Why these settings cannot be used, or null.
  String? check() {
    if (auto) return null;
    final lo = min, hi = max;
    if (lo == null ||
        hi == null ||
        !lo.isFinite ||
        !hi.isFinite ||
        !(lo < hi)) {
      return 'a manual scale needs finite min < max';
    }
    return null;
  }

  PriceScaleSettings copyWith({ScaleMode? mode, bool? inverted}) =>
      PriceScaleSettings(
        mode: mode ?? this.mode,
        auto: auto,
        inverted: inverted ?? this.inverted,
        min: min,
        max: max,
        locked: locked,
      );

  /// Same mode and direction with a fixed range.
  PriceScaleSettings manual(double min, double max, {bool locked = false}) =>
      PriceScaleSettings(
          mode: mode,
          auto: false,
          inverted: inverted,
          min: min,
          max: max,
          locked: locked);

  /// Same mode and direction, autoscaled again.
  PriceScaleSettings get automatic =>
      PriceScaleSettings(mode: mode, inverted: inverted);

  Map<String, Object?> toJson() => {
        'mode': mode.name,
        'auto': auto,
        'inverted': inverted,
        if (min != null) 'min': min,
        if (max != null) 'max': max,
        if (locked) 'locked': true,
      };
}

/// Maps price to y (pixels, growing down) for one pane. Immutable.
///
/// [min] and [max] are prices. Log needs `min > 0` ([fit] and [of] fall back
/// to linear otherwise). [base] is what percent and indexed labels compare
/// with; when it is not > 0 they show plain prices.
final class PriceScale {
  const PriceScale({
    required this.top,
    required this.bottom,
    required this.min,
    required this.max,
    this.mode = ScaleMode.linear,
    this.inverted = false,
    this.base = double.nan,
  });

  /// Fits [low]..[high] between [top] and [bottom], with [margin] (a share of
  /// the range, in log space for log) above and below. A flat range gets
  /// +-1% of the price (+-1 at zero), so nothing divides by zero.
  factory PriceScale.fit({
    required double top,
    required double bottom,
    required double low,
    required double high,
    double margin = 0.1,
    ScaleMode mode = ScaleMode.linear,
    bool inverted = false,
    double base = double.nan,
  }) {
    final m = _usable(mode, low);
    if (m == ScaleMode.log) {
      final a = _log10(low), b = _log10(high);
      final pad = a == b ? _flatLogPad : (b - a) * margin;
      return PriceScale(
          top: top,
          bottom: bottom,
          min: _pow10(a - pad),
          max: _pow10(b + pad),
          mode: m,
          inverted: inverted,
          base: base);
    }
    final pad = high == low
        ? (low == 0 ? 1.0 : low.abs() * 0.01)
        : (high - low) * margin;
    return PriceScale(
        top: top,
        bottom: bottom,
        min: low - pad,
        max: high + pad,
        mode: m,
        inverted: inverted,
        base: base);
  }

  /// The scale [s] asks for: autoscaled to [low]..[high], or its manual range.
  /// [s] must pass [PriceScaleSettings.check].
  factory PriceScale.of(
    PriceScaleSettings s, {
    required double top,
    required double bottom,
    required double low,
    required double high,
    double base = double.nan,
  }) {
    if (s.auto) {
      return PriceScale.fit(
          top: top,
          bottom: bottom,
          low: low,
          high: high,
          mode: s.mode,
          inverted: s.inverted,
          base: base);
    }
    final lo = s.min!, hi = s.max!;
    return PriceScale(
        top: top,
        bottom: bottom,
        min: lo,
        max: hi,
        mode: _usable(s.mode, lo),
        inverted: s.inverted,
        base: base);
  }

  /// log10(1.01): the +-1% flat-range pad in log space.
  static const _flatLogPad = 0.0043213737826426;

  static ScaleMode _usable(ScaleMode m, double low) =>
      m == ScaleMode.log && !(low > 0) ? ScaleMode.linear : m;

  final double top;
  final double bottom;
  final double min;
  final double max;
  final ScaleMode mode;
  final bool inverted;
  final double base;

  double priceToY(double price) {
    final a = _v(min);
    final f = (_v(price) - a) / (_v(max) - a);
    return inverted ? top + f * (bottom - top) : bottom - f * (bottom - top);
  }

  double yToPrice(double y) {
    final f =
        inverted ? (y - top) / (bottom - top) : (bottom - y) / (bottom - top);
    final a = _v(min);
    return _inv(a + f * (_v(max) - a));
  }

  /// What the axis shows for [price]: the change from [base] in percent, the
  /// price indexed to 100 at [base], or the price itself.
  double display(double price) => switch (mode) {
        ScaleMode.percent when base > 0 => (price / base - 1) * 100,
        ScaleMode.indexed when base > 0 => price / base * 100,
        _ => price,
      };

  /// Inverse of [display].
  double fromDisplay(double v) => switch (mode) {
        ScaleMode.percent when base > 0 => (v / 100 + 1) * base,
        ScaleMode.indexed when base > 0 => v / 100 * base,
        _ => v,
      };

  /// The range after scaling its height by [factor] around its centre (in
  /// log space for log). Prices.
  ({double min, double max}) stretched(double factor) {
    final a = _v(min), b = _v(max);
    final c = (a + b) / 2, h = (b - a) / 2 * factor;
    return (min: _inv(c - h), max: _inv(c + h));
  }

  /// The range after everything moved down by [dy] pixels. Prices.
  ({double min, double max}) shifted(double dy) {
    final a = _v(min), b = _v(max);
    final by = (b - a) * dy / (bottom - top) * (inverted ? -1 : 1);
    return (min: _inv(a + by), max: _inv(b + by));
  }

  bool get _log => mode == ScaleMode.log;
  double _v(double p) => _log ? _log10(math.max(p, 1e-300)) : p;
  double _inv(double v) => _log ? _pow10(v) : v;
}

double _log10(double p) => math.log(p) / math.ln10;
double _pow10(double v) => math.pow(10, v).toDouble();
