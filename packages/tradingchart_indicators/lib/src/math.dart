import 'dart:math' as math;
import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';

/// The input of a helper: its value at bar `i`.
typedef Values = double Function(int i);

// The helpers below fill `o[from..n - 1]`. `first` is the first bar at which
// the input has a value; bars without a full window get NaN.

/// Exponential average with weight [k], seeded with the plain average of the
/// first [p] values. EMA: k = 2 / (p + 1). Wilder's average: k = 1 / p.
void smooth(Values v, Float64List o, int from, int n, int p, double k,
    [int first = 0]) {
  final seed = first + p - 1;
  var i = from;
  for (; i < n && i < seed; i++) {
    o[i] = double.nan;
  }
  if (i < n && i == seed) {
    o[i] = windowSum(v, i, p) / p;
    i++;
  }
  for (; i < n; i++) {
    o[i] = o[i - 1] + k * (v(i) - o[i - 1]);
  }
}

void ema(Values v, Float64List o, int from, int n, int p, [int first = 0]) =>
    smooth(v, o, from, n, p, 2 / (p + 1), first);

void rma(Values v, Float64List o, int from, int n, int p, [int first = 0]) =>
    smooth(v, o, from, n, p, 1 / p, first);

/// Sum of the [p] values up to bar [i].
// ponytail: added up again for every bar, O(bars * period). Exact, so a
// window without volume sums to 0; a rolling sum would need care there.
double windowSum(Values v, int i, int p) {
  var sum = 0.0;
  for (var j = i - p + 1; j <= i; j++) {
    sum += v(j);
  }
  return sum;
}

/// [f] of every bar with a full window of [p] values.
void eachWindow(Float64List o, int from, int n, int p, int first, Values f) {
  for (var i = from; i < n; i++) {
    o[i] = i < first + p - 1 ? double.nan : f(i);
  }
}

/// Plain average.
void average(Values v, Float64List o, int from, int n, int p,
        [int first = 0]) =>
    eachWindow(o, from, n, p, first, (i) => windowSum(v, i, p) / p);

/// Weighted average, the newest value with weight [p], the oldest with 1.
void weighted(Values v, Float64List o, int from, int n, int p,
        [int first = 0]) =>
    eachWindow(o, from, n, p, first, (i) {
      var sum = 0.0;
      for (var k = 1; k <= p; k++) {
        sum += v(i - p + k) * k;
      }
      return sum / (p * (p + 1) / 2);
    });

/// Highest ([sign] 1) or lowest ([sign] -1) of the last [p] values.
void extreme(Values v, Float64List o, int from, int n, int p, int sign,
    [int first = 0]) {
  var at = -1;
  eachWindow(o, from, n, p, first, (i) {
    final start = i - p + 1;
    if (at < start) {
      at = start;
      for (var j = start + 1; j <= i; j++) {
        if (sign * v(j) >= sign * v(at)) at = j;
      }
    } else if (sign * v(i) >= sign * v(at)) {
      at = i;
    }
    return v(at);
  });
}

/// Standard deviation of the [p] values up to bar [i] around their [mean].
double deviation(Values v, int i, int p, double mean) {
  var sum = 0.0;
  for (var j = i - p + 1; j <= i; j++) {
    final d = v(j) - mean;
    sum += d * d;
  }
  return math.sqrt(sum / p);
}

/// Whether [part] is nothing but rounding next to [whole]: twenty times 1.1
/// divided by 20 is not exactly 1.1.
bool negligible(double part, double whole) => part <= 1e-12 * whole.abs();

/// Where [v] is from [low] (0) to [high] (1); 0.5 when they are the same.
double place(double v, double low, double high) =>
    high == low ? 0.5 : (v - low) / (high - low);

/// High to low, including the gap from the close before.
double trueRange(BarData b, int i) => i == 0
    ? b.high(0) - b.low(0)
    : math.max(b.high(i), b.close(i - 1)) - math.min(b.low(i), b.close(i - 1));
