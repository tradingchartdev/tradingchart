import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../basics.dart';
import '../chart_area.dart';
import '../chart_settings.dart';
import '../icons.dart';
import '../scaffold.dart';
import '../time_zones.dart';
import '../tools.dart';
import '../ui_select.dart';
import '../ui_theme.dart';
import 'cell.dart';
import 'compare.dart';
import 'drawings.dart';
import 'layout.dart';
import 'layout_panel.dart';
import 'loader.dart';
import 'replay.dart';
import 'replay_bar.dart';
import 'split_view.dart';
import 'state.dart';
import 'storage.dart';
import 'symbol_search.dart';
import 'symbol_wheel.dart';
import 'sync.dart';
import 'timeframes.dart';
import 'watchlist.dart';

/// What an app shows over a chart: [symbol] is what it is about, null until
/// that is known.
typedef ChartOverlayBuilder = Widget Function(
    BuildContext context, TradingChartController chart, SymbolInfo? symbol);

/// A complete trading screen for a [SymbolSource]: up to
/// [ChartLayout.maxCharts] charts, symbol search, watchlists and timeframes.
/// It loads the bars, follows live prices and keeps what the user sets up in
/// a [TerminalStorage].
class TradingTerminal extends StatefulWidget {
  const TradingTerminal({
    super.key,
    required this.source,
    this.storage,
    this.controller,
    this.initialSymbol,
    this.initialTimeframe,
    this.initialWatchlists,
    this.initialLayout,
    this.families = toolFamilies,
    this.indicators,
    this.registry,
    this.translate,
    this.actions = const [],
    this.timeZoneOffset = Duration.zero,
    this.clock = DateTime.now,
    this.logoBuilder,
    this.chartOverlay,
    this.onError,
  });

  /// Keep it in a field: another one starts again with its symbols. The
  /// user's lists and settings stay.
  final SymbolSource source;

  /// Default: a [MemoryStorage]. Read once, at the start.
  final TerminalStorage? storage;

  /// For the first chart. Read once, at the start. The app disposes it.
  /// Default: one of its own. Tools that are registered on it work in all
  /// charts.
  final TradingChartController? controller;

  /// Id of the first symbol, while nothing is saved. Default: the first one
  /// of the list, or of the source.
  final String? initialSymbol;
  final Timeframe? initialTimeframe;

  /// Default: one empty list. A symbol or section that is in a list twice
  /// counts once.
  final List<Watchlist>? initialWatchlists;

  /// Default: one chart. More of them start as copies of the first. Phones and
  /// tablets show 3 at most.
  final ChartLayout? initialLayout;

  // As in TradingChartScaffold.
  final List<ToolFamily> families;
  final List<IndicatorEntry>? indicators;
  final IndicatorRegistry? registry;
  final String Function(String english)? translate;
  final List<Widget> actions;
  final Duration timeZoneOffset;
  final DateTime Function() clock;

  /// Pictures for symbols. Default: their first letter.
  final LogoBuilder? logoBuilder;

  /// The app's own things over every chart, such as buttons or a logo, clear
  /// of its axes. Where it is empty the chart gets the touches: place them
  /// with a [Stack] or [Align]. The [ChartTopBar] has room in [actions].
  final ChartOverlayBuilder? chartOverlay;

  /// Hears of failed requests, broken streams and saved data that could not
  /// be read or written. The user sees what matters to them. Default: they
  /// are printed in debug mode.
  final void Function(Object error, StackTrace stack)? onError;

  @override
  State<TradingTerminal> createState() => _TradingTerminalState();
}

class _TradingTerminalState extends State<TradingTerminal> {
  /// The first chart's; it is there before anything is read.
  late final _c = widget.controller ?? TradingChartController();
  late final _saver = StateSaver(widget.storage ?? MemoryStorage(), _report);
  late final AppLifecycleListener _app;

  /// Null until the saved one is read.
  TerminalState? _state;

  /// One for every place of the layout, once [_state] is there.
  final _cells = <ChartCell>[];
  ChartCell get _active => _cells[_state!.active];
  bool _phone = false;

  /// In a narrow window more than 3 charts take turns.
  bool get _turns => _phone && _cells.length > 3;

  /// Those the user sees: one when they take turns or it is maximized.
  List<ChartCell> get _shown =>
      _turns || _state!.maximized ? [_active] : _cells;

  /// Symbols by id, for the recent ones.
  final _infos = <String, SymbolInfo>{};

  /// Drawings on the price by symbol id, and those in indicator panes by
  /// chart and symbol id. Also those that are not written yet.
  final _price = <String, DrawingSet>{};
  final _panes = <(int, String), DrawingSet>{};

  /// Drawings that are being read, by their key.
  final _reading = <String, Future<void>>{};

  /// Below the scaffold's theme, where panels can be opened.
  final _inside = GlobalKey();

