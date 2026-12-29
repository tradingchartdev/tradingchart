import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui show Image;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../indicator_picker.dart';
import '../context_menu.dart';
import '../chart_area.dart';
import '../chart_settings.dart';
import '../panel.dart';
import '../scaffold.dart';
import '../time_zones.dart';
import '../tools.dart';
import '../ui_select.dart';
import '../ui_theme.dart';
import 'ask.dart';
import 'cell.dart';
import 'chart_parts.dart';
import 'compare.dart';
import 'drawings.dart';
import 'layout.dart';
import 'layout_panel.dart';
import 'layouts_menu.dart';
import 'list_drawer.dart';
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

/// The app's own items for the menu of drawing [d] on [chart]; [symbol] is
/// what the chart is about, null until that is known.
typedef ChartDrawingMenuBuilder = List<UiMenuItem> Function(
    BuildContext context,
    TradingChartController chart,
    SymbolInfo? symbol,
    Drawing d);

/// As [ChartDrawingMenuBuilder], for the menu of the chart. [price] is that at
/// the place of the click; null outside the prices.
typedef TerminalChartMenuBuilder = List<UiMenuItem> Function(
    BuildContext context,
    TradingChartController chart,
    SymbolInfo? symbol,
    double? price);

/// A panel of the app under the charts, about [chart], the one that the user
/// works with. [loadUntil] loads older bars until the chart has so many, or
/// all there are.
typedef ChartPanelBuilder = Widget Function(
    BuildContext context,
    TradingChartController chart,
    SymbolInfo? symbol,
    Future<void> Function(int count) loadUntil);

/// As [ChartDrawingMenuBuilder], for the menu of [indicator].
typedef ChartIndicatorMenuBuilder = List<UiMenuItem> Function(
    BuildContext context,
    TradingChartController chart,
    SymbolInfo? symbol,
    Indicator indicator);

/// Shows a symbol in a [TradingTerminal] at the wish of the app, such as from a
/// link or a message. A wish from before the terminal is there waits for it.
class SymbolOpener extends ChangeNotifier {
  (String, Timeframe?)? _wish;

  /// Shows the symbol with this [id] in bars of [timeframe]; null: as they are.
  /// A chart that has it already becomes the active one, else the active one
  /// changes. Nothing happens when the source does not know the symbol.
  void open(String id, {Timeframe? timeframe}) {
    _wish = (id, timeframe);
    notifyListeners();
  }
}

/// Takes pictures of the charts of a [TradingTerminal], for the app to save or
/// to share.
class ChartCamera {
  _TradingTerminalState? _terminal;

