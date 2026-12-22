import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'compare.dart';
import 'drawing_controls.dart';

/// One chart's data, indicators, theme and view.
///
/// Listeners of the controller hear data, theme and indicator changes.
/// [viewport] and [crosshair] are separate notifiers, so panning and moving
/// the crosshair never rebuild widgets.
class TradingChartController extends ChangeNotifier with DrawingControls {
  /// [volume]: start with the [Volume] indicator on the main pane.
  TradingChartController(
      {this.pricePrecision = 2,
      ChartTheme theme = ChartTheme.dark,
      bool volume = true})
      : _theme = theme {
    if (pricePrecision < 0 || pricePrecision > 12) {
      throw ArgumentError.value(
          pricePrecision, 'pricePrecision', 'must be 0..12');
    }
    if (volume) addIndicator(Volume());
  }

  final int pricePrecision;
  final _bars = BarSeries();

  /// The bars, oldest first. Change them through the controller's methods.
  BarData get bars => _bars;
  final ValueNotifier<ChartViewport> viewport =
      ValueNotifier(const ChartViewport());

  /// Pointer position in the chart box (local pixels); null when hidden.
  final ValueNotifier<Offset?> crosshair = ValueNotifier(null);

  /// Marks the bar that starts at this time (UTC ms) with a line and its time
  /// label, while there is no [crosshair]: the moment another chart shows.
  final ValueNotifier<int?> markedTime = ValueNotifier(null);

  /// Width of the bars' area, without the price axis. Null while no chart
  /// shows this controller.
  double? get plotWidth => _plotWidth;
  double? _plotWidth;

  /// For the chart that shows this controller.
  @internal
  set shownWidth(double? value) => _plotWidth = value;

  /// Set by the chart that shows this controller.
  @internal
  VoidCallback? takeFocus;

  /// The chart that shows this controller gets the keyboard.
  void focus() => takeFocus?.call();

  /// Low/high of every bar, and close of every bar.
  final _priceRange = RangeMinMax();
  final _closeRange = RangeMinMax();

  /// Heikin Ashi bars and their low/high, only while that type is on.
  ({HeikinAshi bars, RangeMinMax range})? _ha;

  ChartType _chartType = ChartType.candles;
  Duration? _interval;

  /// Low/high for autoscaling the main pane: the drawn bars' lows and highs,
  /// or their closes for the line family ([ChartType.fitsCloses]).
  RangeQuery get priceRange =>
      _ha?.range ?? (_chartType.fitsCloses ? _closeRange : _priceRange);

  /// The bars the main pane draws: [bars], or Heikin Ashi bars for
  /// [ChartType.heikinAshi]. Indicators always read [bars].
  BarData get seriesBars => _ha?.bars ?? _bars;

  ChartType get chartType => _chartType;
  set chartType(ChartType value) {
    if (value == _chartType) return;
    _chartType = value;
    _syncHeikinAshi();
    notifyListeners();
  }

  /// Length of one bar, for the countdown. When not set it is guessed: the
  /// smallest gap among the last 50 bars (null with fewer than 2 bars).
  /// Throws [ArgumentError] for zero or negative durations.
  Duration? get interval => _interval ?? _guessInterval();
  set interval(Duration? value) {
    if (value != null && value <= Duration.zero) {
      throw ArgumentError.value(value, 'interval', 'must be > 0');
    }
    _interval = value;
    notifyListeners();
  }

  final List<_Active> _active = [];
  int _epoch = 0;
  ChartTheme _theme;

  /// Increments on every [setBars]: a new data set.
  int get epoch => _epoch;

  ChartTheme get theme => _theme;
  set theme(ChartTheme value) {
    if (value == _theme) return;
    _theme = value;
    notifyListeners();
  }

  PaneLayout _panes = const PaneLayout();

  /// Panes top to bottom and the indicators in each. Change them through the
  /// controller's methods.
  PaneLayout get panes => _panes;

  /// Ids of panes that closed. New panes do not take them, or they would show
  /// the closed pane's drawings.
  final _closedPanes = <String>{};

  void _replacePanes(PaneLayout next) {
    final open = {for (final p in next.panes) p.id};
    _closedPanes.addAll([
      for (final p in _panes.panes)
        if (!open.contains(p.id)) p.id
    ]);
    _panes = next;
  }

  /// Index of indicator [id] for [indicatorAt] and [plotValues], or -1.
  int indexOfIndicator(String id) =>
      _active.indexWhere((a) => a.indicator.id == id);