  // It outlives the widget: the last writes may fail later.
  late void Function(Object, StackTrace)? _onError = widget.onError;
  void _report(Object e, StackTrace s) {
    final onError = _onError;
    onError == null ? debugPrint('tradingchart: $e') : onError(e, s);
  }

  @override
  void initState() {
    super.initState();
    _own = _c.theme;
    _app = AppLifecycleListener(
        onHide: () {
          _replay.pause();
          _saver.flush();
        },
        onDetach: _saver.flush,
        onShow: () {
          for (final c in _cells) {
            c.loader.refresh();
            c.feed.refresh();
          }
        });
    _read();
  }

  late final _replay = Replay(
      cells: () => _cells,
      active: () => _active,
      clock: () => widget.clock(),
      speed: const Duration(seconds: 1))
    ..addListener(_replayChanged);

  /// Whether its bar shows, and whether a press picks a bar.
  (bool, bool) _replaying = (false, false);

  /// Runs with every step, which must not build the charts again.
  void _replayChanged() {
    final ms = _replay.speed.inMilliseconds;
    if (ms != _state?.replaySpeed) _set(_state!.copyWith(replaySpeed: ms));
    final now = (_replay.on, _replay.picking);
    if (now != _replaying) setState(() => _replaying = now);
  }

  void _toggleReplay() {
    if (_replay.on) return _replay.stop();
    _replay.pick();
    _active.controller.focus(); // for Escape
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _phone = uiIsPhone(context);
    _afterBuild(_startShown);
  }

  /// The chart may not hear of things while the terminal builds.
  void _afterBuild(VoidCallback f) => scheduleMicrotask(() {
        if (mounted && _state != null) f();
      });

  ChartLoader _newLoader(TradingChartController c) =>
      ChartLoader(source: widget.source, controller: c, onError: _report)
        ..addListener(() => setState(() {}));

  CompareFeed _newFeed(TradingChartController c, ChartLoader main) =>
      CompareFeed(
          source: widget.source,
          controller: c,
          main: main,
          infos: _infos,
          translate: (s) => widget.translate?.call(s) ?? s,
          onError: _report);

  @override
  void didUpdateWidget(TradingTerminal old) {
    super.didUpdateWidget(old);
    _onError = widget.onError;
    if (old.source == widget.source) return;
    _infos.clear();
    _finding = false;
    for (final c in _cells) {
      _sync.detach(c);
      c.feed.dispose();
      c.loader.dispose();
      c
        ..run += 1
        ..loader = _newLoader(c.controller)
        ..feed = _newFeed(c.controller, c.loader)
        ..drawn = null
        ..started = false;
      _sync.attach(c);
    }
    if (_state != null) _sync.lead(_active);
    _afterBuild(() {
      _replay.stop();
      for (final c in _cells) {
        _replay
          ..detach(c)
          ..attach(c); // to its new loader
        c.controller
          ..setBars(const [])
          ..setDrawings(const DrawingSet());
      }
      _startShown();
    });
  }

  @override
  void dispose() {
    _saver.flush();
    _app.dispose();
    _replay
      ..removeListener(_replayChanged)
      ..dispose();
    for (final c in _cells) {
      _stop(c);
      if (c.controller != _c) c.controller.dispose();
    }
    if (widget.controller == null) _c.dispose();
    super.dispose();
  }

  // Charts.

  /// Adds the chart for the next place, as it was saved. False if its look
  /// could not be used.
  bool _addCell(TerminalState state) {
    final i = _cells.length;
    final controller = i == 0
        ? _c
        : (TradingChartController(theme: _c.theme)
          ..drawingTools = _c.drawingTools);
    // A chart that was never set up looks like the first one.
    final template =
        state.charts[i].template ?? (i == 0 ? null : _c.template.toJson());
    var ok = true;
    if (template != null) {
      try {
        controller.applyTemplate(ChartTemplate.fromJson(
            template, widget.registry ?? IndicatorRegistry(catalogFactories)));
      } catch (e, s) {
        // Such as an indicator the app no longer has.
        _report(e, s);
        ok = false;
      }
    }
    // Before anything is loaded: what is saved next comes from here.
    final compare = state.charts[i].compare;
    if (compare.series.isNotEmpty) controller.setComparison(compare);
    final loader = _newLoader(controller);
    final cell = ChartCell(i, controller, loader, _newFeed(controller, loader));
    controller.addListener(_listeners[cell] = () => _lookChanged(cell));
    _cells.add(cell);
    _sync.attach(cell);
    _replay.attach(cell);
    return ok;
  }

  final _listeners = <ChartCell, VoidCallback>{};
  final _sync = ChartSync();

