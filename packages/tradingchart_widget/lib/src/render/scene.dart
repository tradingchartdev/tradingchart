import 'dart:math' as math;
import 'dart:ui';

import 'package:tradingchart_core/tradingchart_core.dart';

import '../compare.dart';
import '../controller.dart';
import 'frame.dart';
import '../legend.dart';

/// One pane's rect, scale and visible indicators for one frame.
final class PaneScene {
  const PaneScene(this.pane, this.plot, this.axis, this.price, this.indicators,
      this.own, this.format,
      [this.guests = const []]);

  final Pane pane;
  final Rect plot;
  final Rect axis;
  final PriceScale price;

  /// Controller indexes of the visible indicators, bottom to top.
  final List<int> indicators;

  /// Those of other panes that also draw here.
  final List<int> guests;

  /// Own scales of own-scale indicators that share this pane.
  final Map<int, PriceScale> own;

  /// How this pane's axis and labels write values.
  final ValueFormat format;

  bool get isMain => pane.id == PaneLayout.mainId;

  PriceScale scaleOf(int k) => own[k] ?? price;

  /// Axis text for [p]: percent or index for those modes, else in [format],
  /// where [price] writes prices.
  String label(double p, PriceFormatter price) => switch (this.price.mode) {
        ScaleMode.percent when this.price.base > 0 =>
          '${this.price.display(p).toStringAsFixed(2)}%',
        ScaleMode.indexed when this.price.base > 0 =>
          this.price.display(p).toStringAsFixed(2),
        _ => formatValue(format, p, price),
      };
}

/// A compared symbol that is on the screen for one frame.
final class ComparedLine {
  const ComparedLine(
      this.series, this.base, this.factor, this._low, this._high);

  final ComparedSeries series;

  /// Its close where all lines meet.
  final double base;

  /// Turns its prices into places on the main price scale.
  final double factor;
  final double _low;
  final double _high;

  /// From [base], in percent.
  double change(double close) => (close / base - 1) * 100;
}

/// What the painters share for one frame: layout, visible bars and scales.
final class ChartScene {
  const ChartScene._(this.frame, this.viewport, this.range, this._length,
      this.panes, this.baseIndex, this.lines);

  /// The last scene of each chart: its painters, legends and gestures ask for
  /// the same one several times per frame.
  static final _last = Expando<(int, ChartViewport, Size, ChartScene)>();

  static ChartScene compute(TradingChartController c, Size size) {
    if (_last[c] case (final revision, final viewport, final of, final scene)
        when revision == c.revision &&
            identical(viewport, c.viewport.value) &&
            of == size) {
      return scene;
    }
    final scene = _compute(c, size);
    _last[c] = (c.revision, c.viewport.value, size, scene);
    return scene;
  }

  /// Of the size it was last shown in; null before that.
  static ChartScene? last(TradingChartController c) => switch (_last[c]) {
        (_, _, final size, _) => compute(c, size),
        _ => null
      };

  static ChartScene _compute(TradingChartController c, Size size) {
    final layout = c.panes.panes;
    final only = layout.indexWhere((p) => p.id == c.maximizedPane);
    final frame = ChartFrame.of(size, [for (final p in layout) p.weight],
        only: only < 0 ? null : only);
    final v = c.viewport.value;
    final range = v.visibleRange(frame.plotWidth, c.bars.length);
    // Percent, indexed and compared symbols start at the first visible bar.
    final at = range == null
        ? null
        : v.xToIndex(0, frame.plotWidth).ceil().clamp(range.first, range.last);
    final base = at == null ? double.nan : c.seriesBars.close(at);
    final lines = [
      if (at != null && base > 0)
        for (final s in c.comparison.series)
          if (!s.hidden)
            if (_line(c, s, range!, at, base) case final line?) line
    ];
    return ChartScene._(
        frame,
        v,
        range,
        c.bars.length,
        [
          for (var j = 0; j < layout.length; j++)
            _pane(c, layout[j], frame, j, range, base, lines),
        ],
        at,
        lines);
  }

  /// Null when [s] has nothing to show from bar [at] on.
  static ComparedLine? _line(TradingChartController c, ComparedSeries s,
      ({int first, int last}) range, int at, double mainBase) {
    final close = c.comparedCloses(s.id, range.first);
    var base = double.nan;
    var low = double.infinity, high = double.negativeInfinity;
    for (var i = range.first; i <= range.last; i++) {
      final v = close(i);
      if (!v.isFinite) continue;
      if (i >= at && base.isNaN) base = v;
      low = math.min(low, v);
      high = math.max(high, v);
    }
    if (!(base > 0)) return null;
    final f = mainBase / base;
    return ComparedLine(s, base, f, low * f, high * f);
  }

