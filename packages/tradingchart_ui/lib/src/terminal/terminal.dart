import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../basics.dart';
import '../scaffold.dart';
import '../tools.dart';
import '../ui_theme.dart';
import 'loader.dart';
import 'state.dart';
import 'storage.dart';
import 'symbol_search.dart';
import 'timeframes.dart';
import 'watchlist.dart';

/// A complete trading screen for a [SymbolSource]: chart, symbol search,
/// watchlists and timeframes. It loads the bars, follows live prices and
/// keeps what the user sets up in a [TerminalStorage].
class TradingTerminal extends StatefulWidget {
  const TradingTerminal({
    super.key,
    required this.source,
    this.storage,
    this.controller,
    this.initialSymbol,
    this.initialTimeframe,
    this.initialWatchlists,
    this.families = toolFamilies,
    this.indicators,
    this.registry,
    this.translate,
    this.actions = const [],
    this.timeZoneOffset = Duration.zero,
    this.clock = DateTime.now,
    this.logoBuilder,
    this.onError,
  });

  /// Keep it in a field: another one starts again with its symbols. The
  /// user's lists and settings stay.
  final SymbolSource source;

  /// Default: a [MemoryStorage]. Read once, at the start.
  final TerminalStorage? storage;

  /// Read once, at the start. The app disposes it. Default: one of its own.
  final TradingChartController? controller;

  /// Id of the first symbol, while nothing is saved. Default: the first one
  /// of the list, or of the source.
  final String? initialSymbol;
  final Timeframe? initialTimeframe;

  /// Default: one empty list. A symbol or section that is in a list twice
  /// counts once.
  final List<Watchlist>? initialWatchlists;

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

  /// Hears of failed requests, broken streams and saved data that could not
  /// be read or written. The user sees what matters to them. Default: they
  /// are printed in debug mode.
  final void Function(Object error, StackTrace stack)? onError;

  @override
  State<TradingTerminal> createState() => _TradingTerminalState();
}

class _TradingTerminalState extends State<TradingTerminal> {
  late final _c = widget.controller ?? TradingChartController();
  late final _saver = StateSaver(widget.storage ?? MemoryStorage(), _report);
  late ChartLoader _loader;
  late final AppLifecycleListener _app;

  /// Null until the saved one is read.
  TerminalState? _state;

  /// What was saved last of the chart.
  late ChartTemplate _look;

  /// Symbols by id, for the recent ones.
  final _infos = <String, SymbolInfo>{};

  /// By symbol id; also those that are not written yet.
  final _drawings = <String, DrawingSet>{};

  /// The symbol whose drawings are on the chart.
  String? _drawn;

  /// Counts up with every symbol to open: older answers are dropped.
  int _run = 0;