  /// Nothing answers into [c] any more.
  void _stop(ChartCell c) {
    c.run++;
    _sync.detach(c);
    _replay.detach(c);
    c.feed.dispose();
    c.loader.dispose();
    c.controller.removeListener(_listeners.remove(c)!);
  }

  /// Opens the symbols of charts that are seen for the first time.
  void _startShown() {
    final fresh = [
      for (final c in _shown)
        if (!c.started) c..started = true
    ];
    if (fresh.isNotEmpty) _first(fresh);
  }

  void _setLayout(ChartLayout layout) {
    _bigger = null;
    var state = _withLooks().withLayout(layout);
    final sync = state.sync, chart = state.chart;
    // Charts that come back take what all have in common.
    for (var i = 0; i < layout.count; i++) {
      final c = state.charts[i];
      state = state.withChart(
          i,
          c.copyWith(
              symbol: sync.symbol ? chart.symbol : null,
              timeframe: sync.interval ? chart.timeframe : null));
    }
    final theme = _active.controller.theme;
    while (_cells.length > layout.count) {
      final c = _cells.removeLast();
      _stop(c);
      // Its chart is on the screen until the next frame.
      WidgetsBinding.instance
          .addPostFrameCallback((_) => c.controller.dispose());
    }
    var ok = true;
    while (_cells.length < layout.count) {
      ok = _addCell(state) && ok;
      _cells.last.controller.theme = theme;
    }
    if (!ok) _saver.backUp('terminal');
    _set(state);
    _sync.lead(_active);
    _startShown();
  }

  /// Makes chart [i] the one the buttons are about. A chosen tool goes along.
  void _activate(int i, {bool focus = false}) {
    if (i == _state!.active) return;
    final from = _active.controller, to = _cells[i].controller;
    final tool = from.activeTool;
    from
      ..crosshair.value = null // one of a long press
      ..cancelDrawing()
      ..select(null);
    to
      ..magnet = from.magnet
      ..stayInDrawingMode = from.stayInDrawingMode;
    if (tool != null) to.startDrawing(tool);
    _set(_state!.copyWith(active: i));
    _sync.lead(_active);
    _startShown();
    if (focus) {
      WidgetsBinding.instance.addPostFrameCallback((_) => to.focus());
    }
  }

  void _setSync(SyncSwitches next) {
    final old = _state!.sync;
    _set(_state!.copyWith(sync: next));
    _sync.switchTo(next, _active);
    if (next.symbol && !old.symbol) {
      if (_infos[_state!.symbol] case final s?) _pick(s);
    }
    if (next.interval && !old.interval) {
      if (_state!.timeframe case final t?) _pickTimeframe(t);
    }
  }

  // Saving.

  /// Tries a few times: storage can be busy for a moment.
  Future<T?> _load<T>(String key, T Function(Object? json) parse) async {
    var value = await _saver.load(key, parse);
    for (var ms = 200; ms <= 800 && _saver.isUnread(key); ms *= 2) {
      await Future<void>.delayed(Duration(milliseconds: ms));
      if (!mounted) return null;
      value = await _saver.load(key, parse);
    }
    return value;
  }

  Future<void> _read() async {
    final saved = await _load(
        'terminal', (json) => TerminalState.fromJson(json, onError: _report));
    if (!mounted) return;
    final lists = widget.initialWatchlists ?? const [];
    var state = saved ??
        TerminalState(
            watchlists: lists.isEmpty
                ? const [Watchlist('Watchlist')]
                : [for (final l in lists) Watchlist.fromJson(l.toJson())],
            layout: widget.initialLayout,
            charts: [
              ChartSetup(
                  symbol: widget.initialSymbol,
                  timeframe: widget.initialTimeframe)
            ]);
    if (state.layout.count > maxChartsHere) {
      // Such as from a computer. The other charts stay in the state.
      _bigger = state;
      state = state.withLayout(ChartLayout.menu[maxChartsHere]!.first);
    }
    var ok = true;
    for (var i = 0; i < state.layout.count; i++) {
      ok = _addCell(state) && ok;
    }
    for (final c in _cells) {
      c.controller.theme = _cells[state.active].controller.theme;
    }
    if (!ok) {
      await _saver.backUp('terminal');
      if (!mounted) return;
    }
    setState(() => _state = state);
    _replay.speed = Duration(milliseconds: state.replaySpeed);
    _sync.switchTo(state.sync, _active);
    _startShown();
  }

  /// With the charts as they look now.
  TerminalState _withLooks() => _state!.copyWith(charts: [
        for (final (i, c) in _state!.charts.indexed)
          i < _cells.length
              ? c.copyWith(
                  template: _cells[i].controller.template.toJson(),
                  compare: _cells[i].controller.comparison)
              : c
      ]);

  /// The saved state, while its layout has too many charts for this device.
  /// The layout stays saved until the user picks one here.
  TerminalState? _bigger;

