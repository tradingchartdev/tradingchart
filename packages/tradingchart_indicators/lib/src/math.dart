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
    o[i] = sums(v, p, first)(i) / p;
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

/// [join] of the [p] values up to a bar, for bars asked for in rising order,
/// each with a full window. Takes a few steps per bar for any [p].
///
/// The bars are cut into blocks of [p]: a window is the end of one block and
/// the start of the next. Unlike a rolling sum nothing is taken off again, so
/// a window without volume sums to exactly 0.
Values windows(
    Values v, int p, int first, double Function(double a, double b) join) {
  final tail = Float64List(p); // tail[r]: the last block from its bar r on
  var start = -1, next = 0, head = 0.0;
  return (i) {
    final r = (i - first) % p;
    if (i - r != start) {
      start = i - r;
      if (r < p - 1) {
        tail[p - 1] = v(start - 1);
        for (var k = p - 2; k > 0; k--) {
          tail[k] = join(v(start - p + k), tail[k + 1]);
        }
      }
      head = v(start);
      next = start + 1;
    }
    for (; next <= i; next++) {
      head = join(head, v(next));
    }
    return r == p - 1 ? head : join(tail[r + 1], head);
  };
}

/// Sums of [p] values, see [windows].
Values sums(Values v, int p, [int first = 0]) =>
    windows(v, p, first, (a, b) => a + b);

/// The values that windows of [p] ending at bars [from] to [n] - 1 need, and
/// the bar of the first one. Reading a list is much faster than calling [v].
(Float64List, int) recent(Values v, int from, int n, int p, [int first = 0]) {
  final start = math.min(n, math.max(first, from - p + 1));
  final x = Float64List(n - start);
  for (var k = 0; k < x.length; k++) {
    x[k] = v(start + k);
  }
  return (x, start);
}

/// [f] of every bar with a full window of [p] values.
void eachWindow(Float64List o, int from, int n, int p, int first, Values f) {
  for (var i = from; i < n; i++) {
    o[i] = i < first + p - 1 ? double.nan : f(i);
  }
}

/// Plain average.
void average(Values v, Float64List o, int from, int n, int p, [int first = 0]) {
  final sum = sums(v, p, first);
  eachWindow(o, from, n, p, first, (i) => sum(i) / p);
}

/// Weighted average, the newest value with weight [p], the oldest with 1.
// ponytail: O(bars * period), like deviation; 5000 on 50k bars is under half
// a second on a desktop.
void weighted(Values v, Float64List o, int from, int n, int p,
    [int first = 0]) {
  final (x, start) = recent(v, from, n, p, first);
  eachWindow(o, from, n, p, first, (i) {
    final before = i - start - p;
    var sum = 0.0;
    for (var k = 1; k <= p; k++) {
      sum += x[before + k] * k;
    }
    return sum / (p * (p + 1) / 2);
  });
}

/// Highest ([sign] 1) or lowest ([sign] -1) of the last [p] values.
void extreme(Values v, Float64List o, int from, int n, int p, int sign,
        [int first = 0]) =>
    eachWindow(
        o,
        from,
        n,
        p,
        first,
        windows(v, p, first,
            sign > 0 ? (a, b) => a > b ? a : b : (a, b) => a < b ? a : b));

/// Standard deviation of the [p] values up to bar `i` around their `mean`.
double Function(int i, double mean) deviation(
    Values v, int from, int n, int p) {
  final (x, start) = recent(v, from, n, p);
  return (i, mean) {
    final end = i - start;
    var sum = 0.0;
    for (var j = end - p + 1; j <= end; j++) {
      final d = x[j] - mean;
      sum += d * d;
    }
    return math.sqrt(sum / p);
  };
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
