import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'compare.dart';
import 'drawing_controls.dart';
import 'events.dart';
import 'replay.dart';

/// What a symbol is sold at (bid) and bought at (ask).
typedef BidAsk = ({double bid, double ask});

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
    forgetIndicators();
  }

  final int pricePrecision;
  final _all = BarSeries();

  /// The first [_shown] of [_all].
  late final _cut = CutBars(_all, 0);
  int _shown = 0;
  int? _replay;

  /// The bars, oldest first. Change them through the controller's methods.
  /// In a replay only those that ended by [replayTime]. With a [chartType] of
  /// bricks these are the bricks.
  BarData get bars => _bricks ?? timeBars;

  /// As [bars], but never bricks: those that they are made of.
  BarData get timeBars => _replay == null ? _all : _cut;

  /// How many [bars] there were when they were last counted: a change of the
  /// loaded ones shows in [bars] at once.
  int get _count => _bricks?.length ?? _shown;

  /// All bars that were given, also those a replay hides.
  BarData get loadedBars => _all;

  /// The moment this chart shows (UTC ms); null: live.
  int? get replayTime => _replay;

  /// How far the clock that the user reads is ahead of UTC at a time (both ms),
  /// for places with summer time: `PlaceClock.of('Europe/London')?.offset`.
  /// Null: `TradingChart.timeZoneOffset` at all times.
  int Function(int time)? get offsetAt => _offsetAt;
  int Function(int time)? _offsetAt;
  set offsetAt(int Function(int time)? value) {
    if (value == _offsetAt) return;
    _offsetAt = value;
    notifyListeners();
  }

  /// Where the bar that starts at a time ends (both UTC ms), for bars that
  /// are not all [interval] long, such as months. Set it before the bars.
  int Function(int start)? barEnd;

  /// The end of the bar that starts at [start] (both UTC ms).
  int endOf(int start) => barEnd?.call(start) ?? start + _step;

  /// The moment that shows one bar more; null: there is none.
  int? get nextReplayTime =>
      _shown < _all.length ? endOf(_all.time(_shown).toInt()) : null;

  /// The moment that shows one bar less; null: there is at most one.
  int? get previousReplayTime =>
      _shown < 2 ? null : endOf(_all.time(_shown - 2).toInt());

  /// Shows only the bars that ended by [time], as if it were that moment;
  /// null: all of them. Bars that are given meanwhile are kept, and show when
  /// their time comes. The view follows when the last bar is on the screen;
  /// [keepView]: never.
  void setReplayTime(int? time, {bool keepView = false}) {
    if (time == _replay) return;
    _replay = time;
    _reshape(_shown, keepView: keepView);
    notifyListeners();
  }

  final ValueNotifier<ChartViewport> viewport =
      ValueNotifier(const ChartViewport());

  /// Pointer position in the chart box (local pixels); null when hidden.
  final ValueNotifier<Offset?> crosshair = ValueNotifier(null);

  /// Marks the bar that starts at this time (UTC ms) with a line and its time
  /// label, while there is no [crosshair]: the moment another chart shows.
  /// After the last bar it marks the one to come that holds the time.
  final ValueNotifier<int?> markedTime = ValueNotifier(null);

  /// Marks this price in the main pane, as [markedTime] marks a moment.
  final ValueNotifier<double?> markedPrice = ValueNotifier(null);

  /// What the symbol is sold and bought at now, from the app. The chart then
  /// shows a line at the ask and the spread ([ChartTheme.showSpread]), not in
  /// a replay. Null, as at first: not known.
  final ValueNotifier<BidAsk?> bidAsk = ValueNotifier(null);

  /// What the chart marks above its time axis, from the app
  /// ([ChartTheme.showEvents]). Not on bricks and bars longer than a day.
  final ValueNotifier<List<ChartEvent>> events = ValueNotifier(const []);

  /// [bidAsk] when the chart shows it.
  BidAsk? get shownBidAsk =>
      theme.showSpread && replayTime == null ? bidAsk.value : null;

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

  /// Heikin Ashi bars, only while that type is on.
  HeikinAshi? _ha;

  ChartType _chartType = ChartType.candles;
  Duration? _interval;

  /// Only while the [chartType] is one of bricks.
  Bricks? _bricks;
  double? _brickSize, _usualSize;

  /// The size of the bricks of [ChartType.renko] and [ChartType.range], as a
  /// difference of prices. Null, as at first: [Bricks.usualSize] when the bars
  /// came. Throws [ArgumentError] for a size that is not above 0.
  double? get brickSize => _brickSize;
  set brickSize(double? value) {
    if (value == _brickSize) return;
    if (value != null && !(value > 0 && value.isFinite)) {
      throw ArgumentError.value(value, 'brickSize', 'must be above 0');
    }
    _keepPlace(() => _brickSize = value);
    notifyListeners();
  }

  /// Whether the legends have their buttons, such as for the settings of an
  /// indicator. Off while an app takes a picture of the chart.
  bool get legendButtons => _legendButtons;
  bool _legendButtons = true;
  set legendButtons(bool value) {
    if (value == _legendButtons) return;
    _legendButtons = value;
    notifyListeners();
  }

  /// The size that the bricks have; null: there are none.
  double? get brickSizeInUse => _bricks?.size;

  /// Bricks from here on can still vanish: the bar they come from runs.
  @internal
  int? get settledBricks =>
      _chartType == ChartType.renko ? _bricks?.settled : null;

  /// [change] of what bars there are; the view stays at its time.
  void _keepPlace(VoidCallback change) {
    final had = _bricks != null;
    final v = viewport.value, n = bars.length;
    final ends = n == 0 || v.rightIndex >= n - 1;
    final time = ends ? 0.0 : timeAt(v.rightIndex);
    change();
    _rebuildAll();
    if (n == 0 || (!had && _bricks == null)) return;
    viewport.value = ends
        ? v.followLast(bars.length)
        : ChartViewport(barSpacing: v.barSpacing, rightIndex: indexAt(time));
  }

  /// Low/high for autoscaling the main pane: the drawn bars' lows and highs,
  /// or their closes for the line family ([ChartType.fitsCloses]).
  RangeQuery get priceRange => _priceRange;
  final _priceRange = RangeMinMax();

  /// The bars the main pane draws: [bars], or Heikin Ashi bars for
  /// [ChartType.heikinAshi]. Indicators always read [bars].
  BarData get seriesBars => _ha ?? bars;

  ChartType get chartType => _chartType;
  set chartType(ChartType value) {
    if (value == _chartType) return;
    if (_chartType.isBricks || value.isBricks) {
      _keepPlace(() => _chartType = value);
    } else {
      _chartType = value;
      _syncSeries();
    }
    notifyListeners();
  }

  /// Length of one bar, for the countdown. When not set it is guessed: the
  /// smallest gap among the last 50 bars (null with fewer than 2 bars).
  /// Throws [ArgumentError] for zero or negative durations.
  Duration? get interval => _interval ?? _guessInterval();

  /// Whether each bar is a day or more: its label is a date.
  @internal
  bool get hasWholeDays =>
      (interval ?? Duration.zero).inHours >= 23; // guessed over a clock change
  set interval(Duration? value) {
    if (value != null && value <= Duration.zero) {
      throw ArgumentError.value(value, 'interval', 'must be > 0');
    }
    final days = hasWholeDays;
    _interval = value;
    if (_bricks != null && hasWholeDays != days) _rebuildAll();
    if (_replay != null) _reshape(_shown);
    notifyListeners();
  }

  final List<_Active> _active = [];
  int _epoch = 0;
  ChartTheme _theme;

  /// Another number after every change of what the chart shows, except the
  /// [viewport]: before anyone hears of it.
  @internal
  int get revision => _revision;
  int _revision = 0;

  @override
  void notifyListeners() {
    _revision++;
    super.notifyListeners();
  }

  /// Increments on every [setBars]: a new data set.
  int get epoch => _epoch;

  BarsKey? _shows;

  /// The symbol and timeframe of the bars, for indicators that read others
  /// ([Indicator.otherBars]). Set it before the bars; the bars that such
  /// indicators had are gone then. Null, as at first: not known.
  BarsKey? get shows => _shows;
  set shows(BarsKey? value) {
    if (value == _shows) return;
    _shows = value;
    for (final a in _active) {
      a.others = null;
      _recompute(a);
    }
    notifyListeners();
  }

  /// Gives indicator [id] the bars that it named in [Indicator.otherBars], in
  /// that order. They are read again on each change of the chart, not copied:
  /// after one of [others] changed, call this again with [from], the time of
  /// its first changed bar (UTC ms), to compute only from there on.
  void setOtherBars(String id, List<BarData> others, {int? from}) {
    final k = indexOfIndicator(id);
    if (k < 0) return;
    final a = _active[k]..others = others;
    if (from == null || bars.length < 2) {
      _recompute(a);
    } else {
      // A bar of a longer timeframe counts for all bars after its start. When
      // that is before the chart, the first bar keeps what it had: from 0 on
      // everything would be computed anew, with every price.
      _update(a, math.max(1, bars.countUntil(from) - 1));
    }
    notifyListeners();
  }

  double? _pip;

  /// Price of one pip of the symbol, such as 0.0001 for EURUSD. Drawings that
  /// measure then show pips too. Null, as at first: no pips. Throws
  /// [ArgumentError] for a size that is not above 0.
  double? get pip => _pip;
  set pip(double? value) {
    if (value == _pip) return;
    if (value != null && !(value > 0 && value.isFinite)) {
      throw ArgumentError.value(value, 'pip', 'must be above 0');
    }
    _pip = value;
    notifyListeners();
  }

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
    final before = {for (final p in _panes.panes) p.id};
    _closedPanes.addAll(before.difference(open));
    // A new pane has to be seen.
    if (!open.contains(_maximized) || !before.containsAll(open)) {
      _maximized = null;
    }
    _panes = next;
  }

  String? _maximized;
  bool _fullScreen = false;

  /// The pane that takes the whole chart, or null. It is not saved, and a new
  /// pane ends it.
  String? get maximizedPane => _maximized;

  /// Whether [maximizedPane] should have the whole screen, without the app's
  /// bars and panels.
  bool get fullScreen => _fullScreen && _maximized != null;

  /// Shows only pane [paneId]; null shows all of them again. Throws
  /// [ArgumentError] for an unknown id.
  void maximizePane(String? paneId, {bool fullScreen = false}) {
    if (paneId != null && !_panes.panes.any((p) => p.id == paneId)) {
      throw ArgumentError('unknown pane "$paneId"');
    }
    if (paneId == _maximized && fullScreen == _fullScreen) return;
    _maximized = paneId;
    _fullScreen = fullScreen;
    notifyListeners();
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
          Float64List.sublistView(values, 0, bars.length)
      ];

  /// What indicator [k] draws besides its plots, for bars [from] to [to].
  List<Shape> indicatorShapes(int k, PaneSpace space, int from, int to) {
    final a = _active[k];
    if (a.apart != null) return const [];
    return a.indicator.shapes(space, bars, a.out, from, to);
  }

  /// The colour that indicator [k] gives bar [i].
  int? barColorOf(int k, int i) => _active[k].apart != null
      ? null
      : _active[k].indicator.barColor(_active[k].out, i);

  RangeQuery plotRange(int k, int p) => _active[k].ranges[p];

  /// Replaces all bars and scrolls to the last one.
  void setBars(List<Bar> list) {
    _all.setAll(list);
    _epoch++;
    _usualSize = null;
    _cut.length = _shown = _cutOf(_all);
    _rebuildAll();
    viewport.value = viewport.value.followLast(bars.length);
    notifyListeners();
  }

  /// Adds older bars at the front; the view stays on the same bars.
  void prependBars(List<Bar> list) {
    if (list.isEmpty) return;
    _all.prepend(list);
    final before = _count, v = viewport.value;
    _cut.length = _shown = _cutOf(_all);
    _rebuildAll();
    viewport.value = _replay != null && before == 0
        ? v.followLast(bars.length)
        : ChartViewport(
            barSpacing: v.barSpacing,
            rightIndex: v.rightIndex + bars.length - before);
    notifyListeners();
  }

  /// Live update: a bar with the last bar's time replaces it, a newer one is
  /// appended. Throws [ArgumentError] for an older time.
  void updateLast(Bar bar) {
    final n = _all.length;
    final replaces = n > 0 && bar.time == _all.time(n - 1);
    replaces ? _all.updateLast(bar) : _all.append(bar);
    final from = replaces ? n - 1 : n;
    // Nothing that shows has changed.
    if (_replay != null && _shown <= from && _cutOf(_all) == _shown) return;
    _reshape(from);
    notifyListeners();
  }

  /// How many of [all] ended by the moment.
  int _cutOf(BarData all) {
    final t = _replay;
    if (t == null) return all.length;
    var lo = 0, hi = all.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      endOf(all.time(mid).toInt()) <= t ? lo = mid + 1 : hi = mid;
    }
    return lo;
  }

  /// After a change of the moment or of the bars from [from] on.
  void _reshape(int from, {bool keepView = false}) {
    final shown = _shown, count = _count, now = _cutOf(_all);
    _cut.length = _shown = now;
    _revision++;
    if (_bricks case final bricks?) {
      // Bricks can vanish, but then more than the last one has changed.
      final changed = bricks.update();
      if (changed >= count - 1 && bricks.length >= count) {
        _advance(changed, from: math.min(from, shown));
      } else {
        _rebuildAll();
      }
    } else if (now < shown && from >= now) {
      // Fewer of the same bars: what was counted for them still holds.
      _ha?.update();
      for (final a in _active) {
        if (a.indicator.rewrites) _recompute(a);
      }
    } else if (now >= shown && from >= shown - 1) {
      _advance(math.min(from, shown));
    } else {
      _rebuildAll();
    }
    _follow(count, bars.length, keepView: keepView);
  }

  /// There were [before] bars and are [now].
  void _follow(int before, int now, {required bool keepView}) {
    if (keepView || now == before) return;
    final v = viewport.value;
    if (before > 0 && v.rightIndex >= before - 1) {
      viewport.value = ChartViewport(
          barSpacing: v.barSpacing, rightIndex: v.rightIndex + now - before);
    } else if (before == 0 || v.rightIndex > now - 1) {
      viewport.value = v.followLast(now);
    }
  }

  /// Computes the shown bars from [from] on, which is at most one before the
  /// first new one. With bricks [first] is one of them, and [from] the first
  /// changed bar of time.
  void _advance(int first, {int? from}) {
    final n = _bricks?.length ?? _shown;
    if (first >= n) return;
    final b = seriesBars, closes = _chartType.fitsCloses;
    for (var i = first; i < n; i++) {
      if (_ha case final ha?) {
        // It takes one new bar at a time.
        _cut.length = i + 1;
        ha.update();
      }
      _priceRange.set(
          i, closes ? b.close(i) : b.low(i), closes ? b.close(i) : b.high(i));
    }
    for (final a in _active) {
      _update(a, a.apart == null ? first : from!);
    }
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
    _replacePanes(_panes.withIndicator(indicator.id,
        pane: toNew ? null : pane ?? PaneLayout.mainId, usedIds: _closedPanes));
    final a = _activate(indicator);
    _active.add(a);
    _recompute(a);
    final held = _hold(indicator.id);
    record(UndoStep(() => _takeOut(held), () => _putBack(held), held));
    notifyListeners();
  }

  /// Removes indicator [id]; its pane closes if it was the last one there.
  /// [undo] brings it back.
  void removeIndicator(String id) {
    if (indexOfIndicator(id) < 0) return;
    final held = _hold(id);
    record(UndoStep(() => _putBack(held), () => _takeOut(held), held));
    _takeOut(held);
  }

  _Held _hold(String id) => _Held(indicatorAt(indexOfIndicator(id)));

  void _takeOut(_Held held) {
    final id = held.indicator.id, k = indexOfIndicator(id);
    if (k < 0) return;
    held
      ..place = k
      ..paneAt = _panes.panes.indexWhere((p) => p.indicatorIds.contains(id))
      ..pane = _panes.paneOf(id);
    _active.removeAt(k).close();
    _replacePanes(_panes.without(id));
    notifyListeners();
  }

  void _putBack(_Held held) {
    final id = held.indicator.id, was = held.pane;
    if (was == null || indexOfIndicator(id) >= 0) return;
    final panes = [..._panes.panes];
    final at = panes.indexWhere((p) => p.id == was.id);
    final hidden = was.hidden.contains(id);
    if (at < 0) {
      panes.insert(math.min(held.paneAt, panes.length),
          was.copyWith(indicatorIds: [id], hidden: {if (hidden) id}));
    } else {
      final p = panes[at], ids = [...p.indicatorIds];
      ids.insert(math.min(was.indicatorIds.indexOf(id), ids.length), id);
      panes[at] =
          p.copyWith(indicatorIds: ids, hidden: {...p.hidden, if (hidden) id});
    }
    _replacePanes(PaneLayout(panes));
    final a = _activate(held.indicator);
    _active.insert(math.min(held.place, _active.length), a);
    _recompute(a);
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
    final a = _activate(next);
    _recompute(a);
    _active[k].close();
    _active[k] = a;
    _panes = _panes.renamed(id, next.id);
    for (final h in held.whereType<_Held>().toSet()) {
      if (h.indicator.id == id) h.rename(next);
    }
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

  /// Makes the price axes of all panes automatic again: for other bars, which
  /// would be off a scale that the user moved. Locked ones stay, that of the
  /// main pane only with [sameSymbol]: other symbols have other prices.
  void fitScales({bool sameSymbol = false}) {
    final moved = [
      for (final p in _panes.panes)
        if (!p.scale.auto &&
            !(p.scale.locked && (sameSymbol || p.id != PaneLayout.mainId)))
          p
    ];
    if (moved.isEmpty) return;
    for (final p in moved) {
      _panes = _panes.withScale(p.id, p.scale.automatic);
    }
    notifyListeners();
  }

  Comparison _comparison = const Comparison();
  final _compared = <String, BarSeries>{};

  /// The symbols compared with this one. Every change makes another object,
  /// new bars do not.
  Comparison get comparison => _comparison;

  /// Compares with [s]: a line over the main pane, without bars yet. The
  /// first one makes a linear or logarithmic scale percent, until the last
  /// one is removed or another scale is chosen, and it unlocks. Throws [ArgumentError] for an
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
    } else if (scale.locked) {
      _setMainMode(scale.mode); // room for the new line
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

  /// The bars of compared series [id], in a replay those that ended by
  /// [replayTime]. Throws [ArgumentError] for an unknown one, as all methods
  /// below.
  BarData comparedBars(String id) {
    final own = _barsOf(id);
    return _replay == null ? own : CutBars(own, _cutOf(own));
  }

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
    // Its time has not come.
    if (_replay != null && _cutOf(own) < own.length) return;
    notifyListeners();
  }

  /// The closes of compared series [id] at this chart's bars, for the
  /// painters; see [closesAt].
  @internal
  double Function(int i) comparedCloses(String id, int first) =>
      closesAt(bars, comparedBars(id), _step.toDouble(), first);

  /// Index of the last bar that starts at or before [time]; -1: none.
  int barBefore(num time) => bars.countUntil(time) - 1;

  /// Index of the bar under the [crosshair]; null when it is hidden or not
  /// over the bars.
  int? get crosshairBar {
    final x = crosshair.value?.dx, width = _plotWidth;
    if (x == null || width == null || x < 0 || x >= width || bars.isEmpty) {
      return null;
    }
    return viewport.value.xToIndex(x, width).round().clamp(0, bars.length - 1);
  }

  /// When the bar under the [crosshair] starts (UTC ms), also one that comes
  /// after the last; null when it is hidden or not over the bars.
  int? get crosshairTime {
    final x = crosshair.value?.dx, width = _plotWidth;
    if (x == null || width == null || x < 0 || x >= width || bars.isEmpty) {
      return null;
    }
    return timeOf(placeAt(x, width));
  }

  /// The bar at [x] of a plot of this [width], or the place of one that comes
  /// after the last. Of bricks nobody knows when the next one comes.
  @internal
  int placeAt(double x, double width) {
    final i = math.max(0, viewport.value.xToIndex(x, width).round());
    return chartType.isBricks ? math.min(i, bars.length - 1) : i;
  }

  /// When the bar at [place] starts, see [placeAt].
  @internal
  int timeOf(int place) {
    final last = bars.length - 1;
    var time = bars.time(math.min(place, last)).toInt();
    for (var i = last; i < place; i++) {
      time = endOf(time);
    }
    return time;
  }

  /// The price under the [crosshair]; null when it is hidden or not over the
  /// main pane.
  double? get crosshairPrice => switch (crosshair.value) {
        null => null,
        final at => priceAt?.call(at),
      };

  /// Set by the chart that shows this controller.
  @internal
  double? Function(Offset position)? priceAt;

  /// [d] with its anchors where this chart draws them: on the bars that made
  /// the high or low of a longer bar it was drawn on ([Drawing.onBars]).
  Drawing drawnAt(Drawing d) => d.anchorBars.isEmpty || _chartType.isBricks
      ? d
      : d.onBars(bars, _step.toDouble());

  int get _step => (interval ?? const Duration(minutes: 1)).inMilliseconds;

  /// The time (UTC ms) at a place on the X axis: `i` is where bar `i` starts.
  /// Between two bars in proportion, outside them in steps of [interval].
  /// Throws [StateError] without bars.
  double timeAt(double index) {
    if (bars.isEmpty) throw StateError('no bars');
    return bars.timeAt(index, _step.toDouble());
  }

  /// The inverse of [timeAt].
  double indexAt(double time) {
    if (bars.isEmpty) throw StateError('no bars');
    return bars.indexAt(time, _step.toDouble());
  }

  /// The times (UTC ms) at the edges of the plot. Null without bars and while
  /// no chart shows them.
  ({double from, double to})? get visibleTimes {
    final width = _plotWidth, v = viewport.value;
    if (bars.isEmpty || width == null || width <= 0) return null;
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
    if (bars.isEmpty || w == null || w <= 0 || !(from < to)) return;
    final spacing = w / (indexAt(to) - indexAt(from));
    // At least 4 bars wide: fewer would push the right edge back.
    final most = math.max(ChartViewport.minBarSpacing,
        math.min(w / 4, ChartViewport.maxBarSpacing));
    _show(spacing.clamp(ChartViewport.minBarSpacing, most).toDouble(), to, w);
  }

  void _show(double spacing, double to, double? width) {
    if (bars.isEmpty) return;
    final v = ChartViewport(barSpacing: spacing, rightIndex: indexAt(to) - 1);
    final w = _plotWidth ?? width;
    viewport.value = w == null ? v : v.clamp(bars.length, w);
  }

  void scrollToLast() =>
      viewport.value = viewport.value.followLast(bars.length);

  ChartTemplate get template => ChartTemplate(
      theme: _theme,
      indicators: [for (final a in _active) a.indicator],
      panes: _panes,
      chartType: _chartType,
      brickSize: _brickSize);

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
    final others = {for (final a in _active) a.indicator: a.others};
    for (final a in _active) {
      a.close();
    }
    _active
      ..clear()
      ..addAll([
        for (final x in t.indicators) _activate(x)..others = others[x],
      ]);
    _keepPlace(() {
      _chartType = t.chartType;
      _brickSize = t.brickSize;
    });
    _replacePanes(t.panes);
    forgetIndicators();
    _keepChoice();
    _theme = t.theme;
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
    _revision++;
    _syncSeries();
    _active.forEach(_recompute);
  }

  /// The drawn bars and their range, after a change of the bars or the type.
  void _syncSeries() {
    _ha = _chartType == ChartType.heikinAshi ? HeikinAshi(_cut) : null;
    _bricks = _chartType.isBricks
        ? Bricks(_cut, _chartType,
            size: _brickSize ?? _usual(), days: hasWholeDays)
        : null;
    final b = seriesBars, closes = _chartType.fitsCloses;
    _priceRange.build(
        b.length, closes ? b.close : b.low, closes ? b.close : b.high);
  }

  /// Of the bars that came first: older ones and new prices do not change it.
  double _usual() {
    if (_usualSize case final size?) return size;
    final size = Bricks.usualSize(_all);
    // With fewer bars it is only a guess.
    if (_all.length > 14) _usualSize = size;
    return size;
  }

  Duration? _guessInterval() {
    final n = _all.length;
    if (n < 2) return null;
    var gap = double.infinity;
    for (var i = math.max(1, n - 50); i < n; i++) {
      gap = math.min(gap, _all.time(i) - _all.time(i - 1));
    }
    return Duration(milliseconds: gap.toInt());
  }

  _Active _activate(Indicator x) {
    final a = _Active(x);
    a.changes = x.changes?.listen((_) {
      _recompute(a);
      notifyListeners();
    });
    return a;
  }

  void _compute(_Active a, int from) {
    final x = a.indicator, shows = _shows;
    final others = a.others ??= [
      if (shows != null)
        for (final _ in x.otherBars(shows)) BarSeries(),
    ];
    x.computeWith(a.apart == null ? bars : timeBars, from, a.apart ?? a.out,
        shows, others);
  }

  void _recompute(_Active a) {
    final plots = a.indicator.plots.length;
    List<Float64List> room(int bars, int count) =>
        [for (var p = 0; p < count; p++) Float64List(math.max(256, bars * 2))];
    a.out = room(bars.length, plots + a.indicator.hiddenCount);
    a.apart = null;
    if (_bricks != null && a.indicator.needsTime) {
      for (final o in a.out) {
        o.fillRange(0, o.length, double.nan);
      }
      a.apart = room(_shown, plots + a.indicator.hiddenCount);
    }
    _compute(a, 0);
    _measure(a);
  }

  /// The ranges of all values of [a].
  void _measure(_Active a) {
    for (var p = 0; p < a.ranges.length; p++) {
      final values = a.out[p];
      a.ranges[p].build(bars.length, (i) => values[i], (i) => values[i]);
    }
  }

  /// Computes [a] from bar [from] on.
  void _update(_Active a, int from) {
    final n = bars.length;
    bool full(List<Float64List> out, int n) =>
        out.isNotEmpty && out.first.length < n;
    if (full(a.out, n) || full(a.apart ?? const [], _shown)) {
      return _recompute(a);
    }
    _compute(a, from);
    if (a.apart != null) return;
    // Old bars can have changed too.
    if (a.indicator.rewrites) return _measure(a);
    for (var p = 0; p < a.ranges.length; p++) {
      final values = a.out[p];
      for (var i = from; i < n; i++) {
        a.ranges[p].set(i, values[i], values[i]);
      }
    }
  }

  @override
  void dispose() {
    for (final a in _active) {
      a.close();
    }
    viewport.dispose();
    crosshair.dispose();
    markedTime.dispose();
    markedPrice.dispose();
    bidAsk.dispose();
    events.dispose();
    super.dispose();
  }
}

class _Active {
  _Active(this.indicator)
      : ranges = [for (final _ in indicator.plots) RangeMinMax()];

  final Indicator indicator;
  final List<RangeMinMax> ranges;
  List<Float64List> out = const [];

  /// The values at the bars of time, of one that needs them on a chart of
  /// bricks. Then [out] is empty.
  List<Float64List>? apart;

  /// What [Indicator.otherBars] named. Null: not made yet.
  List<BarData>? others;
  StreamSubscription<void>? changes;

  void close() => changes?.cancel();
}

/// An indicator that undo or redo can put back, and where it was.
final class _Held {
  _Held(this.indicator);
  Indicator indicator;
  int place = 0, paneAt = 0;
  Pane? pane;

  void rename(Indicator next) {
    final p = pane, id = indicator.id;
    String swap(String x) => x == id ? next.id : x;
    pane = p?.copyWith(
        indicatorIds: [for (final x in p.indicatorIds) swap(x)],
        hidden: {for (final x in p.hidden) swap(x)});
    indicator = next;
  }
}
