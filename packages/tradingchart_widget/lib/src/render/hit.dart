import 'dart:math' as math;
import 'dart:ui';

import 'package:tradingchart_core/tradingchart_core.dart';

import '../controller.dart';
import 'scene.dart';

enum HitKind { series, indicator, compared }

/// What is drawn within [tolerance] pixels of [at], the topmost first: the
/// bars, an indicator or a compared symbol, with the id of the last two. Null:
/// nothing. Drawings are not looked at.
({HitKind kind, String id})? hitAt(
    TradingChartController c, ChartScene scene, Offset at, double tolerance) {
  final j = scene.frame.paneAt(at);
  if (j == null || c.bars.isEmpty) return null;
  final pane = scene.panes[j];
  final probe = _Probe(scene, at, tolerance);

  ({HitKind kind, String id})? indicator(bool own) {
    for (final k in pane.indicators.reversed) {
      if (pane.own.containsKey(k) != own) continue;
      final ind = c.indicatorAt(k), scale = pane.scaleOf(k);
      final values = c.plotValues(k);
      for (final (p, plot) in ind.plots.indexed) {
        double y(int i) {
          final from = i - plot.shift;
          return from < 0 || from >= values[p].length
              ? double.nan
              : scale.priceToY(values[p][from]);
        }

        if (switch (plot) {
          LinePlot(dots: true) => probe.onBar(y, y),
          LinePlot() => probe.onLine(y),
          HistogramPlot() => probe.onBar(y, (_) => scale.priceToY(0)),
        }) {
          return (kind: HitKind.indicator, id: ind.id);
        }
      }
    }
    return null;
  }

  bool series() {
    final bars = c.seriesBars, n = bars.length;
    double Function(int) y(double Function(int) price) =>
        (i) => i < 0 || i >= n ? double.nan : pane.price.priceToY(price(i));
    final close = y(bars.close), high = y(bars.high), low = y(bars.low);
    return switch (c.chartType) {
      ChartType.line ||
      ChartType.lineWithMarkers ||
      ChartType.area ||
      ChartType.baseline =>
        probe.onLine(close),
      ChartType.stepLine => probe.onLine(close, steps: true),
      ChartType.hlcArea =>
        probe.onLine(close) || probe.onLine(high) || probe.onLine(low),
      ChartType.columns => probe.onBar(close, (_) => pane.plot.bottom),
      _ => probe.onBar(high, low),
    };
  }

  final over = indicator(false);
  if (over != null) return over;
  if (pane.isMain) {
    if (series()) return (kind: HitKind.series, id: '');
    for (final line in scene.lines.reversed) {
      final close = c.comparedCloses(line.series.id, scene.range!.first);
      if (probe.onLine((i) => i < 0 || i >= c.bars.length
          ? double.nan
          : pane.price.priceToY(close(i) * line.factor))) {
        return (kind: HitKind.compared, id: line.series.id);
      }
    }
  }
  final under = indicator(true);
  if (under != null) return under;
  // Last: a zone must not hide the thinner things in it.
  for (final k in [...pane.indicators, ...pane.guests].reversed) {
    if (hitTest(scene.shapesOf(c, pane, k), (x: at.dx, y: at.dy), tolerance)) {
      return (kind: HitKind.indicator, id: c.indicatorAt(k).id);
    }
  }
  return null;
}

/// Whether something with a y for every bar is near [at]. NaN: a gap.
final class _Probe {
  _Probe(this.scene, this.at, this.tolerance);

  final ChartScene scene;
  final Offset at;
  final double tolerance;

  /// The bars that can be near.
  late final int _first = _index(at.dx - tolerance).floor();
  late final int _last = _index(at.dx + tolerance).ceil();

  double _index(double x) => scene.viewport.xToIndex(x, scene.frame.plotWidth);

  /// On a bar, a column or a dot, from [a] to [b].
  bool onBar(double Function(int i) a, double Function(int i) b) {
    final reach = math.max(scene.viewport.barSpacing / 2, tolerance);
    for (var i = _first; i <= _last; i++) {
      if ((scene.xOf(i) - at.dx).abs() > reach) continue;
      final from = a(i), to = b(i);
      if (at.dy >= math.min(from, to) - tolerance &&
          at.dy <= math.max(from, to) + tolerance) {
        return true;
      }
    }
    return false;
  }

  bool onLine(double Function(int i) y, {bool steps = false}) {
    for (var i = _first - 1; i <= _last; i++) {
      final a = Offset(scene.xOf(i), y(i));
      final b = Offset(scene.xOf(i + 1), y(i + 1));
      if (!a.dy.isFinite || !b.dy.isFinite) continue;
      if (steps
          ? Rect.fromPoints(a, b).inflate(tolerance).contains(at)
          : _distance(a, b) <= tolerance) {
        return true;
      }
    }
    return false;
  }

  /// From [at] to the line from [a] to [b].
  double _distance(Offset a, Offset b) {
    final ab = b - a, ap = at - a;
    final t = (ap.dx * ab.dx + ap.dy * ab.dy) / ab.distanceSquared;
    return (ap - ab * t.clamp(0.0, 1.0)).distance;
  }
}
