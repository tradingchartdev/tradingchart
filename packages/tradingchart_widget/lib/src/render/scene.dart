import 'dart:math' as math;
import 'dart:ui';

import 'package:tradingchart_core/tradingchart_core.dart';

import '../controller.dart';
import 'frame.dart';
import '../legend.dart';

/// One pane's rect, scale and visible indicators for one frame.
final class PaneScene {
  const PaneScene(
      this.pane, this.plot, this.axis, this.price, this.indicators, this.own);

  final Pane pane;
  final Rect plot;
  final Rect axis;
  final PriceScale price;

  /// Controller indexes of the visible indicators, bottom to top.
  final List<int> indicators;

  /// Own scales of own-scale indicators that share this pane.
  final Map<int, PriceScale> own;

  bool get isMain => pane.id == PaneLayout.mainId;

  PriceScale scaleOf(int k) => own[k] ?? price;

  /// Axis text for [p]: percent or index for those modes, else [format] on
  /// the main pane and a compact number elsewhere.
  String label(double p, PriceFormatter format) => switch (price.mode) {
        ScaleMode.percent when price.base > 0 =>
          '${price.display(p).toStringAsFixed(2)}%',
        ScaleMode.indexed when price.base > 0 =>
          price.display(p).toStringAsFixed(2),
        _ => isMain ? format(p) : formatCompact(p),
      };
}

/// What the painters share for one frame: layout, visible bars and scales.
final class ChartScene {
  const ChartScene._(this.frame, this.viewport, this.range, this.panes);

  static ChartScene compute(TradingChartController c, Size size) {
    final layout = c.panes.panes;
    final frame = ChartFrame.of(size, [for (final p in layout) p.weight]);
    final v = c.viewport.value;
    final range = v.visibleRange(frame.plotWidth, c.bars.length);
    // Percent and indexed compare with the first visible drawn close.
    final base = range == null
        ? double.nan
        : c.seriesBars.close(v
            .xToIndex(0, frame.plotWidth)
            .ceil()
            .clamp(range.first, range.last));
    return ChartScene._(frame, v, range, [
      for (var j = 0; j < layout.length; j++)
        _pane(c, layout[j], frame.panes[j], frame.axes[j], range, base),
    ]);
  }

  static PaneScene _pane(TradingChartController c, Pane pane, Rect plot,
      Rect axis, ({int first, int last})? range, double base) {
    final ks = [
      for (final id in pane.indicatorIds)
        if (!pane.hidden.contains(id) && c.indexOfIndicator(id) >= 0)
          c.indexOfIndicator(id),
    ];
    final isMain = pane.id == PaneLayout.mainId;
    final shared = [
      for (final k in ks)
        if (c.indicatorAt(k).ownScale) k
    ];
    final rest = [
      for (final k in ks)
        if (!c.indicatorAt(k).ownScale) k
    ];
    // Own-scale indicators alone in a pane use the pane's scale.
    final alone = !isMain && rest.isEmpty;
    var low = double.infinity, high = double.negativeInfinity;
    if (range != null) {
      if (isMain) {
        final r = c.priceRange.query(range.first, range.last);
        low = r.low;
        high = r.high;
      }
      for (final k in alone ? ks : rest) {
        final r = _indicatorRange(c, k, range);
        low = math.min(low, r.low);
        high = math.max(high, r.high);
      }
    }
    if (!low.isFinite || !high.isFinite) {
      low = 0;
      high = 1;
    }
    final own = <int, PriceScale>{};
    if (!alone && range != null) {
      for (final k in shared) {
        final r = _indicatorRange(c, k, range);
        final lo = r.low.isFinite ? math.min(0.0, r.low) : 0.0;
        final hi = r.high.isFinite && r.high > lo ? r.high : lo + 1;
        own[k] = PriceScale(
            top: plot.bottom - plot.height * ChartFrame.ownScaleShare,
            bottom: plot.bottom,
            min: lo,
            max: hi);
      }
    }
    final price = PriceScale.of(pane.scale,
        top: plot.top,
        bottom: plot.bottom,
        low: low,
        high: high,
        base: isMain ? base : double.nan);
    return PaneScene(pane, plot, axis, price, ks, own);
  }

  /// Min/max of indicator [k] over [range], including 0 for histograms and
  /// every level. Infinite when it has no finite value.
  static ({double low, double high}) _indicatorRange(
      TradingChartController c, int k, ({int first, int last}) range) {
    final ind = c.indicatorAt(k);
    var low = double.infinity, high = double.negativeInfinity;
    for (var p = 0; p < ind.plots.length; p++) {
      final q = c.plotRange(k, p).query(range.first, range.last);
      low = math.min(low, q.low);
      high = math.max(high, q.high);
      if (ind.plots[p] is HistogramPlot && q.low.isFinite) {
        low = math.min(low, 0);
        high = math.max(high, 0);
      }
    }
    for (final l in ind.levels) {
      low = math.min(low, l.value);
      high = math.max(high, l.value);
    }
    return (low: low, high: high);
  }

  final ChartFrame frame;
  final ChartViewport viewport;
  final ({int first, int last})? range;
  final List<PaneScene> panes;

  PaneScene get main => panes.firstWhere((p) => p.isMain);

  /// Pane [id], or the main pane when [id] is gone (a drawing keeps the id
  /// of the pane it was drawn on).
  PaneScene paneFor(String id) {
    for (final p in panes) {
      if (p.pane.id == id) return p;
    }
    return main;
  }

  /// Time/price to pixels in [pane]. [format]: the main pane's prices as
  /// text; other panes use compact numbers.
  PaneSpace space(TradingChartController c, PaneScene pane,
      [PriceFormatter? format]) {
    final interval = c.interval?.inMilliseconds.toDouble();
    final text = pane.isMain ? format : formatCompact;
    return text == null
        ? PaneSpace(
            bars: c.bars,
            viewport: viewport,
            width: frame.plotWidth,
            scale: pane.price,
            interval: interval)
        : PaneSpace(
            bars: c.bars,
            viewport: viewport,
            width: frame.plotWidth,
            scale: pane.price,
            interval: interval,
            formatPrice: text);
  }

  /// Centre x (box coordinates) of bar [i].
  double xOf(int i) => viewport.indexToX(i.toDouble(), frame.plotWidth);
}

/// Bar under box x, clamped to the data. Null without bars or plot.
int? barIndexAt(TradingChartController c, double x, Size size) {
  final width = size.width - ChartFrame.priceAxisWidth;
  if (c.bars.isEmpty || width <= 0) return null;
  return c.viewport.value
      .xToIndex(x, width)
      .round()
      .clamp(0, c.bars.length - 1);
}
