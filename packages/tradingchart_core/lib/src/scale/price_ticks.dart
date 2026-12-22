import 'dart:math' as math;

import 'price_scale.dart';

/// "Nice" price levels (steps of 1, 2 or 5 times a power of ten) inside
/// [min]..[max], about [maxCount] of them.
List<double> priceTicks(double min, double max, int maxCount) {
  if (!min.isFinite || !max.isFinite || !(max > min) || maxCount < 1) {
    return const [];
  }
  final raw = (max - min) / maxCount;
  final magnitude =
      math.pow(10.0, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = const [1.0, 2.0, 5.0, 10.0]
      .map((m) => m * magnitude)
      .firstWhere((s) => s >= raw);
  final first = (min / step - 1e-9).ceil();
  final last = (max / step + 1e-9).floor();
  return [for (var k = first; k <= last; k++) k * step];
}

/// Grid prices for [s], about [maxCount] of them: nice values in what the
/// axis shows (percent, index or price). Wide log ranges (max / min >= 2)
/// get ticks evenly spaced in log space, rounded to 2 significant digits.
List<double> scaleTicks(PriceScale s, int maxCount) {
  if (s.mode != ScaleMode.log || s.max / s.min < 2) {
    return [
      for (final d in priceTicks(s.display(s.min), s.display(s.max), maxCount))
        s.fromDisplay(d),
    ];
  }
  final a = math.log(s.min) / math.ln10, b = math.log(s.max) / math.ln10;
  final out = <double>[];
  for (var k = 0; k <= maxCount; k++) {
    final p = _round2(math.pow(10, a + (b - a) * k / maxCount).toDouble());
    if (p >= s.min && p <= s.max && (out.isEmpty || p > out.last)) out.add(p);
  }
  return out;
}

/// [v] rounded to 2 significant digits. Divides by powers of ten (exact
/// for these sizes) instead of multiplying by 0.1, 0.01...
double _round2(double v) {
  final e = (math.log(v) / math.ln10).floor() - 1;
  final m = math.pow(10, e.abs()).toDouble();
  return e >= 0 ? (v / m).round() * m : (v * m).round() / m;
}