  void _save() => _saver.save('terminal', () {
        final s = _withLooks(), b = _bigger;
        return b == null
            ? s
            : s.copyWith(
                layout: b.layout, active: b.active, maximized: b.maximized);
      });

  void _set(TerminalState s) {
    setState(() => _state = s);
    _save();
  }

  /// Runs with every price, so it only compares.
  void _lookChanged(ChartCell c) {
    final a = c.look, b = c.controller.template;
    var same = identical(a.panes, b.panes) &&
        a.chartType == b.chartType &&
        a.theme == b.theme &&
        a.indicators.length == b.indicators.length;
    for (var i = 0; same && i < a.indicators.length; i++) {
      same = identical(a.indicators[i], b.indicators[i]);
    }
    final was = c.comparison, now = c.controller.comparison;
    if (!identical(was, now)) {
      c.comparison = now;
      // Names and notes are not saved.
      same = same && jsonEncode(was.toJson()) == jsonEncode(now.toJson());
    }
    if (same) return;
    c.look = b;
    if (_state == null) return;
    // The app set the other look by itself, not the user and not another
    // chart: its background tells which one is on.
    final dark = isDarkLook(b.theme);
    if (!_choosing &&
        a.theme != b.theme &&
        dark == !(_state!.dark ?? dark) &&
        !_cells.any((o) => o != c && o.look.theme == b.theme)) {
      _set(_state!.copyWith(otherLook: a.theme, dark: dark));
    }
    for (final other in _cells) {
      other.controller.theme = b.theme;
    }
    _save();
  }

  // Settings.

  /// The app's own colours, before a saved look is applied.
  late final ChartTheme _own;

  /// The user changes the look here.
  bool _choosing = false;

  bool get _isDark => _state!.dark ?? isDarkLook(_active.controller.theme);

  /// What "Reset to default" brings: the app's colours in its own mode.
  ChartTheme _defaultLook(bool dark) => isDarkLook(_own) == dark
      ? _own
      : dark
          ? ChartTheme.dark
          : ChartTheme.light;

  void _switchLook() {
    final dark = !_isDark, c = _active.controller;
    final next = _state!.otherLook ?? _defaultLook(dark);
    _set(_state!.copyWith(otherLook: c.theme, dark: dark));
    _choosing = true;
    c.theme = next; // the others follow
    _choosing = false;
  }

  /// For labels and dates everywhere.
  Duration get _offset =>
      timeZoneOf(_state!.timeZone, widget.clock()) ?? widget.timeZoneOffset;

  void _settings() {
    final dark = _isDark;
    // From now on the background does not tell any more.
    if (_state!.dark == null) _set(_state!.copyWith(dark: dark));
    _choosing = true;
    showChartSettings(_inside.currentContext!,
            controller: _active.controller,
            defaults: _defaultLook(dark),
            timeZone: _state!.timeZone,
            onTimeZone: (zone) => _set(_state!.copyWith(timeZone: zone)))
        .whenComplete(() => _choosing = false);
  }

  // Drawings.

  /// Reads [key], once at a time, and shows what comes in the charts of [id],
  /// or in chart [only] of them.
  Future<void> _readDrawings(
          String key, String id, void Function(DrawingSet) add, {int? only}) =>
      _reading[key] ??=
          _load(key, (json) => DrawingSet.fromJson(json, _c.drawingTools))
              .then((all) {
        if (all == null || !mounted) return;
        add(all);
        for (final c in _cells) {
          if (c.drawn == id && (only ?? c.index) == c.index) {
            c.controller.setDrawings(_drawingsOf(c.index, id));
          }
        }
      }).whenComplete(() {
        _reading.remove(key); // not returned: it would wait for itself
      });

  /// What is saved, and what was drawn before it could be read.
  static DrawingSet _joined(DrawingSet saved, DrawingSet? drawn) =>
      drawn == null ? saved : joinDrawings(saved, drawn);

  /// Reads what chart [c] shows of symbol [id], unless it is there.
  Future<void> _needDrawings(ChartCell c, String id) {
    final key = 'drawings/$id', own = 'paneDrawings/${c.index}/$id';
    return Future.wait([
      if (!_price.containsKey(id) || _saver.isUnread(key))
        _readDrawings(key, id, (all) {
          final parts = splitDrawings(all);
          if (_price.containsKey(id)) {
            _saver.save(key, () => _drawingsOf(0, id).toJson());
          }
          _price[id] = _joined(parts.price, _price[id]);
          _panes[(0, id)] = _joined(parts.panes, _panes[(0, id)]);
        }),
      if (c.index > 0 &&
          (!_panes.containsKey((c.index, id)) || _saver.isUnread(own)))
        _readDrawings(own, id, (all) {
          final at = (c.index, id);
          if (_panes.containsKey(at)) {
            _saver.save(own, () => _panes[at]!.toJson());
          }
          _panes[at] = _joined(splitDrawings(all).panes, _panes[at]);
        }, only: c.index),
    ]);
  }