  /// The first symbol could not be found, or there is none.
  LoadStatus? _noSymbol;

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
    _loader = _newLoader();
    _app = AppLifecycleListener(
        onHide: _saver.flush,
        onDetach: _saver.flush,
        onShow: () => _loader.refresh());
    _read();
  }

  ChartLoader _newLoader() =>
      ChartLoader(source: widget.source, controller: _c, onError: _report)
        ..addListener(() => setState(() {}));

  @override
  void didUpdateWidget(TradingTerminal old) {
    super.didUpdateWidget(old);
    _onError = widget.onError;
    if (old.source == widget.source) return;
    _loader.dispose();
    _loader = _newLoader();
    _infos.clear();
    _drawn = null;
    _finding = false;
    _run++;
    // The chart may not hear of it while this builds.
    scheduleMicrotask(() {
      if (!mounted || _state == null) return;
      _clear();
      _first();
    });
  }

  @override
  void dispose() {
    _run++;
    _saver.flush();
    _app.dispose();
    _c.removeListener(_lookChanged);
    _loader.dispose();
    if (widget.controller == null) _c.dispose();
    super.dispose();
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
    final saved = await _load('terminal', TerminalState.fromJson);
    if (!mounted) return;
    final template = saved?.template;
    if (template != null) {
      try {
        _c.applyTemplate(ChartTemplate.fromJson(
            template, widget.registry ?? IndicatorRegistry(catalogFactories)));
      } catch (e, s) {
        // Such as an indicator the app no longer has.
        _report(e, s);
        await _saver.backUp('terminal');
        if (!mounted) return;
      }
    }
    _look = _c.template;
    _c.addListener(_lookChanged);
    final lists = widget.initialWatchlists ?? const [];
    setState(() => _state = saved ??
        TerminalState(
            watchlists: lists.isEmpty
                ? const [Watchlist('Watchlist')]
                : [for (final l in lists) Watchlist.fromJson(l.toJson())],
            charts: [
              ChartSetup(
                  symbol: widget.initialSymbol,
                  timeframe: widget.initialTimeframe)
            ]));
    _first();
  }

  void _save() => _saver.save(
      'terminal',
      () => _state!.withChart(
          0, _state!.chart.copyWith(template: _c.template.toJson())));

  void _set(TerminalState s) {
    setState(() => _state = s);
    _save();
  }

  /// Runs with every price, so it only compares.
  void _lookChanged() {
    final a = _look, b = _c.template;
    var same = identical(a.panes, b.panes) &&
        a.chartType == b.chartType &&
        a.theme == b.theme &&
        a.indicators.length == b.indicators.length;
    for (var i = 0; same && i < a.indicators.length; i++) {
      same = identical(a.indicators[i], b.indicators[i]);
    }
    if (same) return;
    _look = b;
    _save();
  }

  void _drawingsChanged(DrawingSet set) {
    final id = _drawn;
    if (id == null) return;
    _drawings[id] = set;
    _saver.save('drawings/$id', () => _drawings[id]!.toJson());
  }

  // Symbols.

  void _clear() {
    _c
      ..setBars(const [])
      ..setDrawings(const DrawingSet());
  }

  /// Opens the symbol of the state; if the source does not know it, the first
  /// one of the list, or else of the source.
  Future<void> _first() async {
    final run = ++_run, source = widget.source, state = _state!;
    setState(() => _noSymbol = LoadStatus.loading);
    try {
      final wanted = state.symbol;
      for (final s in await source
          .lookup({if (wanted != null) wanted, ...state.recent}.toList())) {
        if (run != _run) return;
        _infos[s.id] = s;
      }
      var first = _infos[wanted];
      final ids = state.list.ids.toList();
      if (run == _run && first == null && ids.isNotEmpty) {
        final known = {for (final s in await source.lookup(ids)) s.id: s};
        first = known[ids.where(known.containsKey).firstOrNull];
      }
      if (run == _run && first == null) {
        first = (await source.search('')).firstOrNull;
      }
      if (run != _run) return;
      if (first == null) {
        setState(() => _noSymbol = LoadStatus.empty);
      } else {
        await _open(first);
      }
    } catch (e, s) {
      if (run != _run) return;
      _report(e, s);
      setState(() => _noSymbol = LoadStatus.failed);
    }
  }

  Future<void> _open(SymbolInfo s) async {
    if (s == _loader.symbol && _loader.status != LoadStatus.failed) {
      _run++; // another one may be on its way
      if (_state!.symbol != s.id) _set(_state!.opened(s.id));
      return;
    }
    final run = ++_run;
    _infos[s.id] = s;
    _set(_state!.opened(s.id));
    final drawings = _drawings[s.id] ??
        await _load('drawings/${s.id}',
            (json) => DrawingSet.fromJson(json, _c.drawingTools));
    if (run != _run) return;
    if (drawings != null) _drawings[s.id] = drawings;
    _drawn = s.id;
    _noSymbol = null;
    _c.setDrawings(drawings ?? const DrawingSet());
    final t = _timeframe();
    if (t != _state!.timeframe) {
      _set(_state!.withChart(0, _state!.chart.copyWith(timeframe: t)));
    }
    unawaited(_loader.open(s, t));
  }

  /// The user's, if the source can serve it.
  Timeframe _timeframe() => ChartLoader.offered(widget.source, [
        if (_state!.timeframe case final t?) t,
        if (widget.initialTimeframe case final t?) t,
        Timeframe.minutes(15),
        Timeframe(BarUnit.day, 1),
        ...widget.source.timeframes,
      ]).first;

  void _pickTimeframe(Timeframe t) {
    _set(_state!.withChart(0, _state!.chart.copyWith(timeframe: t)));
    final s = _loader.symbol;
    if (s != null && t != _loader.timeframe) _loader.open(s, t);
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
    if (mounted && s != null) await _open(s);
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
    final typed = e.character;
    final keys = HardwareKeyboard.instance;
    if (e is! KeyDownEvent ||
        typed == null ||
        !_letter.hasMatch(typed) ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        _c.activeTool != null ||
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

  int? _precision;
  late PriceFormatter _format;

  /// The same function while the precision is the same: the chart makes new
  /// painters for another one.
  PriceFormatter _formatter() {
    final digits = _loader.symbol?.precision ?? 2;
    if (digits != _precision) {
      _precision = digits;
      _format = (p) => p.toStringAsFixed(digits);
    }
    return _format;
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null) return ColoredBox(color: Color(_c.theme.background));
    final loader = _loader;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _key,
      child: TradingChartScaffold(
        // Another source closes the panels about the old one.
        key: ObjectKey(widget.source),
        controller: _c,
        title: loader.symbol?.name ?? '',
        onTitle: _find,
        timeframeBuilder: (_) => TimeframeBar(
            source: widget.source,
            current: loader.timeframe,
            favorites: state.favoriteTimeframes,
            custom: state.customTimeframes,
            onPicked: _pickTimeframe,
            onFavorites: (l) => _set(_state!.copyWith(favoriteTimeframes: l)),
            onCustom: (l) => _set(_state!.copyWith(customTimeframes: l))),
        leftWidth: 300,
        leftBuilder: (_, close) => WatchlistPanel(
            source: widget.source,
            state: state,
            onChange: (change) => _set(change(_state!)),
            onOpen: (s) {
              close();
              _open(s);
            },
            onAdd: _add,
            logoBuilder: widget.logoBuilder,
            onError: _report),
        overlay: _Status(
            key: _inside,
            status: _noSymbol ?? loader.status,
            name: _noSymbol == null
                ? loader.symbol?.name ?? ''
                : state.symbol ?? '',
            onRetry: () => _noSymbol == null
                ? loader.open(loader.symbol!, loader.timeframe!)
                : _first()),
        families: widget.families,
        indicators: widget.indicators,
        registry: widget.registry,
        prefs: state.prefs,
        onPrefsChanged: (p) => _set(_state!.copyWith(prefs: p)),
        translate: widget.translate,
        actions: widget.actions,
        timeZoneOffset: widget.timeZoneOffset,
        onNeedHistory: (_) => loader.loadOlder(),
        priceFormatter: _formatter(),
        onDrawingsChanged: _drawingsChanged,
        clock: widget.clock,
      ),
    );
  }
}

/// Says over the chart why there are no bars.
class _Status extends StatefulWidget {
  const _Status(
      {super.key,
      required this.status,
      required this.name,
      required this.onRetry});

  final LoadStatus status;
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
      _ => null,
    };
    if (text == null) return const SizedBox();
    final c = UiColors.of(context);
    final failed = widget.status == LoadStatus.failed;
    return IgnorePointer(
      ignoring: !failed,
      child: Center(
        child: Container(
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
        ),
      ),
    );
  }
}