  int get indicatorCount => _active.length;
  Indicator indicatorAt(int k) => _active[k].indicator;

  /// `plotValues(k)[p][i]`: plot p of indicator k at bar i (NaN = none).
  /// Each list has one value per bar. Views, not copies: read them right
  /// away, the next data change can replace them.
  List<Float64List> plotValues(int k) => [
        for (final values
            in _active[k].out.take(_active[k].indicator.plots.length))
          Float64List.sublistView(values, 0, _bars.length)
      ];
  RangeQuery plotRange(int k, int p) => _active[k].ranges[p];

  /// Replaces all bars and scrolls to the last one.
  void setBars(List<Bar> list) {
    _bars.setAll(list);
    _epoch++;
    _rebuildAll();
    viewport.value = viewport.value.followLast(_bars.length);
    notifyListeners();
  }

  /// Adds older bars at the front; the view stays on the same bars.
  void prependBars(List<Bar> list) {
    if (list.isEmpty) return;
    _bars.prepend(list);
    _rebuildAll();
    final v = viewport.value;
    viewport.value = ChartViewport(
        barSpacing: v.barSpacing, rightIndex: v.rightIndex + list.length);
    notifyListeners();
  }

  /// Live update: a bar with the last bar's time replaces it, a newer one is
  /// appended. Throws [ArgumentError] for an older time.
  void updateLast(Bar bar) {
    final n = _bars.length;
    if (n > 0 && bar.time == _bars.time(n - 1)) {
      _bars.updateLast(bar);
    } else {
      final v = viewport.value;
      final following = n == 0 || v.rightIndex >= n - 1;
      _bars.append(bar);
      if (following) {
        viewport.value = n == 0
            ? v.followLast(1)
            : ChartViewport(
                barSpacing: v.barSpacing, rightIndex: v.rightIndex + 1);
      }
    }
    final i = _bars.length - 1;
    _priceRange.set(i, bar.low, bar.high);
    _closeRange.set(i, bar.close, bar.close);
    final ha = _ha;
    if (ha != null) {
      ha.bars.update();
      ha.range.set(i, ha.bars.low(i), ha.bars.high(i));
    }
    for (final a in _active) {
      _update(a, i);
    }
    notifyListeners();
  }

  /// Adds [indicator] on top of [pane], or in a new pane at the bottom when
  /// [newPane] is true. Without either, its [Indicator.placement] decides.
  /// Throws [ArgumentError] (changing nothing) for a duplicate id or an
  /// unknown pane.
  void addIndicator(Indicator indicator, {String? pane, bool newPane = false}) {
    if (indexOfIndicator(indicator.id) >= 0) {
      throw ArgumentError(
          'indicator "${indicator.id}" is already on the chart');
    }
    _checkOutputs(indicator);
    final toNew = newPane ||
        (pane == null && indicator.placement == IndicatorPlacement.pane);
    _panes = _panes.withIndicator(indicator.id,
        pane: toNew ? null : pane ?? PaneLayout.mainId, usedIds: _closedPanes);
    final a = _Active(indicator);
    _active.add(a);
    _recompute(a);
    notifyListeners();
  }

  /// Removes indicator [id]; its pane closes if it was the last one there.
  void removeIndicator(String id) {
    if (indexOfIndicator(id) < 0) return;
    _active.removeWhere((a) => a.indicator.id == id);
    _replacePanes(_panes.without(id));
    notifyListeners();
  }

  /// Puts [next] where indicator [id] is, for changed settings. Throws
  /// [ArgumentError] (changing nothing) for an unknown [id] or when another
  /// indicator has [next]'s id.
  void replaceIndicator(String id, Indicator next) {
    final k = indexOfIndicator(id);
    if (k < 0) throw ArgumentError('unknown indicator "$id"');
    if (next.id != id && indexOfIndicator(next.id) >= 0) {
      throw ArgumentError('indicator "${next.id}" is already on the chart');
    }
    _checkOutputs(next);
    final a = _Active(next);
    _recompute(a);
    _active[k] = a;
    _panes = _panes.renamed(id, next.id);
    notifyListeners();
  }

