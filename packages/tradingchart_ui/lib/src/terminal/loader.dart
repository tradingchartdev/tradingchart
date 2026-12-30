import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../style_parts.dart';
import 'retry.dart';

enum LoadStatus { idle, loading, ready, empty, failed }

/// Puts one symbol's bars and live prices on one chart: switching, older
/// history, bigger timeframes, broken connections. A replay changes nothing
/// here: it only hides bars. Tells its listeners about
/// [symbol], [timeframe] and [status].
class ChartLoader extends ChangeNotifier {
  ChartLoader(
      {required this.source,
      required this.controller,
      required this.onError,
      this.bidAsk,
      this.events}) {
    controller.drawings.addListener(_reachDrawings);
  }

  final SymbolSource source;
  final TradingChartController controller;
  final void Function(Object e, StackTrace s) onError;

  /// As [TradingTerminal.bidAsk].
  final Stream<BidAsk?> Function(SymbolInfo s)? bidAsk;

  /// As [TradingTerminal.events].
  final Stream<List<ChartEvent>> Function(SymbolInfo s)? events;

  /// Pages a first load that has a bar, or a filled gap, may take.
  static const _maxPages = 10;

  /// Built timeframes start with this many bars, if the pages allow.
  static const _firstBars = 150;

  /// Smaller bars that one built bar may need.
  static const _maxJoined = 1440;

  /// How far back a drawing may ask for bars, in bar lengths.
  static const _maxReach = 40000;

  SymbolInfo? _symbol;
  Timeframe? _timeframe;
  LoadStatus _status = LoadStatus.idle;
  SymbolInfo? get symbol => _symbol;
  Timeframe? get timeframe => _timeframe;
  LoadStatus get status => _status;

  /// The timeframe asked of the source.
  late Timeframe _from;

  /// Counts up with every [open] and at the end: older answers are dropped.
  int _run = 0;
  Completer<void> _switched = Completer();

  /// The time of the oldest bar the source gave, and whether there are more.
  int? _oldest;
  bool _ended = false;

  /// The source's bars before the first whole built one.
  List<Bar> _rest = [];
  Future<void>? _firstLoad;

  /// [_reachDrawings] is loading.
  bool _reaching = false;

  /// The running [loadOlder].
  Future<void>? _more;

  RetryStream<PriceTick>? _live;
  RetryStream<BidAsk?>? _quotes;
  RetryStream<List<ChartEvent>>? _happenings;

  /// Prices that wait for the bars before them; null: none need to.
  List<PriceTick>? _held;
  Timer? _again;

  /// Between two tries to load older bars.
  Timer? _pause;
  int _fills = 0;

  /// The source may have older bars than the loaded ones.
  bool get hasOlder => !_ended;

  bool get _built => _from != _timeframe;

  /// Those of [wanted] that [source] can serve.
  static List<Timeframe> offered(
          SymbolSource source, Iterable<Timeframe> wanted) =>
      [
        for (final t in wanted)
          if (_best(source, t) != null) t
      ];

  static Timeframe? _best(SymbolSource source, Timeframe t) {
    final has = source.timeframes;
    if (has.contains(t)) return t;
    Timeframe? best;
    for (final s in has) {
      if (t.canBuildFrom(s) &&
          t.duration.inSeconds / s.duration.inSeconds <= _maxJoined &&
          (best == null || s.compareTo(best) > 0)) {
        best = s;
      }
    }
    return best;
  }