  DrawingSet _drawingsOf(int chart, String id) => joinDrawings(
      _price[id] ?? const DrawingSet(),
      _panes[(chart, id)] ?? const DrawingSet());

  static bool _same(DrawingSet a, DrawingSet b) {
    final x = a.drawings, y = b.drawings;
    var same = x.length == y.length;
    for (var i = 0; same && i < x.length; i++) {
      same = identical(x[i], y[i]);
    }
    return same;
  }

  void _drawingsChanged(ChartCell c, DrawingSet set) {
    final id = c.drawn;
    if (id == null) return;
    final before = splitDrawings(_drawingsOf(c.index, id));
    final now = splitDrawings(set);
    _price[id] = now.price;
    _panes[(c.index, id)] = now.panes;
    final shared = !_same(before.price, now.price);
    if (shared || c.index == 0) {
      _saver.save('drawings/$id', () => _drawingsOf(0, id).toJson());
    }
    if (c.index > 0 && !_same(before.panes, now.panes)) {
      _saver.save(
          'paneDrawings/${c.index}/$id', () => _panes[(c.index, id)]!.toJson());
    }
    if (!shared) return;
    for (final other in _cells) {
      if (other != c && other.drawn == id) {
        other.controller.setDrawings(_drawingsOf(other.index, id));
      }
    }
  }

  // Symbols.

  /// Opens the symbols of [cells]. For one the source does not know: the
  /// first one of the list, or else of the source.
  Future<void> _first(List<ChartCell> cells) async {
    final source = widget.source, state = _state!;
    final runs = {for (final c in cells) c: ++c.run};
    List<ChartCell> live() => [
          for (final c in cells)
            if (c.run == runs[c]) c
        ];
    String? wanted(ChartCell c) => _state!.charts[c.index].symbol;
    setState(() {
      for (final c in cells) {
        c.noSymbol = LoadStatus.loading;
      }
    });
    try {
      final ids = {
        for (final c in cells)
          if (wanted(c) case final id?) id,
        ...state.recent
      };
      final found = await source.lookup(ids.toList());
      if (live().isEmpty) return;
      for (final s in found) {
        _infos[s.id] = s;
      }
      SymbolInfo? other;
      if (live().any((c) => _infos[wanted(c)] == null)) {
        final ids = state.list.ids.toList();
        if (ids.isNotEmpty) {
          final known = {for (final s in await source.lookup(ids)) s.id: s};
          other = known[ids.where(known.containsKey).firstOrNull];
        }
        if (other == null && live().isNotEmpty) {
          other = (await source.search('')).firstOrNull;
        }
      }
      for (final c in live()) {
        final first = _infos[wanted(c)] ?? other;
        if (first == null) {
          setState(() => c.noSymbol = LoadStatus.empty);
          continue;
        }
        _infos[first.id] = first;
        _set(c == _active
            ? _state!.opened(first.id)
            : _state!.withChart(
                c.index, _state!.charts[c.index].copyWith(symbol: first.id)));
        unawaited(_open(c, first));
      }
    } catch (e, s) {
      final failed = live();
      if (failed.isEmpty) return;
      _report(e, s);
      setState(() {
        for (final c in failed) {
          c.noSymbol = LoadStatus.failed;
        }
      });
    }
  }

  /// The user picked [s], for the active chart or for all.
  void _pick(SymbolInfo s) {
    final cells = _state!.sync.symbol ? [..._cells] : [_active];
    _infos[s.id] = s;
    _set(_state!.opened(s.id, charts: {for (final c in cells) c.index}));
    for (final c in cells) {
      if (c.started) _open(c, s);
    }
  }

  Future<void> _open(ChartCell c, SymbolInfo s) async {
    final run = ++c.run; // another one may be on its way
    if (s == c.loader.symbol && c.loader.status != LoadStatus.failed) return;
    await _needDrawings(c, s.id);
    if (run != c.run) return;
    c
      ..drawn = s.id
      ..noSymbol = null
      ..controller.setDrawings(_drawingsOf(c.index, s.id));
    final setup = _state!.charts[c.index], t = _timeframe(setup);
    if (t != setup.timeframe) {
      _set(_state!.withChart(c.index, setup.copyWith(timeframe: t)));
    }
    unawaited(c.loader.open(s, t));
  }

  /// The user's, if the source can serve it.
  Timeframe _timeframe(ChartSetup setup) => ChartLoader.offered(widget.source, [
        if (setup.timeframe case final t?) t,
        if (widget.initialTimeframe case final t?) t,
        Timeframe.minutes(15),
        Timeframe(BarUnit.day, 1),
        ...widget.source.timeframes,
      ]).first;

