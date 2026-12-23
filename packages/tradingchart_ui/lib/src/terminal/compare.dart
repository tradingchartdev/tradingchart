import 'dart:async';

import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'loader.dart';
import 'other_bars.dart';

/// For new lines: easy to tell apart, on light and dark.
const compareColors = [
  0xFFE8710A, 0xFFA45EE5, 0xFF0097A7, 0xFFEC407A, 0xFF8D8D00, //
];

/// The first of [compareColors] that [c] does not use.
int freeCompareColor(Comparison c) {
  final used = {for (final s in c.series) s.color};
  return compareColors.firstWhere((color) => !used.contains(color),
      orElse: () => compareColors.first);
}

/// Loads what a chart compares: every line on [controller] gets bars and live
/// prices in the timeframe of [main], and a note when that fails. The list on
/// the controller is the only one: change it there.
final class CompareFeed {
  CompareFeed(
      {required this.source,
      required this.controller,
      required this.main,
      required this.infos,
      required this.translate,
      required this.onError}) {
    _others;
    controller.addListener(_changed);
    main.addListener(_later);
  }

  /// What the indicators read besides the chart's own bars.
  late final OtherBars _others = OtherBars(
      source: source, controller: controller, infos: infos, onError: onError);

  final SymbolSource source;
  final TradingChartController controller;

  /// Of the chart's own symbol.
  final ChartLoader main;

  /// Known symbols by id. Those that are looked up go in.
  final Map<String, SymbolInfo> infos;
  final String Function(String english) translate;
  final void Function(Object e, StackTrace s) onError;

  /// Older pages a line may load for each page of the chart's own symbol.
  static const _pagesPerPage = 10;

  /// And pages that are newer than all of the chart: a coin has a whole
  /// weekend of them after a stock's last bar.
  static const _pagesAhead = 100;

  final _lines = <String, _Line>{};
  Timeframe? _timeframe;
  Comparison? _seen;
  bool _closed = false;

  /// Pages that the chart has, told from its data set and its first bar.
  int _pages = 0;
  int _epoch = -1;
  double _first = double.nan;

  /// Another timeframe is there before the chart has asked for its bars.
  void _changed() => main.timeframe == _timeframe ? _reconcile() : _later();

  /// After the chart's own request.
  void _later() => scheduleMicrotask(_reconcile);

  /// Makes the lines match the controller. Runs with every price.
  void _reconcile() {
    final t = main.timeframe, now = controller.comparison;
    if (_closed || t == null) return;
    if (t != _timeframe || !identical(now, _seen)) {
      final keep =
          t == _timeframe ? {for (final s in now.series) s.id} : <String>{};
      _timeframe = t;
      _seen = now;
      for (final id in [..._lines.keys]) {
        if (!keep.contains(id)) _lines.remove(id)!.close();
      }
      final fresh = [
        for (final s in now.series)
          if (!_lines.containsKey(s.id)) s.id
      ];
      // All first: starting changes the controller, which comes back here.
      for (final id in fresh) {
        _lines[id] = _Line();
      }
      if (fresh.isNotEmpty) _start(fresh);
    }
    _countPages();
  }

  void _change(String id, ComparedSeries Function(ComparedSeries s) change) {
    for (final s in controller.comparison.series) {
      if (s.id == id) return controller.changeCompared(change(s));
    }
  }

  void _note(String id, String? english, {bool canRetry = false}) =>
      _change(id, (s) {
        final note = english == null ? null : translate(english);
        return s.noted(note, canRetry: canRetry);
      });

  Future<void> _start(List<String> ids) async {
    final lines = {for (final id in ids) id: _lines[id]!};
    for (final id in ids) {
      controller.setComparedBars(id, const []);
      _note(id, null);
    }
    final unknown = [
      for (final id in ids)
        if (infos[id] == null) id
    ];
    for (final id in ids) {
      if (infos[id] case final s?) _open(lines[id]!, s);
    }
    if (unknown.isEmpty) return;
    bool live(String id) => !_closed && _lines[id] == lines[id];
    try {
      for (final s in await source.lookup(unknown)) {
        if (!_closed) infos[s.id] = s;
      }
      for (final id in unknown.where(live)) {
        final s = infos[id];
        s == null ? _note(id, 'Unknown symbol') : _open(lines[id]!, s);
      }
    } catch (e, stack) {
      final failed = unknown.where(live).toList();
      if (failed.isEmpty) return;
      onError(e, stack);
      for (final id in failed) {
        _note(id, 'Could not load', canRetry: true);
      }
    }
  }