  /// Shows [s] with bars of [t]; also to try again. Completes when the first
  /// bars are there or could not be loaded. Throws [ArgumentError] for a
  /// timeframe the source cannot serve.
  Future<void> open(SymbolInfo s, Timeframe t) {
    final from = _best(source, t);
    if (from == null) throw ArgumentError.value(t, 't', 'cannot be served');
    _stop();
    _switched = Completer();
    // Without one it is what was saved, with its scale.
    final same = _symbol == null || _symbol!.id == s.id;
    _symbol = s;
    controller.pip = s.pip;
    controller.bidAsk.value = null;
    controller.events.value = const [];
    _timeframe = t;
    _from = from;
    _oldest = null;
    _ended = false;
    _rest = [];
    _held = [];
    _fills = 0;
    // A size that fits one symbol does not fit another.
    if (!same) controller.brickSize = null;
    // The old bars first: a replay would cut them by the new length.
    controller
      ..setBars(const [])
      ..shows = (symbol: s.id, timeframe: t)
      ..fitScales(sameSymbol: same)
      ..barEnd = ((start) => barEnd(start, t))
      ..interval = t.duration;
    _set(LoadStatus.loading);
    _live = RetryStream(() => source.ticks(s),
        onData: _tick, onReopened: refresh, onError: onError);
    if (bidAsk case final of?) {
      _quotes = RetryStream(() => of(s),
          onData: (q) => controller.bidAsk.value = q, onError: onError);
    }
    if (events case final of?) {
      _happenings = RetryStream(() => of(s),
          onData: (e) => controller.events.value = e, onError: onError);
    }
    return _firstLoad = _load(_run);
  }

  void _set(LoadStatus s) {
    _status = s;
    notifyListeners();
  }

  Future<void> _load(int run) async {
    try {
      // Without an await for the others: they are asked at once.
      if (source case final SavedBarsSource s when await _showSaved(s, run)) {
        if (run != _run) return;
        if (!_built || controller.loadedBars.length >= _firstBars) return;
      }
      if (run != _run) return;
      for (var page = 1; !_ended; page++) {
        await _older(run);
        if (run != _run) return;
        final n = controller.loadedBars.length;
        if (n > 0 && _status == LoadStatus.loading) {
          _release();
          _set(LoadStatus.ready);
        }
        if (n > 0 && (!_built || n >= _firstBars || page >= _maxPages)) break;
      }
      if (_status == LoadStatus.loading) {
        _set(LoadStatus.empty);
        _release();
      }
    } catch (e, stack) {
      if (run != _run) return;
      onError(e, stack);
      if (_status == LoadStatus.loading) _set(LoadStatus.failed);
    } finally {
      if (run == _run) {
        _firstLoad = null;
        _reachDrawings();
      }
    }
  }

  /// Loads the bars back to the start of the drawings on the chart. Without
  /// them nobody knows how many there are, and a line would lean wrong.
  void _reachDrawings() {
    final bars = controller.loadedBars;
    if (_status != LoadStatus.ready ||
        _firstLoad != null ||
        _reaching ||
        _ended ||
        bars.isEmpty) {
      return;
    }
    final first = bars.time(0);
    final reach = _maxReach * _timeframe!.duration.inMilliseconds;
    var from = first;
    for (final d in controller.drawings.value.drawings) {
      final tool = controller.drawingTools[d.tool];
      if (tool == null ||
          tool.paneFixed ||
          d.hidden ||
          d.anchors.length < math.max(2, tool.minAnchors) ||
          !d.visibleFor(controller.interval)) {
        continue;
      }
      final start = d.anchors.map((a) => a.time).reduce(math.min);
      if (start < from &&
          first - start <= reach &&
          reachesPast(tool, d, bars, first)) {
        from = start;
      }
    }
    if (from == first) return;
    final run = _run;
    _reaching = true;
    loadUntil(bars.length + _maxReach, time: from).whenComplete(() {
      if (run == _run) _reaching = false;
    });
  }