  void _pickTimeframe(Timeframe t) {
    var state = _state!;
    final cells = state.sync.interval ? [..._cells] : [_active];
    for (final c in cells) {
      state = state.withChart(
          c.index, state.charts[c.index].copyWith(timeframe: t));
    }
    _set(state);
    for (final c in cells) {
      final s = c.loader.symbol;
      if (s != null && t != c.loader.timeframe) c.loader.open(s, t);
    }
  }

  // Search.

  List<SymbolInfo> get _recent => [
        for (final id in _state!.recent)
          if (_infos[id] case final s?) s
      ];

  bool _finding = false;

  Future<void> _find([String typed = '']) async {
    final context = _inside.currentContext;
    if (context == null || _finding) return;
    _finding = true;
    final s = await showSymbolSearch(context,
        source: widget.source,
        initial: typed,
        recent: _recent,
        logoBuilder: widget.logoBuilder,
        onError: _report);
    _finding = false;
    if (mounted && s != null) _pick(s);
  }

  /// Lets the user choose what the active chart is compared with.
  void _compare() {
    final c = _active.controller;
    var full = false;
    showSymbolSearch(_inside.currentContext!,
        source: widget.source,
        title: 'Compare',
        recent: _recent,
        logoBuilder: widget.logoBuilder,
        isAdded: (id) => c.comparison.series.any((s) => s.id == id),
        onToggle: (s) {
          final now = c.comparison;
          if (now.series.any((old) => old.id == s.id)) {
            full = false;
            return c.removeCompared(s.id);
          }
          full = now.series.length >= Comparison.maxSeries;
          if (full) return;
          _infos[s.id] = s;
          c.addCompared(ComparedSeries(
              id: s.id, name: s.name, color: freeCompareColor(now)));
        },
        notice: () => full
            ? 'Up to ${Comparison.maxSeries} symbols can be compared'
            : null,
        onError: _report);
  }

  void _add() => showSymbolSearch(_inside.currentContext!,
      source: widget.source,
      recent: _recent,
      logoBuilder: widget.logoBuilder,
      isAdded: (id) => _state!.list.ids.contains(id),
      onToggle: _toggle,
      onError: _report);

  void _toggle(SymbolInfo s) {
    final list = _state!.list, at = list.entries.indexOf(WatchSymbol(s.id));
    if (at < 0 && list.entries.length >= Watchlist.maxEntries) return;
    _infos[s.id] = s;
    if (at >= 0) return _set(_state!.withList(list.removedAt(at)));
    // It goes to the last section: let the user see it.
    final last = list.entries.lastIndexWhere((e) => e is WatchSection);
    _set(_state!.withList(Watchlist(list.name, [
      for (final (i, e) in list.entries.indexed)
        i == last && e is WatchSection ? WatchSection(e.name, e.color) : e,
      WatchSymbol(s.id),
    ])));
  }

  static final _letter = RegExp(r'^\p{L}$', unicode: true);

