import 'dart:math' as math;

/// "Nice" price levels (steps of 1, 2 or 5 times a power of ten) inside
/// [min]..[max], about [maxCount] of them.
List<double> priceTicks(double min, double max, int maxCount) {
  if (!min.isFinite || !max.isFinite || !(max > min) || maxCount < 1) {
    return const [];
  }
  final raw = (max - min) / maxCount;
  final magnitude =
      math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = const [1.0, 2.0, 5.0, 10.0]
      .map((m) => m * magnitude)
      .firstWhere((s) => s >= raw);
  final first = (min / step - 1e-9).ceil();
  final last = (max / step + 1e-9).floor();
  return [for (var k = first; k <= last; k++) k * step];
}