  /// The charts on the screen with their indicators and drawings, without the
  /// bars, the lists and the buttons around and on them. Null when no terminal
  /// has this camera. [pixelRatio]: pixels for each unit of the layout; null:
  /// as the screen, at least 2.
  ///
  /// The caller disposes the picture.
  Future<ui.Image?> take({double? pixelRatio}) async {
    final terminal = _terminal;
    if (terminal == null) return null;
    final charts = [for (final c in terminal._cells) c.controller];
    try {
      for (final c in charts) {
        c.legendButtons = false;
      }
      await WidgetsBinding.instance.endOfFrame;
      final box = terminal._charts.currentContext?.findRenderObject();
      if (!terminal.mounted || box is! RenderRepaintBoundary) return null;
      final ratio =
          pixelRatio ?? math.max(2, View.of(terminal.context).devicePixelRatio);
      return await box.toImage(pixelRatio: ratio);
    } finally {
      // Those that are still there: a chart may be closed meanwhile.
      if (terminal.mounted) {
        for (final c in terminal._cells) {
          c.controller.legendButtons = true;
        }
      }
    }
  }
}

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
    this.opener,
    this.camera,
    this.initialSymbol,
    this.initialTimeframe,
    this.initialWatchlists,
    this.initialLayout,
    this.families = toolFamilies,
    this.indicators,
    this.indicatorTabs = const [],
    this.indicatorPages = const [],
    this.indicatorBadges = const {},
    this.registry,
    this.translate,
    this.fontFamily,
    this.actions = const [],
    this.homeButton,
    this.timeZoneOffset = Duration.zero,
    this.offsetAt,
    this.clock = DateTime.now,
    this.logoBuilder,
    this.exchangeLogoBuilder,
    this.watchlistMark,
    this.watchlistMenu,
    this.chartOverlay,
    this.chartPanel,
    this.drawingMenu,
    this.chartMenu,
    this.indicatorMenu,
    this.onIndicatorEdit,
    this.watchlistDrawer,
    this.watchlistFooter,
    this.onReplayTime,
    this.bidAsk,
    this.events,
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

  /// To show a symbol from outside. The app disposes it.
  final SymbolOpener? opener;

  /// Takes pictures of the charts.
  final ChartCamera? camera;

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
  final List<IndicatorTab> indicatorTabs;
  final List<IndicatorPage> indicatorPages;
  final Map<String, String> indicatorBadges;
  final IndicatorRegistry? registry;
  final String Function(String english)? translate;
  final String? fontFamily;
  final List<Widget> actions;
  final Widget? homeButton;
  final Duration timeZoneOffset;

  /// Instead of [timeZoneOffset] where that changes with summer time: how far
  /// the clock is ahead of UTC at a time (both ms), such as [deviceClock].
  final int Function(int time)? offsetAt;
  final DateTime Function() clock;

  /// Pictures for symbols. Default: their first letter.
  final LogoBuilder? logoBuilder;

  /// Small pictures beside [SymbolInfo.exchange] in the symbol search.
  /// Default: none.
  final ExchangeLogoBuilder? exchangeLogoBuilder;

  /// For symbols that need more than their name in the watchlist.
  final WatchlistMark? watchlistMark;

  /// The app's own items at the top of a symbol's menu in the watchlist.
  /// Default: none.
  final WatchlistMenuBuilder? watchlistMenu;

  /// Hears the moment that a replay shows (UTC ms) each time it changes, and
  /// null when it is over. At the start it hears once whether one goes on.
  /// While the user picks another moment nothing is told.
  final ValueChanged<int?>? onReplayTime;

  /// What a symbol is sold and bought at now, and then each change; null when
  /// the ask is not known. The charts show the ask as a line, and the spread.
  final Stream<BidAsk?> Function(SymbolInfo symbol)? bidAsk;

  /// What happens at a time that matters to a symbol, such as the results of a
  /// company: the whole list at once, and again after each change. The charts
  /// show a mark for each above the time axis, also in the time to come.
  final Stream<List<ChartEvent>> Function(SymbolInfo symbol)? events;

  /// The app's own things over every chart, such as buttons or a logo, clear
  /// of its axes. Where it is empty the chart gets the touches: place them
  /// with a [Stack] or [Align]. The [ChartTopBar] has room in [actions].
  final ChartOverlayBuilder? chartOverlay;

  /// The app's own panel under all charts, as wide as they are and as high as
  /// it makes itself: some of the charts always stays. Not shown while a chart
  /// is full screen. Default: none.
  final ChartPanelBuilder? chartPanel;

  /// The app's own items at the top of a drawing's menu. Default: none.
  final ChartDrawingMenuBuilder? drawingMenu;

  /// The app's own items at the top of a chart's menu. Default: none.
  final TerminalChartMenuBuilder? chartMenu;

  /// The app's own items at the top of an indicator's menu. Default: none.
  final ChartIndicatorMenuBuilder? indicatorMenu;

  /// As [TradingChart.onIndicatorEdit], for every chart.
  final VoidCallback? Function(Indicator indicator)? onIndicatorEdit;

  /// The app's own part under the watchlist, such as news or a calendar. The
  /// user drags its height, so it should scroll by itself, as a [ListView].
  final Widget? watchlistDrawer;

  /// The app's own things under the watchlist, such as a logo or a link.
  final Widget? watchlistFooter;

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

  /// The drawings of the layouts that were open, by layout id.
  final _stores = <String, DrawingStore>{};

  static String _keysOf(String layout) =>
      layout.isEmpty ? '' : 'layouts/$layout/';

  DrawingStore get _drawings {
    final id = _state!.layoutId;
    return _stores[id] ??= DrawingStore(
        _saver,
        (key) =>
            _load(key, (json) => DrawingSet.fromJson(json, _c.drawingTools))
                .then((all) => mounted ? all : null),
        // What comes in after another layout opened is not for its charts.
        () => _state!.layoutId == id ? _cells : const [],
        _keysOf(id));
  }

  /// Below the scaffold's theme, where panels can be opened.
  final _inside = GlobalKey();

  /// What a [ChartCamera] sees.
  final _charts = GlobalKey();

  /// Another terminal may have it already.
  void _leaveCamera(ChartCamera? c) {
    if (c?._terminal == this) c!._terminal = null;
  }

  // It outlives the widget: the last writes may fail later.
  late void Function(Object, StackTrace)? _onError = widget.onError;
  void _report(Object e, StackTrace s) {
    final onError = _onError;
    onError == null ? debugPrint('tradingchart: $e') : onError(e, s);
  }

  @override
  void initState() {
    super.initState();
    widget.opener?.addListener(_openWish);
    widget.camera?._terminal = this;
    _own = _c.theme;
    _start = _c.template;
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
    _keepReplay();
    if (!_replay.picking && _replay.time != _told) _tellReplay();
    final now = (_replay.on, _replay.picking);
    if (now != _replaying) setState(() => _replaying = now);
  }

  /// The moment that [TradingTerminal.onReplayTime] knows.
  int? _told;
  void _tellReplay() => widget.onReplayTime?.call(_told = _replay.time);

  /// The moment of the replay that is saved, and when it was.
  int? _kept;
  var _keptAt = DateTime(0);

  /// After a restart the replay goes on where it was. While it plays, not every
  /// step is saved.
  void _keepReplay() {
    final time = _replay.time, now = DateTime.now();
    if (_replay.picking || time == _kept) return;
    if (_replay.playing && now.difference(_keptAt).inSeconds < 3) return;
    _kept = time;
    _keptAt = now;
    _saver.save('replay', () => {'time': _kept});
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

  ChartLoader _newLoader(TradingChartController c) => ChartLoader(
      source: widget.source,
      controller: c,
      onError: _report,
      bidAsk: widget.bidAsk,
      events: widget.events)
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
    if (old.offsetAt != widget.offsetAt) _afterBuild(_setClocks);
    if (old.camera != widget.camera) {
      _leaveCamera(old.camera);
      widget.camera?._terminal = this;
    }
    if (old.opener != widget.opener) {
      old.opener?.removeListener(_openWish);
      widget.opener?.addListener(_openWish);
      _afterBuild(_openWish);
    }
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
    widget.opener?.removeListener(_openWish);
    _leaveCamera(widget.camera);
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
    controller.offsetAt = clockOf(state.timeZone) ?? widget.offsetAt;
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
    final moment = await _load('replay',
        (json) => json is Map<String, Object?> ? json['time'] as int? : null);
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
    state = _fitting(state);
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
    moment == null ? _tellReplay() : _replay.resume(_kept = moment);
    _startShown();
    _openWish();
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

  /// [s], or what this device can show of it.
  TerminalState _fitting(TerminalState s) {
    _bigger = s.layout.count > maxChartsHere ? s : null;
    // Such as from a computer. The other charts stay in the state.
    return _bigger == null
        ? s
        : s.withLayout(ChartLayout.menu[maxChartsHere]!.first);
  }

  /// All there is to save now.
  TerminalState _whole() {
    final s = _withLooks(), b = _bigger;
    return b == null
        ? s
        : s.copyWith(
            layout: b.layout, active: b.active, maximized: b.maximized);
  }

  void _save() => _saver.save('terminal', _whole);

  void _set(TerminalState s) {
    setState(() => _state = s);
    _save();
  }

  /// Runs with every price, so it only compares.
  void _lookChanged(ChartCell c) {
    final a = c.look, b = c.controller.template;
    var same = identical(a.panes, b.panes) &&
        a.chartType == b.chartType &&
        a.brickSize == b.brickSize &&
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

  // Layouts with names.

  /// Puts [next] in place of the open layout, which is kept among the others
  /// unless [keep] is false. Light or dark stays as it is.
  void _openLayout(SavedLayout next, {bool keep = true}) {
    final dark = _isDark, whole = _whole();
    var ok = true;
    var state = whole;
    try {
      state = whole.opening(next, keep: keep ? whole.saved(dark: dark) : null,
          onError: (e, s) {
        ok = false;
        _report(e, s);
      });
    } on FormatException catch (e, s) {
      _report(e, s);
      return _tell('This layout cannot be read');
    }
    _replay.stop();
    _choosing = true;
    for (final c in _cells) {
      _stop(c);
      if (c.controller != _c) {
        // Its chart is on the screen until the next frame.
        WidgetsBinding.instance
            .addPostFrameCallback((_) => c.controller.dispose());
      }
    }
    _cells.clear();
    _c
      ..crosshair.value = null
      ..setBars(const [])
      ..setDrawings(const DrawingSet())
      ..setComparison(const Comparison())
      ..applyTemplate(_start);
    state = _fitting(state);
    for (var i = 0; i < state.layout.count; i++) {
      ok = _addCell(state) && ok;
    }
    var theme = _cells[state.active].controller.theme;
    if (next.setup['dark'] case final bool was when was != dark) {
      final other = state.otherLook ?? _defaultLook(dark);
      state = state.copyWith(otherLook: theme);
      theme = other;
    }
    for (final c in _cells) {
      c.controller.theme = theme;
    }
    _choosing = false;
    if (!ok) _saver.backUp('terminal');
    _set(state.copyWith(dark: dark));
    _sync.switchTo(state.sync, _active);
    _startShown();
  }

  void _tell(String text) => showUiPanel<void>(_inside.currentContext!,
      builder: (context) =>
          UiPanelBody(title: 'Layout', child: Text(uiTr(context, text))));

  /// An id no layout had before.
  String _newId() {
    final n = _state!.lastLayout + 1;
    _set(_state!.copyWith(lastLayout: n));
    return '$n';
  }

  void _newLayout(String name) {
    final s = _state!;
    _openLayout(SavedLayout(id: _newId(), name: name, setup: {
      'charts': [
        ChartSetup(symbol: s.symbol, timeframe: s.timeframe, template: {
          ..._start.toJson(),
          'theme': _active.controller.theme.toJson()
        }).toJson()
      ],
      if (s.otherLook case final look?) 'otherLook': look.toJson(),
      'dark': _isDark,
    }));
  }

  /// Keys of all drawings that a layout can have.
  Iterable<String> _drawingKeys(SavedLayout l) => {
        ..._state!.drawn,
        // Drawn before that was kept.
        ..._state!.recent,
        for (final w in _state!.watchlists) ...w.ids,
        for (final c in _state!.charts)
          if (c.symbol case final id?) id,
        if (l.chart?.symbol case final id?) id,
      }.expand(DrawingStore.keysOf).map((key) => '${_keysOf(l.id)}$key');

  Future<void> _copyLayout(String name) async {
    final now = _whole().saved(dark: _isDark);
    final copy = SavedLayout(id: _newId(), name: name, setup: now.setup);
    final ok = await _saver.copy({
      for (final key in _drawingKeys(now))
        key: '${_keysOf(copy.id)}${key.substring(_keysOf(now.id).length)}'
    });
    if (!mounted) return;
    ok ? _openLayout(copy) : _tell('The drawings could not be copied');
  }

  /// Null: the open one.
  void _deleteLayout(SavedLayout? l) {
    final s = _state!;
    if (s.layouts.isEmpty) return;
    final gone = l ?? s.saved(dark: _isDark);
    final keys = [..._drawingKeys(gone)];
    if (l == null) {
      _openLayout(s.layouts.first, keep: false);
      if (_state!.layoutId == gone.id) return; // it could not be opened
    } else {
      _set(s.copyWith(layouts: [
        for (final o in s.layouts)
          if (o.id != l.id) o
      ]));
    }
    _stores.remove(gone.id);
    _saver.replace(keys, const DrawingSet());
  }

  /// Such as `EURUSD, 5m`.
  String _about(SavedLayout l) {
    final chart = l.chart, id = chart?.symbol;
    return [
      if (id != null) _infos[id]?.name ?? id,
      if (chart?.timeframe case final t?) t.label,
    ].join(', ');
  }

  void _layoutsMenu(Rect anchor) {
    final context = _inside.currentContext!, s = _state!;
    void ask(String title, String initial, ValueChanged<String> onDone) =>
        askName(context, title, initial, onDone, taken: {
          for (final l in _state!.layouts) l.name,
          if (_state!.layoutName != initial) _state!.layoutName
        });
    showLayoutsMenu(context,
        anchor: anchor,
        open: s.saved(dark: _isDark),
        others: s.layouts,
        about: _about,
        actions: (
          onCopy: () {
            final names = {s.layoutName, for (final l in s.layouts) l.name};
            var n = 2;
            while (names.contains('${s.layoutName} $n')) {
              n++;
            }
            ask('Make a copy', '${s.layoutName} $n', _copyLayout);
          },
          onRename: () => ask('Rename', s.layoutName,
              (name) => _set(_state!.copyWith(layoutName: name))),
          onNew: () => ask('New layout', '', _newLayout),
          onOpen: _openLayout,
          onDelete: (l) => askDelete(context, 'Delete layout',
              l?.name ?? s.layoutName, () => _deleteLayout(l)),
        ));
  }

  // Settings.

  /// The app's own colours, before a saved look is applied.
  late final ChartTheme _own;

  /// How a new layout looks, except its colours: as the app begins.
  late final ChartTemplate _start;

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

  /// Every bar by the clock of its own time.
  void _setClocks() {
    final at = clockOf(_state!.timeZone) ?? widget.offsetAt;
    for (final c in _cells) {
      c.controller.offsetAt = at;
    }
  }

  void _settings() {
    final dark = _isDark;
    // From now on the background does not tell any more.
    if (_state!.dark == null) _set(_state!.copyWith(dark: dark));
    _choosing = true;
    showChartSettings(_inside.currentContext!,
        controller: _active.controller,
        defaults: _defaultLook(dark),
        timeZone: _state!.timeZone, onTimeZone: (zone) {
      _set(_state!.copyWith(timeZone: zone));
      _setClocks();
    }).whenComplete(() => _choosing = false);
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

  /// What [SymbolOpener] asks for.
  Future<void> _openWish() async {
    final opener = widget.opener, wish = opener?._wish;
    if (_state == null || wish == null) return;
    opener!._wish = null;
    final (id, t) = wish;
    final SymbolInfo? s;
    try {
      s = (await widget.source.lookup([id])).firstOrNull;
    } catch (e, st) {
      return _report(e, st);
    }
    if (!mounted || s == null || opener._wish != null) return;
    final has = [
      for (final c in _cells)
        if (_state!.charts[c.index].symbol == id) c.index
    ];
    if (has.isNotEmpty && !has.contains(_state!.active)) {
      _activate(has.firstWhere((i) => _state!.charts[i].timeframe == t,
          orElse: () => has.first));
    }
    if (t != null &&
        t != _state!.timeframe &&
        ChartLoader.offered(widget.source, [t]).isNotEmpty) {
      _pickTimeframe(t);
    }
    _pick(s);
  }

  Future<void> _open(ChartCell c, SymbolInfo s) async {
    final run = ++c.run; // another one may be on its way
    if (s == c.loader.symbol && c.loader.status != LoadStatus.failed) return;
    await _drawings.need(c, s.id);
    if (run != c.run) return;
    c
      ..drawn = s.id
      ..noSymbol = null
      ..controller.setDrawings(_drawings.of(c.index, s.id));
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
        exchangeLogoBuilder: widget.exchangeLogoBuilder,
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
        exchangeLogoBuilder: widget.exchangeLogoBuilder,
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
      exchangeLogoBuilder: widget.exchangeLogoBuilder,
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

  /// The height of the charts that a panel under them leaves.
  static const _leastCharts = 160.0;

  Widget _body(BuildContext context) {
    final state = _state!, many = _cells.length > 1;
    final full = _active.controller.fullScreen;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync.laidOut();
    });
    final panel = full ? null : widget.chartPanel;
    return LayoutBuilder(
        builder: (context, box) => Column(key: _inside, children: [
              if (_turns && !full)
                ChartTabs(
                    names: [
                      for (final c in _cells)
                        c.loader.symbol?.name ??
                            state.charts[c.index].symbol ??
                            ''
                    ],
                    active: state.active,
                    onTap: (i) => _activate(i, focus: true)),
              Expanded(
                child: RepaintBoundary(
                  key: _charts,
                  child: SplitView(
                      layout: state.layout,
                      only: _turns || state.maximized || full
                          ? state.active
                          : null,
                      onLayout: (l) => _set(_state!.copyWith(layout: l)),
                      chartBuilder: (context, i) => _chart(context, _cells[i],
                          header: many && !_turns && !full)),
                ),
              ),
              if (_replay.on)
                ReplayBar(replay: _replay, timeZoneOffset: _offset),
              if (panel != null)
                ConstrainedBox(
                    constraints: BoxConstraints(
                        maxHeight: math.max(0, box.maxHeight - _leastCharts)),
                    child: Builder(
                        builder: (context) => panel(context, _active.controller,
                            _active.loader.symbol, _active.loader.loadUntil))),
            ]));
  }

  Widget _chart(BuildContext context, ChartCell c, {required bool header}) {
    final state = _state!, active = c.index == state.active;
    final height = header ? ChartHeader.heightOf(context) : 0.0;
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
            title: header ? null : _title(c),
            autofocus: active,
            timeZoneOffset: _offset,
            onNeedHistory: (_) => c.loader.loadOlder(),
            priceFormatter: c.format,
            onComparedRetry: c.feed.retry,
            onSettings: _settings,
            drawingMenu: _drawingMenu(c),
            chartMenu: switch (widget.chartMenu) {
              final own? => (context, price) =>
                  own(context, c.controller, c.loader.symbol, price),
              null => null,
            },
            onIndicatorEdit: widget.onIndicatorEdit,
            indicatorMenu: switch (widget.indicatorMenu) {
              final own? => (context, indicator) =>
                  own(context, c.controller, c.loader.symbol, indicator),
              null => null,
            },
            onPickBar:
                _replay.picking ? (time) => _replay.picked(c, time) : null,
            onDrawingsChanged: (set) {
              _drawings.changed(c, set);
              if (c.drawn case final id? when !_state!.drawn.contains(id)) {
                _set(_state!.copyWith(drawn: {..._state!.drawn, id}));
              }
            },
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
                builder: (_, at) => StatusSign(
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
            child: ChartHeader(
                name: switch (c.loader.symbol) {
                  final s? => _nameOf(s),
                  null => state.charts[c.index].symbol ?? '',
                },
                timeframe: [
                  (c.loader.timeframe ?? state.charts[c.index].timeframe)
                          ?.label ??
                      '',
                  if (c.loader.symbol?.exchange case final e? when e.isNotEmpty)
                    e,
                ].join('  '),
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

  /// What the watchlist calls it, when that is shorter.
  String _nameOf(SymbolInfo s) => widget.watchlistMark?.call(s)?.name ?? s.name;

  Widget? _title(ChartCell c) => switch (c.loader.symbol) {
        final s? => ChartTitle(
            symbol: s,
            name: _nameOf(s),
            timeframe: c.loader.timeframe?.label ?? '',
            logoBuilder: widget.logoBuilder,
            exchangeLogo: widget.exchangeLogoBuilder?.call(s)),
        null => null,
      };

  DrawingMenuBuilder? _drawingMenu(ChartCell c) => switch (widget.drawingMenu) {
        final own? => (context, d) =>
            own(context, c.controller, c.loader.symbol, d),
        null => null,
      };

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
        leftWidth: 320,
        leftBuilder: (_, close) {
          final list = WatchlistPanel(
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
              mark: widget.watchlistMark,
              menu: widget.watchlistMenu,
              onError: _report);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                    child: switch (widget.watchlistDrawer) {
                  null => list,
                  final drawer => ListDrawer(
                      list: list,
                      drawer: drawer,
                      height: state.drawerHeight ?? ListDrawer.startHeight,
                      onHeight: (h) => _set(_state!.copyWith(drawerHeight: h))),
                }),
                if (widget.watchlistFooter case final own?) own,
              ]);
        },
        bodyBuilder: _body,
        drawingMenu: _drawingMenu(_active),
        families: widget.families,
        indicators: widget.indicators,
        indicatorTabs: widget.indicatorTabs,
        indicatorPages: widget.indicatorPages,
        indicatorBadges: widget.indicatorBadges,
        registry: widget.registry,
        prefs: state.prefs,
        onPrefsChanged: (p) => _set(_state!.copyWith(prefs: p)),
        translate: widget.translate,
        fontFamily: widget.fontFamily,
        actions: [
          LayoutButton(
              layout: state.layout,
              sync: state.sync,
              onLayout: _setLayout,
              onSync: _setSync),
          LayoutsButton(name: state.layoutName, onTap: _layoutsMenu),
          ...widget.actions,
        ],
        homeButton: widget.homeButton,
      ),
    );
  }
}