  /// A letter the chart has no use for starts a search.
  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (_replay.picking) {
      if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape) {
        return KeyEventResult.ignored;
      }
      _replay.cancelPick();
      return KeyEventResult.handled;
    }
    final typed = e.character;
    final keys = HardwareKeyboard.instance;
    if (e is! KeyDownEvent ||
        typed == null ||
        !_letter.hasMatch(typed) ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        _active.controller.activeTool != null ||
        // A text field among the app's own actions.
        FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<EditableText>() !=
            null) {
      return KeyEventResult.ignored;
    }
    _find(typed);
    return KeyEventResult.handled;
  }

  // Layout.

  Widget _body(BuildContext context) {
    final state = _state!, many = _cells.length > 1;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync.laidOut();
    });
    return Column(key: _inside, children: [
      if (_turns)
        _ChartTabs(names: [
          for (final c in _cells)
            c.loader.symbol?.name ?? state.charts[c.index].symbol ?? ''
        ], active: state.active, onTap: (i) => _activate(i, focus: true)),
      Expanded(
        child: SplitView(
            layout: state.layout,
            only: _turns || state.maximized ? state.active : null,
            onLayout: (l) => _set(_state!.copyWith(layout: l)),
            chartBuilder: (context, i) =>
                _chart(context, _cells[i], header: many && !_turns)),
      ),
      if (_replay.on) ReplayBar(replay: _replay, timeZoneOffset: _offset),
    ]);
  }

  Widget _chart(BuildContext context, ChartCell c, {required bool header}) {
    final state = _state!, active = c.index == state.active;
    final height = header ? _ChartHeader.heightOf(context) : 0.0;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
          border: header && active && !state.maximized
              ? Border.all(color: UiColors.of(context).accent)
              : null),
      // Not a column: a chart can be lower than its header.
      child: Stack(children: [
        Positioned(
          left: 0,
          right: 0,
          top: height,
          bottom: 0,
          child: ChartArea(
            key: c.area,
            controller: c.controller,
            registry: widget.registry,
            autofocus: active,
            timeZoneOffset: _offset,
            onNeedHistory: (_) => c.loader.loadOlder(),
            priceFormatter: c.format,
            onComparedRetry: c.feed.retry,
            onSettings: _settings,
            onPickBar:
                _replay.picking ? (time) => _replay.picked(c, time) : null,
            onDrawingsChanged: (set) => _drawingsChanged(c, set),
            clock: widget.clock,
            overlay: Stack(fit: StackFit.expand, children: [
              if (widget.chartOverlay case final build?)
                Padding(
                    padding: TradingChart.axisInsets,
                    child: Builder(
                        builder: (context) =>
                            build(context, c.controller, c.loader.symbol))),
              UiSelect(
                listenable: _replay,
                select: () => (_replay.isReaching(c), _replay.isOut(c)),
                builder: (_, at) => _Status(
                    status: at.$1
                        ? LoadStatus.loading
                        : c.noSymbol ?? c.loader.status,
                    isOut: at.$2,
                    name: c.noSymbol == null
                        ? c.loader.symbol?.name ?? ''
                        : state.charts[c.index].symbol ?? '',
                    onRetry: () => c.noSymbol == null
                        ? c.loader.open(c.loader.symbol!, c.loader.timeframe!)
                        : _first([c])),
              ),
            ]),
          ),
        ),
        // On top: it hears a press before the chart, which then finds the
        // chosen tool when it handles that press.
        Positioned(
          left: 0,
          right: 0,
          top: height,
          bottom: 0,
          child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) {
                _sync.lead(c);
                _activate(c.index);
              },
              // The wheel and the trackpad move a chart without a press.
              onPointerSignal: (_) => _sync.lead(c),
              onPointerPanZoomStart: (_) => _sync.lead(c)),
        ),
        if (header)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: height,
            child: _ChartHeader(
                name:
                    c.loader.symbol?.name ?? state.charts[c.index].symbol ?? '',
                timeframe:
                    (c.loader.timeframe ?? state.charts[c.index].timeframe)
                            ?.label ??
                        '',
                active: active,
                maximized: state.maximized,
                onTap: () => _activate(c.index, focus: true),
                onMaximize: () {
                  _set(_state!.copyWith(maximized: !_state!.maximized));
                  _startShown();
                }),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null) return ColoredBox(color: Color(_c.theme.background));
    final loader = _active.loader;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _key,
      child: TradingChartScaffold(
        // Another source closes the panels about the old one.
        key: ObjectKey(widget.source),
        controller: _active.controller,
        title: loader.symbol?.name ?? '',
        onTitle: _find,
        onCompare: _compare,
        onReplay: _toggleReplay,
        onSettings: _settings,
        onThemeSwitch: _switchLook,
        dark: _isDark,
        timeZoneOffset: _offset,
        timeframeBuilder: (_) => TimeframeBar(
            source: widget.source,
            current: loader.timeframe,
            favorites: state.favoriteTimeframes,
            custom: state.customTimeframes,
            onPicked: _pickTimeframe,
            onFavorites: (l) => _set(_state!.copyWith(favoriteTimeframes: l)),
            onCustom: (l) => _set(_state!.copyWith(customTimeframes: l))),
        symbolBuilder: (_, open) => SymbolWheel(
            source: widget.source,
            ids: [...state.list.ids],
            current: state.symbol,
            name: loader.symbol?.name ?? '',
            onPicked: _pick,
            onTap: open,
            onError: _report),
        leftWidth: 300,
        leftBuilder: (_, close) => WatchlistPanel(
            source: widget.source,
            state: state,
            onChange: (change) => _set(change(_state!)),
            onOpen: (s) {
              close();
              _pick(s);
            },
            onAdd: _add,
            onSearch: () {
              close();
              _find();
            },
            logoBuilder: widget.logoBuilder,
            onError: _report),
        bodyBuilder: _body,
        families: widget.families,
        indicators: widget.indicators,
        registry: widget.registry,
        prefs: state.prefs,
        onPrefsChanged: (p) => _set(_state!.copyWith(prefs: p)),
        translate: widget.translate,
        actions: [
          LayoutButton(
              layout: state.layout,
              sync: state.sync,
              onLayout: _setLayout,
              onSync: _setSync),
          ...widget.actions,
        ],
      ),
    );
  }
}

/// The line over one of several charts: what it shows, and a button to make it
/// fill the screen.
class _ChartHeader extends StatelessWidget {
  const _ChartHeader(
      {required this.name,
      required this.timeframe,
      required this.active,
      required this.maximized,
      required this.onTap,
      required this.onMaximize});

  final String name;
  final String timeframe;
  final bool active;
  final bool maximized;
  final VoidCallback onTap;
  final VoidCallback onMaximize;