  static PaneScene _pane(
      TradingChartController c,
      Pane pane,
      ChartFrame frame,
      int index,
      ({int first, int last})? range,
      double base,
      List<ComparedLine> lines) {
    final plot = frame.panes[index];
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
    if (isMain && range != null) {
      final r = c.priceRange.query(range.first, range.last);
      low = r.low;
      high = r.high;
      for (final l in lines) {
        low = math.min(low, l._low);
        high = math.max(high, l._high);
      }
    }
    for (final k in alone ? ks : rest) {
      final r = _indicatorRange(c, k, frame.plotWidth);
      low = math.min(low, r.low);
      high = math.max(high, r.high);
    }
    if (!low.isFinite || !high.isFinite) {
      low = 0;
      high = 1;
    }
    final own = <int, PriceScale>{};
    if (!alone) {
      for (final k in shared) {
        final r = _indicatorRange(c, k, frame.plotWidth);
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
    final decides = alone ? ks : rest;
    return PaneScene(
        pane,
        plot,
        frame.axes[index],
        price,
        ks,
        own,
        isMain
            ? ValueFormat.price
            : decides.isEmpty
                ? ValueFormat.compact
                : c.indicatorAt(decides.first).format,
        [
          if (isMain)
            for (final p in c.panes.panes)
              if (p.id != pane.id)
                for (final id in p.indicatorIds)
                  if (!p.hidden.contains(id))
                    if (c.indexOfIndicator(id) case final k
                        when k >= 0 && c.indicatorAt(k).drawsOnMain)
                      k
        ]);
  }

  /// Min/max of what indicator [k] shows, including 0 for histograms and
  /// every level. Infinite when it has no finite value.
  static ({double low, double high}) _indicatorRange(
      TradingChartController c, int k, double width) {
    final ind = c.indicatorAt(k);
    var low = double.infinity, high = double.negativeInfinity;
    for (var p = 0; p < ind.plots.length; p++) {
      final range = c.viewport.value
          .visibleRange(width, c.bars.length, shift: ind.plots[p].shift);
      if (range == null) continue;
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
  final int _length;
  final List<PaneScene> panes;

  /// The first bar with its centre on the screen. Null without bars there.
  final int? baseIndex;

  /// Compared symbols with a value on the screen, bottom to top.
  final List<ComparedLine> lines;

  /// Bars whose values are on screen when drawn [shift] bars further right.
  ({int first, int last})? rangeOf(int shift) => shift == 0
      ? range
      : viewport.visibleRange(frame.plotWidth, _length, shift: shift);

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
  /// text; other panes write values in their own format.
  PaneSpace space(TradingChartController c, PaneScene pane,
      [PriceFormatter? format, PriceScale? scale, bool guest = false]) {
    final interval = c.interval?.inMilliseconds.toDouble();
    final pip = pane.isMain ? c.pip : null;
    final text = pane.isMain
        ? format
        : (double v) => formatValue(pane.format, v, format ?? formatCompact);
    return text == null
        ? PaneSpace(
            bars: c.bars,
            viewport: viewport,
            width: frame.plotWidth,
            scale: scale ?? pane.price,
            interval: interval,
            pip: pip,
            guest: guest)
        : PaneSpace(
            bars: c.bars,
            viewport: viewport,
            width: frame.plotWidth,
            scale: scale ?? pane.price,
            interval: interval,
            formatPrice: text,
            pip: pip,
            guest: guest);
  }

  /// Where indicator [k] of [pane], or its guest, draws.
  PaneSpace spaceOf(TradingChartController c, PaneScene pane, int k,
          [PriceFormatter? format]) =>
      space(c, pane, format, pane.scaleOf(k), pane.guests.contains(k));

  /// The shapes of indicator [k] of [pane], for the bars on the screen.
  List<Shape> shapesOf(TradingChartController c, PaneScene pane, int k,
      [PriceFormatter? format]) {
    final r = range;
    return r == null
        ? const []
        : c.indicatorShapes(k, spaceOf(c, pane, k, format), r.first, r.last);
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
