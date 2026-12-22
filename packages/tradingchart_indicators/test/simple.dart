/// Slow versions written straight from the definitions, sharing no code with
/// the package. NaN = no value.
library;

import 'dart:math' as math;

import 'package:tradingchart_core/tradingchart_core.dart';

typedef Row = List<double>;

Row column(List<Bar> bars, double Function(Bar b) f) =>
    [for (final b in bars) f(b)];

/// [f] of each full window of [p] values; none while the window has a NaN.
Row windows(Row v, int p, double Function(Row w) f) => [
      for (var i = 0; i < v.length; i++)
        i < p - 1 || v.sublist(i - p + 1, i + 1).any((x) => x.isNaN)
            ? double.nan
            : f(v.sublist(i - p + 1, i + 1)),
    ];

double sum(Row w) => w.fold(0, (a, b) => a + b);
double mean(Row w) => sum(w) / w.length;
Row sma(Row v, int p) => windows(v, p, mean);
Row highest(Row v, int p) => windows(v, p, (w) => w.reduce(math.max));
Row lowest(Row v, int p) => windows(v, p, (w) => w.reduce(math.min));

Row wma(Row v, int p) => windows(v, p, (w) {
      var top = 0.0, bottom = 0.0;
      for (var k = 0; k < p; k++) {
        top += w[k] * (k + 1);
        bottom += k + 1;
      }
      return top / bottom;
    });

/// Exponential average with weight [a], from the first full average on.
Row expo(Row v, int p, double a) {
  final start = sma(v, p);
  final out = <double>[];
  for (var i = 0; i < v.length; i++) {
    final before = i == 0 ? double.nan : out[i - 1];
    out.add(before.isNaN ? start[i] : a * v[i] + (1 - a) * before);
  }
  return out;
}

Row ema(Row v, int p) => expo(v, p, 2 / (p + 1));
Row rma(Row v, int p) => expo(v, p, 1 / p);

Row both(Row a, Row b, double Function(double x, double y) f) =>
    [for (var i = 0; i < a.length; i++) f(a[i], b[i])];

Row trueRange(List<Bar> b) => [
      for (var i = 0; i < b.length; i++)
        i == 0
            ? b[0].high - b[0].low
            : [
                b[i].high - b[i].low,
                (b[i].high - b[i - 1].close).abs(),
                (b[i].low - b[i - 1].close).abs(),
              ].reduce(math.max),
    ];