  static const _font = 12.0;

  static double heightOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(_font).ceilToDouble() +
      (uiIsTouch ? 18 : 10);
  static double get _button => uiIsTouch ? 44 : 28;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final label = uiTr(context, maximized ? 'Show all charts' : 'Maximize');
    return Stack(fit: StackFit.expand, children: [
      Semantics(
        button: true,
        selected: active,
        label: '$name $timeframe',
        onTap: onTap,
        excludeSemantics: true,
        child: UiPressable(
          onTap: onTap,
          builder: (_, hot) => Container(
            color: hot ? c.panel : c.background,
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.only(left: 8, right: _button),
            child: Text('$name  $timeframe',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: _font, color: active ? c.accent : c.faint)),
          ),
        ),
      ),
      if (active)
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: UiTooltip(
            label,
            child: Semantics(
              button: true,
              label: label,
              onTap: onMaximize,
              excludeSemantics: true,
              child: UiPressable(
                key: const ValueKey('maximize'),
                onTap: onMaximize,
                builder: (_, hot) => Container(
                  width: _button,
                  color: hot ? c.hover : null,
                  alignment: Alignment.center,
                  child: UiIcon(maximized ? UiIcons.restore : UiIcons.maximize,
                      size: 14, color: c.text),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// While the charts take turns: a button for each.
class _ChartTabs extends StatefulWidget {
  const _ChartTabs(
      {required this.names, required this.active, required this.onTap});

  final List<String> names;
  final int active;
  final ValueChanged<int> onTap;

  @override
  State<_ChartTabs> createState() => _ChartTabsState();
}

class _ChartTabsState extends State<_ChartTabs> {
  final _current = GlobalKey();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(_ChartTabs old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _reveal();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = _current.currentContext;
        if (context != null) Scrollable.ensureVisible(context, alignment: 0.5);
      });

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return DecoratedBox(
      decoration:
          BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
      child: SizedBox(
        width: double.infinity,
        height: math.max(44, MediaQuery.textScalerOf(context).scale(26)),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (i, name) in widget.names.indexed)
              KeyedSubtree(
                key: i == widget.active ? _current : null,
                child: Semantics(
                  key: ValueKey('chart ${i + 1}'),
                  button: true,
                  selected: i == widget.active,
                  label: '${i + 1} $name',
                  onTap: () => widget.onTap(i),
                  excludeSemantics: true,
                  child: UiPressable(
                    onTap: () => widget.onTap(i),
                    builder: (_, hot) => Container(
                      color: hot ? c.hover : null,
                      constraints: const BoxConstraints(minWidth: 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      child: Text('${i + 1} $name',
                          style: TextStyle(
                              color: i == widget.active ? c.accent : c.text)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Says over the chart why there are no bars.
class _Status extends StatefulWidget {
  const _Status(
      {required this.status,
      required this.isOut,
      required this.name,
      required this.onRetry});

  final LoadStatus status;

  /// A replay is at a moment before its first bar.
  final bool isOut;
  final String name;
  final VoidCallback onRetry;

  @override
  State<_Status> createState() => _StatusState();
}

class _StatusState extends State<_Status> {
  Timer? _timer;

  /// Quick loads show no sign, so switching does not flicker.
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void didUpdateWidget(_Status old) {
    super.didUpdateWidget(old);
    if (old.status != widget.status || old.name != widget.name) _wait();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _wait() {
    _timer?.cancel();
    _slow = false;
    if (widget.status != LoadStatus.loading) return;
    _timer = Timer(
        const Duration(milliseconds: 300), () => setState(() => _slow = true));
  }

  @override
  Widget build(BuildContext context) {
    final text = switch (widget.status) {
      LoadStatus.loading when _slow => uiTr(context, 'Loading'),
      LoadStatus.failed =>
        '${uiTr(context, 'Could not load')} ${widget.name}'.trim(),
      LoadStatus.empty => uiTr(context, 'No data'),
      LoadStatus.ready when widget.isOut =>
        uiTr(context, 'No bars at this moment'),
      _ => null,
    };
    if (text == null) return const SizedBox();
    final c = UiColors.of(context);
    final failed = widget.status == LoadStatus.failed;
    return IgnorePointer(
      ignoring: !failed,
      child: Center(
        // Small charts show it smaller.
        child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 280),
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                  color: c.panel,
                  border: Border.all(color: c.border),
                  borderRadius: BorderRadius.circular(8)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Semantics(
                    liveRegion: true,
                    child: Text(text, textAlign: TextAlign.center)),
                if (failed) ...[
                  const SizedBox(height: 10),
                  UiButton(
                      label: 'Retry',
                      showLabel: true,
                      primary: true,
                      onTap: widget.onRetry),
                ],
              ]),
            )),
      ),
    );
  }
}