  /// Shows what the device has and puts the newest page over it. Prices wait
  /// until then. False: it has nothing, or this is no longer asked for.
  Future<bool> _showSaved(SavedBarsSource source, int run) async {
    var saved = const <Bar>[];
    try {
      saved = _inOrder(await source.savedBars(_symbol!, _from));
    } catch (e, stack) {
      if (run == _run) onError(e, stack);
    }
    if (run != _run || saved.isEmpty) return false;
    _put(saved);
    if (controller.loadedBars.isEmpty) {
      _rest = [];
      _oldest = null;
      return false;
    }
    _set(LoadStatus.ready);
    try {
      final fresh = await _page(null);
      if (run != _run) return false;
      if (fresh.isNotEmpty) {
        final from = fresh.first.time;
        final view = controller.viewport.value;
        final moved = view.rightIndex < controller.bars.length - 1;
        // Of bricks there can be more or fewer now.
        final time = moved && controller.chartType.isBricks
            ? controller.timeAt(view.rightIndex)
            : null;
        // Saved ones that do not reach the new ones would leave a gap.
        final joins = saved.last.time >= from;
        _rest = [];
        _put([
          if (joins)
            for (final b in saved)
              if (b.time < from) b,
          ...fresh,
        ], again: true);
        if (moved && joins) {
          controller.viewport.value = time == null
              ? view
              : ChartViewport(
                  barSpacing: view.barSpacing,
                  rightIndex: controller.indexAt(time));
        }
      }
      _release();
    } catch (e, stack) {
      if (run != _run) return false;
      onError(e, stack);
      _fills = 1;
      _again = Timer(const Duration(seconds: 5), refresh);
    }
    return true;
  }

  /// The source's bars before [before], in order, once each. Empty: no more.
  Future<List<Bar>> _page(int? before) async =>
      _inOrder(await source.bars(_symbol!, _from, before: before), before);

  static List<Bar> _inOrder(List<Bar> page, [int? before]) {
    final byTime = {
      for (final b in page)
        if (before == null || b.time < before) b.time: b
    };
    return [for (final t in byTime.keys.toList()..sort()) byTime[t]!];
  }

  /// Loads one more page to the left.
  Future<void> _older(int run) async {
    final page = await _page(_oldest);
    if (run != _run) return;
    if (page.isEmpty) {
      _ended = true;
      _prepend(joinBars(_rest, _from, _timeframe!, complete: true));
      _rest = [];
      return;
    }
    _put(page);
  }

  /// [page] in front of what is there, or in its place.
  void _put(List<Bar> page, {bool again = false}) {
    if (!_built) {
      _prepend(page, again: again);
    } else {
      final all = [...page, ..._rest];
      final joined = joinBars(all, _from, _timeframe!);
      _prepend(joined, again: again);
      _rest = joined.isEmpty
          ? all
          : [
              for (final b in all)
                if (b.time < joined.first.time) b
            ];
    }
    _oldest = page.first.time;
  }

  void _prepend(List<Bar> bars, {bool again = false}) {
    if (bars.isEmpty) return;
    if (again || controller.loadedBars.isEmpty) {
      controller.setBars(bars);
      _syncInterval();
    } else {
      controller.prependBars(bars);
    }
  }

  /// For [TradingChart.onNeedHistory]: at least one more bar on the left, if
  /// there is one. After an error it tries again, like a broken stream. While
  /// one is running, that one: two would put the same page in front twice.
  Future<void> loadOlder() {
    if (_more case final running?) return running;
    late final Future<void> mine;
    mine = Future.any([_loadOlder(_run), _switched.future]).whenComplete(() {
      if (identical(_more, mine)) _more = null;
    });
    return _more = mine;
  }

  Future<void> _loadOlder(int run) async {
    await _firstLoad;
    if (run != _run || controller.loadedBars.isEmpty) return;
    final first = controller.loadedBars.time(0);
    var tries = 0;
    while (run == _run && !_ended && controller.loadedBars.time(0) == first) {
      try {
        await _older(run);
        tries = 0;
      } catch (e, stack) {
        if (run != _run) return;
        if (tries == 0) onError(e, stack);
        final waited = Completer<void>();
        _pause =
            Timer(Duration(seconds: math.min(30, 2 << tries)), waited.complete);
        tries = math.min(tries + 1, 4);
        await waited.future; // for ever after a switch; [_switched] is not
      }
    }
  }

  /// Loads until the chart has [count] bars, or all there are, or those since
  /// [time] (UTC ms). They come to
  /// the chart in one go: each page on its own would compute every indicator
  /// again. Stops at an error, with what it has by then.
  Future<void> loadUntil(int count, {double? time}) async {
    final run = _run;
    await _firstLoad;
    while (_more != null) {
      await _more;
    }
    if (run != _run || controller.loadedBars.isEmpty) return;
    late final Future<void> mine;
    mine = Future.any([_loadUntil(count, time, run), _switched.future])
        .whenComplete(() {
      if (identical(_more, mine)) _more = null;
    });
    return _more = mine;
  }