  /// Moves indicator [id] to pane [toPane], or to a new pane at the bottom
  /// when [newPane] is true. [index] is its place in [toPane], 0 = bottom.
  /// Throws [ArgumentError] for unknown ids.
  void moveIndicator(String id,
      {String? toPane, bool newPane = false, int? index}) {
    if (!newPane && toPane == null) {
      throw ArgumentError('give toPane or newPane: true');
    }
    _replacePanes(_panes.moved(id,
        toPane: newPane ? null : toPane, index: index, usedIds: _closedPanes));
    notifyListeners();
  }

  /// Moves pane [paneId] to position [toIndex] (0 = top).
  void movePane(String paneId, int toIndex) {
    _panes = _panes.movedPane(paneId, toIndex);
    notifyListeners();
  }

  /// Sets pane weights (shares of the height). Throws [ArgumentError] for
  /// unknown panes and weights that are not > 0.
  void resizePanes(Map<String, double> weights) {
    _panes = _panes.resized(weights);
    notifyListeners();
  }

  /// A hidden indicator keeps computing but is not drawn or autoscaled.
  void setIndicatorHidden(String id, bool hidden) {
    _panes = _panes.withHidden(id, hidden);
    notifyListeners();
  }

  /// Sets pane [paneId]'s price axis. Throws [ArgumentError] (changing
  /// nothing) for an unknown pane or a manual range that is not finite
  /// min < max.
  void setScale(String paneId, PriceScaleSettings s) {
    final error = s.check();
    if (error != null) throw ArgumentError(error);
    _panes = _panes.withScale(paneId, s);
    _keepChoice();
    notifyListeners();
  }

  Comparison _comparison = const Comparison();
  final _compared = <String, BarSeries>{};

  /// The symbols compared with this one. Every change makes another object,
  /// new bars do not.
  Comparison get comparison => _comparison;

  /// Compares with [s]: a line over the main pane, without bars yet. The
  /// first one makes a linear or logarithmic scale percent, until the last
  /// one is removed or another scale is chosen. Throws [ArgumentError] for an
  /// id that is there and for more than [Comparison.maxSeries].
  void addCompared(ComparedSeries s) {
    final list = [..._comparison.series, s];
    _checkCompared(list);
    var before = _comparison.scaleBefore;
    final scale = _panes.main.scale;
    if (list.length == 1 &&
        (scale.mode == ScaleMode.linear || scale.mode == ScaleMode.log)) {
      before = scale.mode;
      _setMainMode(ScaleMode.percent);
    }
    _compared[s.id] = BarSeries();
    _setCompared(list, before);
  }

  /// Puts [s] in place of the one with its id. The bars stay. Throws
  /// [ArgumentError] for an unknown id.
  void changeCompared(ComparedSeries s) {
    comparedBars(s.id);
    final list = [
      for (final old in _comparison.series) old.id == s.id ? s : old
    ];
    _checkCompared(list);
    _setCompared(list, _comparison.scaleBefore);
  }

  void removeCompared(String id) {
    if (_compared.remove(id) == null) return;
    final list = [
      for (final s in _comparison.series)
        if (s.id != id) s
    ];
    var before = _comparison.scaleBefore;
    if (list.isEmpty && before != null) {
      _setMainMode(before);
      before = null;
    }
    _setCompared(list, before);
  }

  /// Restores a saved comparison, after its template. The scale stays as it
  /// is, and so do the bars of ids that are in both.
  void setComparison(Comparison c) {
    _checkCompared(c.series);
    final ids = {for (final s in c.series) s.id};
    _compared.removeWhere((id, _) => !ids.contains(id));
    for (final id in ids) {
      _compared.putIfAbsent(id, BarSeries.new);
    }
    _setCompared(
        c.series,
        c.series.isEmpty || _panes.main.scale.mode != ScaleMode.percent
            ? null
            : c.scaleBefore);
  }

  void _setCompared(List<ComparedSeries> list, ScaleMode? before) {
    _comparison =
        Comparison(series: List.unmodifiable(list), scaleBefore: before);
    notifyListeners();
  }

  static void _checkCompared(List<ComparedSeries> list) {
    if (list.length > Comparison.maxSeries) {
      throw ArgumentError('at most ${Comparison.maxSeries} can be compared');
    }
    final ids = <String>{};
    for (final s in list) {
      if (s.id.isEmpty) throw ArgumentError('compared series without id');
      if (!ids.add(s.id)) throw ArgumentError('"${s.id}" is already compared');
      if (!(s.width >= 1 && s.width <= 4)) {
        throw ArgumentError.value(s.width, 'width', 'must be 1 to 4');
      }
    }
  }

