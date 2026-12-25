import 'dart:async';

import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'loader.dart';

/// Loads the bars that the indicators of a chart read besides its own
/// ([Indicator.otherBars]), and keeps them live. Two that name the same bars
/// share them.
final class OtherBars {
  OtherBars(
      {required this.source,
      required this.controller,
      required this.infos,
      required this.onError}) {
    controller.addListener(_changed);
    _changed();
  }

  final SymbolSource source;
  final TradingChartController controller;

  /// Known symbols by id. Those that are looked up go in.
  final Map<String, SymbolInfo> infos;
  final void Function(Object e, StackTrace s) onError;

  /// Older pages to load each time the chart gets older bars; of bars that are
  /// shorter than the chart's, which would take too many, only once.
  static const _maxPages = 10;
  static const _again = Duration(seconds: 30);

  final _lines = <BarsKey, _Line>{};
  BarsKey? _chart;
  List<Indicator> _seen = const [];
  double _first = double.nan;
  bool _planned = false, _closed = false;

  /// Runs with every price.
  void _changed() {
    final n = controller.indicatorCount;
    var same = controller.shows == _chart && n == _seen.length;
    for (var k = 0; same && k < n; k++) {
      same = identical(controller.indicatorAt(k), _seen[k]);
    }
    if (!same || _chart != null && _names(_chart!).any(_isNew)) return _plan();
    final bars = controller.loadedBars;
    final first = bars.isEmpty ? double.nan : bars.time(0);
    if (first == _first || bars.isEmpty) return;
    _first = first;
    for (final MapEntry(:key, value: line) in _lines.entries) {
      _reach(key, line);
    }
  }

  Iterable<BarsKey> _names(BarsKey chart) =>
      _seen.expand((x) => x.otherBars(chart));
  bool _isNew(BarsKey key) => !_lines.containsKey(key);

  /// After the chart's own request, and once for many changes.
  void _plan() {
    if (_planned) return;
    _planned = true;
    scheduleMicrotask(() {
      _planned = false;
      if (!_closed) _reconcile();
    });
  }

  void _reconcile() {
    final chart = controller.shows;
    final now = [
      for (var k = 0; k < controller.indicatorCount; k++)
        controller.indicatorAt(k)
    ];
    _chart = chart;
    _seen = now;
    final wanted = {if (chart != null) ..._names(chart)};
    for (final key in [..._lines.keys]) {
      if (!wanted.contains(key)) _lines.remove(key)!.close();
    }
    final fresh = [
      for (final key in wanted)
        if (!_lines.containsKey(key)) key
    ];
    for (final key in fresh) {
      _lines[key] = _Line();
    }
    for (final x in now) {
      _give(x); // also one put back: the controller forgot its bars
    }
    for (final MapEntry(:key, value: line) in _lines.entries) {
      _reach(key, line);
    }
    if (fresh.isNotEmpty) _start({for (final key in fresh) key: _lines[key]!});
  }

  void _give(Indicator x, {int? from}) {
    if (_chart == null) return;
    final keys = x.otherBars(_chart!);
    if (keys.isEmpty) return;
    // One that it just found comes with the next plan.
    if (keys.any(_isNew)) return;
    controller.setOtherBars(
        x.id, [for (final key in keys) _lines[key]!.bars.loadedBars],
        from: from);
  }

  Future<void> _start(Map<BarsKey, _Line> lines) async {
    final unknown = {
      for (final key in lines.keys)
        if (infos[key.symbol] == null) key.symbol
    };
    if (unknown.isNotEmpty) {
      try {
        for (final s in await source.lookup([...unknown])) {
          if (!_closed) infos[s.id] = s;
        }
      } catch (e, stack) {
        if (_closed) return;
        onError(e, stack);
        for (final MapEntry(:key, value: line) in lines.entries) {
          if (line.closed) continue;
          line.again = Timer(_again, () => _start({key: line}));
        }
        return;
      }
    }
    for (final MapEntry(:key, value: line) in lines.entries) {
      final s = infos[key.symbol];
      if (line.closed ||
          s == null ||
          ChartLoader.offered(source, [key.timeframe]).isEmpty) {
        continue; // it stays without bars
      }
      final loader = line.loader =
          ChartLoader(source: source, controller: line.bars, onError: onError);
      line.bars.addListener(() => _forward(key, line));
      loader.addListener(() {
        if (loader.status == LoadStatus.ready) _reach(key, line);
        if (loader.status == LoadStatus.failed) {
          line.again?.cancel();
          line.again = Timer(_again, () => loader.open(s, key.timeframe));
        }
      });
      unawaited(loader.open(s, key.timeframe));
    }
  }

  /// Tells the indicators that read [line]. Loaders also notify for more than
  /// bars.
  void _forward(BarsKey key, _Line line) {
    final bars = line.bars.loadedBars, n = bars.length;
    final first = n == 0 ? double.nan : bars.time(0);
    final last = n == 0 ? null : bars[n - 1], before = line.last;
    if (n == line.length && last == before && (n == 0 || first == line.first)) {
      return;
    }
    // Else older bars came, or others.
    final from = before != null && first == line.first && n >= line.length
        ? before.time
        : null;
    line
      ..first = first
      ..last = last
      ..length = n;
    for (final x in _seen) {
      if (x.otherBars(_chart!).contains(key)) _give(x, from: from);
    }
  }

  /// Loads older bars until [line] starts where the chart does.
  Future<void> _reach(BarsKey key, _Line line) async {
    final loader = line.loader, chart = _chart;
    if (loader == null || chart == null || line.reaching) return;
    final shorter = key.timeframe.compareTo(chart.timeframe) < 0;
    line.reaching = true;
    final bars = line.bars.loadedBars;
    for (var k = 0; k < _maxPages; k++) {
      final own = controller.loadedBars;
      if (line.closed || bars.isEmpty || own.isEmpty || !loader.hasOlder) break;
      if (bars.time(0) <= own.time(0)) break;
      if (shorter && line.pages++ >= _maxPages) break;
      await loader.loadOlder();
    }
    line.reaching = false;
  }

  /// Fills what is missing, such as after the app was in the background.
  void refresh() {
    for (final line in _lines.values) {
      line.loader?.refresh();
    }
  }

  void dispose() {
    _closed = true;
    controller.removeListener(_changed);
    for (final line in _lines.values) {
      line.close();
    }
    _lines.clear();
  }
}

final class _Line {
  /// Shown nowhere: the loader needs a chart to fill.
  final bars = TradingChartController(volume: false);

  /// Null until the symbol is known.
  ChartLoader? loader;
  Timer? again;
  bool closed = false, reaching = false;

  /// Older ones it asked for, when its bars are shorter than the chart's.
  int pages = 0;

  /// What the indicators know.
  double first = double.nan;
  int length = 0;
  Bar? last;

  void close() {
    closed = true;
    again?.cancel();
    loader?.dispose();
    bars.dispose();
  }
}