  Future<void> _loadUntil(int count, double? time, int run) async {
    final each =
        _timeframe!.duration.inMilliseconds / _from.duration.inMilliseconds;
    final need = (count - controller.loadedBars.length) * each;
    final pages = <List<Bar>>[];
    var got = 0, ended = _ended;
    try {
      while (!ended && got < need) {
        final oldest = pages.lastOrNull?.first.time ?? _oldest;
        if (time != null && oldest != null && oldest <= time) break;
        final page = await _page(oldest);
        if (run != _run) return;
        if (page.isEmpty) ended = true;
        if (page.isNotEmpty) pages.add(page);
        got += page.length;
      }
    } catch (e, stack) {
      if (run != _run) return;
      onError(e, stack);
    }
    if (pages.isNotEmpty) _put([for (final p in pages.reversed) ...p]);
    // The next one finds the end again, and keeps the bars that wait for it.
    if (ended && !_ended) await _older(run);
  }

  void _tick(PriceTick tick) {
    if (_status == LoadStatus.failed) return; // there is no chart to go on
    if (_held case final held?) {
      held.add(tick);
      return;
    }
    try {
      final bars = controller.loadedBars, n = bars.length;
      if (n == 0) {
        controller.setBars([firstBar(tick, _timeframe!)]);
        _syncInterval();
        _set(LoadStatus.ready);
        return;
      }
      final next = addTick(bars[n - 1], tick, _timeframe!);
      if (next == null) return;
      controller.updateLast(next);
      if (controller.loadedBars.length != n) _syncInterval();
    } catch (e, stack) {
      onError(e, stack); // such as a price that is not a number
    }
  }

  void _release() {
    final held = _held;
    _held = null;
    held?.forEach(_tick);
  }

  /// The last bar's real length: months differ.
  void _syncInterval() {
    final last =
        controller.loadedBars.time(controller.loadedBars.length - 1).toInt();
    final length = Duration(milliseconds: barEnd(last, _timeframe!) - last);
    if (controller.interval != length) controller.interval = length;
  }

  /// Loads the bars that are missing since the last one, such as after a
  /// broken connection. The view does not move.
  Future<void> refresh() async {
    final symbol = _symbol;
    if (symbol == null || _status == LoadStatus.loading) return;
    if (controller.loadedBars.isEmpty) return open(symbol, _timeframe!);
    if (_firstLoad != null || (_held != null && _again == null)) return;
    _again?.cancel();
    _again = null;
    _held ??= [];
    final run = _run;
    final last =
        controller.loadedBars.time(controller.loadedBars.length - 1).toInt();
    try {
      var found = await _page(null);
      for (var page = 1;
          run == _run && found.isNotEmpty && found.first.time > last;
          page++) {
        final older =
            page < _maxPages ? await _page(found.first.time) : const <Bar>[];
        if (run != _run) return;
        if (older.isEmpty) return await open(symbol, _timeframe!);
        found = [...older, ...found];
      }
      if (run != _run) return;
      final bars = _built ? joinBars(found, _from, _timeframe!) : found;
      for (final b in bars) {
        if (b.time >= last) controller.updateLast(b);
      }
      _syncInterval();
      _fills = 0;
      _release();
    } catch (e, stack) {
      if (run != _run) return;
      onError(e, stack);
      // Prices wait: after them the gap could not be filled. Not for ever.
      if (++_fills < 3) {
        _again = Timer(const Duration(seconds: 5), refresh);
      } else {
        _fills = 0;
        _release();
      }
    }
  }

  void _stop() {
    _run++;
    if (!_switched.isCompleted) _switched.complete();
    _live?.close();
    _quotes?.close();
    _happenings?.close();
    _again?.cancel();
    _again = null;
    _pause?.cancel();
    _firstLoad = null;
    _more = null;
    _reaching = false;
  }

  @override
  void dispose() {
    controller.drawings.removeListener(_reachDrawings);
    _stop();
    super.dispose();
  }
}