  /// [mode] for the main pane, fitted automatically.
  void _setMainMode(ScaleMode mode) => _panes = _panes.withScale(
      PaneLayout.mainId,
      PriceScaleSettings(mode: mode, inverted: _panes.main.scale.inverted));

  /// Another scale than the percent of comparing was chosen: it stays.
  void _keepChoice() {
    if (_comparison.scaleBefore != null &&
        _panes.main.scale.mode != ScaleMode.percent) {
      _comparison = Comparison(series: _comparison.series);
    }
  }

  /// The bars of compared series [id]. Throws [ArgumentError] for an unknown
  /// one, as all methods below.
  BarData comparedBars(String id) => _barsOf(id);

  BarSeries _barsOf(String id) =>
      _compared[id] ?? (throw ArgumentError('"$id" is not compared'));

  /// Replaces the bars of compared series [id].
  void setComparedBars(String id, List<Bar> bars) {
    _barsOf(id).setAll(bars);
    notifyListeners();
  }

  /// Live update of compared series [id], as [updateLast].
  void updateCompared(String id, Bar bar) {
    final own = _barsOf(id), n = own.length;
    n > 0 && bar.time == own.time(n - 1)
        ? own.updateLast(bar)
        : own.append(bar);
    notifyListeners();
  }

  /// The closes of compared series [id] at this chart's bars, for the
  /// painters; see [closesAt].
  @internal
  double Function(int i) comparedCloses(String id, int first) =>
      closesAt(_bars, _barsOf(id), _step.toDouble(), first);