  void _open(_Line line, SymbolInfo s) {
    final loader = line.loader =
        ChartLoader(source: source, controller: line.bars, onError: onError);
    _change(s.id, (old) => old.copyWith(name: s.name));
    line.bars.addListener(() => _forward(line, s.id));
    loader.addListener(() {
      switch (loader.status) {
        case LoadStatus.failed:
          _note(s.id, 'Could not load', canRetry: true);
        case LoadStatus.empty:
          _note(s.id, 'No data');
        case LoadStatus.ready:
          _note(s.id, null);
          _reach(line);
        case LoadStatus.idle || LoadStatus.loading:
      }
    });
    unawaited(loader.open(s, _timeframe!));
  }

  /// Puts the bars of [line] on the chart: only the last one if that is all
  /// that changed. The loader also notifies for its interval.
  void _forward(_Line line, String id) {
    final bars = line.bars.bars, n = bars.length;
    final first = n == 0 ? double.nan : bars.time(0);
    if (n > 0 &&
        line.epoch == line.bars.epoch &&
        line.first == first &&
        (n == line.length || n == line.length + 1)) {
      final last = bars[n - 1];
      if (n == line.length && last == line.last) return;
      line
        ..length = n
        ..last = last;
      controller.updateCompared(id, last);
      return;
    }
    if (line.epoch != line.bars.epoch) line.restart();
    line
      ..epoch = line.bars.epoch
      ..first = first
      ..length = n
      ..last = n == 0 ? null : bars[n - 1];
    controller.setComparedBars(id, [for (var i = 0; i < n; i++) bars[i]]);
  }

  /// Older bars of the chart come in many ways. All change its first bar.
  void _countPages() {
    final bars = controller.loadedBars;
    final first = bars.isEmpty ? double.nan : bars.time(0);
    if (controller.epoch != _epoch) {
      _epoch = controller.epoch;
      _pages = bars.isEmpty ? 0 : 1;
      for (final line in _lines.values) {
        line.restart();
      }
    } else if (first == _first || bars.isEmpty) {
      return;
    } else {
      _pages++;
    }
    _first = first;
    _lines.values.forEach(_reach);
  }

  /// Loads older bars until [line] starts where the chart does. One loop for
  /// each line: more pages of the chart let it go on.
  Future<void> _reach(_Line line) async {
    final loader = line.loader, bars = line.bars.bars;
    if (loader == null || line.reaching) return;
    line.reaching = true;
    while (!line.closed && !bars.isEmpty && bars.time(0) > _first) {
      final chart = controller.loadedBars;
      if (chart.isEmpty) break; // another interval just now
      if (bars.time(0) > chart.time(chart.length - 1)) {
        if (line.ahead == _pagesAhead) break;
        line.ahead++;
      } else {
        if (line.pages >= _pages * _pagesPerPage) break;
        line.pages++;
      }
      final first = bars.time(0);
      await loader.loadOlder();
      if (line.closed || bars.isEmpty || !(bars.time(0) < first)) break;
    }
    line.reaching = false;
  }

  /// Loads line [id] anew, such as after an error.
  void retry(String id) {
    final line = _lines[id];
    if (line == null) return;
    line.close();
    _lines[id] = _Line();
    _start([id]);
  }

  /// Fills what is missing, such as after the app was in the background.
  void refresh() {
    for (final line in _lines.values) {
      line.loader?.refresh();
    }
    _others.refresh();
  }

  void dispose() {
    _closed = true;
    _others.dispose();
    controller.removeListener(_changed);
    main.removeListener(_later);
    for (final line in _lines.values) {
      line.close();
    }
    _lines.clear();
  }
}

/// One compared symbol while it is on the chart.
final class _Line {
  /// Shown nowhere: the loader needs a chart to fill.
  final bars = TradingChartController(volume: false);

  /// Null until the symbol is known.
  ChartLoader? loader;
  bool closed = false;

  /// What is on the chart.
  int epoch = -1;
  double first = double.nan;
  int length = 0;
  Bar? last;

  /// Older pages loaded for the chart's data set.
  int pages = 0;

  /// Those that are newer than all of the chart.
  int ahead = 0;
  bool reaching = false;

  void restart() => pages = ahead = 0;

  void close() {
    closed = true;
    loader?.dispose();
    bars.dispose();
  }
}