  /// Index of the last bar that starts at or before [time]; -1: none.
  int barBefore(num time) {
    var lo = 0, hi = _bars.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      _bars.time(mid) <= time ? lo = mid + 1 : hi = mid;
    }
    return lo - 1;
  }

  /// Index of the bar under the [crosshair]; null when it is hidden or not
  /// over the bars.
  int? get crosshairBar {
    final x = crosshair.value?.dx, width = _plotWidth;
    if (x == null || width == null || x < 0 || x >= width || _bars.isEmpty) {
      return null;
    }
    return viewport.value.xToIndex(x, width).round().clamp(0, _bars.length - 1);
  }

  int get _step => (interval ?? const Duration(minutes: 1)).inMilliseconds;

  /// The time (UTC ms) at a place on the X axis: `i` is where bar `i` starts.
  /// Between two bars in proportion, outside them in steps of [interval].
  /// Throws [StateError] without bars.
  double timeAt(double index) {
    if (_bars.isEmpty) throw StateError('no bars');
    final last = _bars.length - 1;
    if (index <= 0) return _bars.time(0) + index * _step;
    if (index >= last) return _bars.time(last) + (index - last) * _step;
    final i = index.floor(), from = _bars.time(i);
    return from + (index - i) * (_bars.time(i + 1) - from);
  }

  /// The inverse of [timeAt].
  double indexAt(double time) {
    if (_bars.isEmpty) throw StateError('no bars');
    final i = barBefore(time), last = _bars.length - 1;
    if (i < 0) return (time - _bars.time(0)) / _step;
    final from = _bars.time(i);
    if (i == last) return i + (time - from) / _step;
    return i + (time - from) / (_bars.time(i + 1) - from);
  }

  /// The times (UTC ms) at the edges of the plot. Null without bars and while
  /// no chart shows them.
  ({double from, double to})? get visibleTimes {
    final width = _plotWidth, v = viewport.value;
    if (_bars.isEmpty || width == null || width <= 0) return null;
    // A bar's index is its centre: its own time is at its left border.
    return (
      from: timeAt(v.rightIndex + 1 - width / v.barSpacing),
      to: timeAt(v.rightIndex + 1)
    );
  }

  /// Scrolls so that [to] (UTC ms) is at the right edge, as far as there are
  /// bars. [width] stands in for [plotWidth] while no chart shows this.
  void showUntil(double to, {double? width}) =>
      _show(viewport.value.barSpacing, to, width);

  /// Shows [from] to [to] (UTC ms) from edge to edge. When that needs bars
  /// thinner or wider than possible, the right edge is right.
  void showTimes(double from, double to, {double? width}) {
    final w = _plotWidth ?? width;
    if (_bars.isEmpty || w == null || w <= 0 || !(from < to)) return;
    final spacing = w / (indexAt(to) - indexAt(from));
    // At least 4 bars wide: fewer would push the right edge back.
    final most = math.max(ChartViewport.minBarSpacing,
        math.min(w / 4, ChartViewport.maxBarSpacing));
    _show(spacing.clamp(ChartViewport.minBarSpacing, most).toDouble(), to, w);
  }

  void _show(double spacing, double to, double? width) {
    if (_bars.isEmpty) return;
    final v = ChartViewport(barSpacing: spacing, rightIndex: indexAt(to) - 1);
    final w = _plotWidth ?? width;
    viewport.value = w == null ? v : v.clamp(_bars.length, w);
  }

  void scrollToLast() =>
      viewport.value = viewport.value.followLast(_bars.length);

  ChartTemplate get template => ChartTemplate(
      theme: _theme,
      indicators: [for (final a in _active) a.indicator],
      panes: _panes,
      chartType: _chartType);

  /// Replaces theme, indicators and panes. Throws [ArgumentError] (changing
  /// nothing) if two indicators share an id or the panes do not hold exactly
  /// the template's indicators.
  void applyTemplate(ChartTemplate t) {
    final ids = [for (final i in t.indicators) i.id];
    if (ids.toSet().length != ids.length) {
      throw ArgumentError('template has duplicate indicator ids');
    }
    t.indicators.forEach(_checkOutputs);
    final error = t.panes.check(ids);
    if (error != null) throw ArgumentError('template panes: $error');
    _active
      ..clear()
      ..addAll(t.indicators.map(_Active.new));
    _active.forEach(_recompute);
    _replacePanes(t.panes);
    _keepChoice();
    _theme = t.theme;
    _chartType = t.chartType;
    _syncHeikinAshi();
    notifyListeners();
  }

  /// Throws [ArgumentError] if a fill names a plot or level that [x] lacks,
  /// or two plots with different shifts.
  static void _checkOutputs(Indicator x) {
    bool plot(int? i) => i == null || (i >= 0 && i < x.plots.length);
    bool level(int? i) => i == null || (i >= 0 && i < x.levels.length);
    for (final f in x.fills) {
      if (!plot(f.plotA) || !plot(f.plotB) || !level(f.levelB)) {
        throw ArgumentError(
            'indicator "${x.id}" has a fill outside its plots or levels');
      }
      final b = f.plotB;
      if (b != null && x.plots[f.plotA].shift != x.plots[b].shift) {
        throw ArgumentError(
            'indicator "${x.id}" has a fill between plots of different shift');
      }
    }
  }

  void _rebuildAll() {
    _priceRange.build(_bars.length, bars.low, bars.high);
    _closeRange.build(_bars.length, bars.close, bars.close);
    _syncHeikinAshi();
    _active.forEach(_recompute);
  }

  void _syncHeikinAshi() {
    if (_chartType != ChartType.heikinAshi) {
      _ha = null;
      return;
    }
    final ha = HeikinAshi(_bars);
    _ha = (bars: ha, range: RangeMinMax()..build(ha.length, ha.low, ha.high));
  }

  Duration? _guessInterval() {
    final n = _bars.length;
    if (n < 2) return null;
    var gap = double.infinity;
    for (var i = math.max(1, n - 50); i < n; i++) {
      gap = math.min(gap, _bars.time(i) - _bars.time(i - 1));
    }
    return Duration(milliseconds: gap.toInt());
  }

  void _recompute(_Active a) {
    final capacity = math.max(256, _bars.length * 2);
    final count = a.indicator.plots.length + a.indicator.hiddenCount;
    a.out = [for (var p = 0; p < count; p++) Float64List(capacity)];
    a.indicator.compute(bars, 0, a.out);
    for (var p = 0; p < a.ranges.length; p++) {
      final values = a.out[p];
      a.ranges[p].build(_bars.length, (i) => values[i], (i) => values[i]);
    }
  }

  void _update(_Active a, int i) {
    if (a.out.isNotEmpty && a.out.first.length <= i) return _recompute(a);
    a.indicator.compute(bars, i, a.out);
    for (var p = 0; p < a.ranges.length; p++) {
      a.ranges[p].set(i, a.out[p][i], a.out[p][i]);
    }
  }

  @override
  void dispose() {
    viewport.dispose();
    crosshair.dispose();
    markedTime.dispose();
    super.dispose();
  }
}

class _Active {
  _Active(this.indicator)
      : ranges = [for (final _ in indicator.plots) RangeMinMax()];

  final Indicator indicator;
  final List<RangeMinMax> ranges;
  List<Float64List> out = const [];
}
