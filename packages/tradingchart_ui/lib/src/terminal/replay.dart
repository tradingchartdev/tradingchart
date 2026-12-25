import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'cell.dart';
import 'loader.dart';

/// Moves all charts of a terminal through the past together: each shows only
/// the bars that had ended at the moment.
final class Replay extends ChangeNotifier {
  Replay(
      {required this.cells,
      required this.active,
      required this.clock,
      required Duration speed})
      : _speed = speed;

  final List<ChartCell> Function() cells;

  /// Steps are bars of this one.
  final ChartCell Function() active;
  final DateTime Function() clock;

  /// Milliseconds for one bar.
  static const speeds = [100, 200, 500, 1000, 2000, 5000, 10000];

  /// Older pages that a chart may load to get to the moment, for each symbol
  /// and interval it opens.
  static const _maxPages = 100;

  static const _present = 'You are at the present';
  static const _tooFar = 'That date cannot be reached. Try a bigger interval.';

  final _charts = <ChartCell, _Chart>{};
  int? _time;

  /// The moment before picking another one.
  int? _before;
  bool _picking = false;
  String? _message;
  Timer? _timer;
  Duration _speed;

  /// The running [goTo]. Another one ends the older.
  _Going? _going;

  /// The moment that shows (UTC ms). Null: live, also while picking.
  int? get time => _time;
  bool get picking => _picking;
  bool get playing => _timer != null;
  bool get going => _going != null;
  bool get on => _time != null || _picking || going;

  /// For the user, in English. It goes with the next action.
  String? get message => _message;

  /// The time for one bar.
  Duration get speed => _speed;
  set speed(Duration value) {
    _speed = value;
    _message = null;
    if (playing) _play();
    notifyListeners();
  }

  void attach(ChartCell c) {
    final loader = c.loader;
    void changed() => _loaderChanged(c);
    loader.addListener(changed);
    _charts[c] = _Chart(() => loader.removeListener(changed));
    if (_time != null) c.controller.setReplayTime(_time);
    _reach(c);
  }

  void detach(ChartCell c) {
    final chart = _charts.remove(c);
    if (chart == null) return;
    chart.unlisten();
    c.controller.setReplayTime(null);
    if (chart == _going?.chart) {
      _going = null;
      notifyListeners();
    }
  }

  void _loaderChanged(ChartCell c) {
    final chart = _charts[c]!;
    if (c.loader.status == LoadStatus.loading) {
      chart.pages = _maxPages;
      if (_going?.chart == chart) {
        _going = null;
        notifyListeners();
      }
    }
    _reach(c);
  }

  static bool _isReady(ChartCell c) =>
      c.loader.status == LoadStatus.ready && !c.controller.loadedBars.isEmpty;

  bool _isBefore(ChartCell c) =>
      _time != null && _isReady(c) && c.controller.bars.isEmpty;

  /// It loads older bars, to get to the moment. A page that nobody waits for
  /// any more may still be on its way.
  bool isReaching(ChartCell c) =>
      (_charts[c]?.reaching ?? false) && _isBefore(c);

  /// It has no bars at the moment.
  bool isOut(ChartCell c) => !isReaching(c) && _isBefore(c);

  /// One loop for each chart: it asks for the moment of now each time.
  Future<void> _reach(ChartCell c) async {
    final chart = _charts[c];
    bool wanted() =>
        _charts[c] == chart &&
        _isBefore(c) &&
        c.loader.hasOlder &&
        chart!.pages > 0;
    if (chart == null || chart.reaching || !wanted()) return;
    chart.reaching = true;
    notifyListeners();
    while (wanted()) {
      chart.pages--;
      await c.loader.loadOlder();
    }
    chart.reaching = false;
    if (_charts[c] == chart) notifyListeners();
  }

  /// At [time] from the start: each chart loads its bars until then.
  void resume(int time) => _moveTo(time);

  void _moveTo(int time, {bool reveal = false}) {
    _time = time;
    for (final c in cells()) {
      final chart = c.controller..setReplayTime(time);
      if (reveal && chart.viewport.value.rightIndex < chart.bars.length - 1) {
        chart.scrollToLast();
      }
      _reach(c);
    }
    notifyListeners();
  }

  /// All bars show again, and wait for [picked].
  void pick() {
    if (_picking) return;
    _rest();
    _before = _time;
    _time = null;
    _picking = true;
    for (final c in cells()) {
      final empty = c.controller.bars.isEmpty;
      c.controller
        ..cancelDrawing()
        ..select(null)
        ..setReplayTime(null, keepView: true);
      if (empty) c.controller.scrollToLast(); // it had no view to keep
    }
    notifyListeners();
  }

  /// The end of the last bar of [c] that is over; null: there is none.
  int? _lastEnd(ChartCell c) {
    final chart = c.controller, bars = chart.loadedBars;
    final now = clock().millisecondsSinceEpoch;
    for (var i = bars.length - 1; i >= 0; i--) {
      final end = chart.endOf(bars.time(i).toInt());
      if (end <= now) return end;
    }
    return null;
  }

  /// The user picked the bar of [c] that starts at [start]: it is the last one
  /// that shows.
  void picked(ChartCell c, int start) {
    final last = _lastEnd(c);
    if (!_picking || last == null) return;
    _rest();
    _picking = false;
    _moveTo(math.min(c.controller.endOf(start), last), reveal: true);
  }

  void cancelPick() {
    if (!_picking) return;
    _rest();
    _picking = false;
    _before == null ? notifyListeners() : _moveTo(_before!);
  }

  /// Shows [time], once the active chart has bars from then. After the last
  /// finished bar: that one.
  Future<void> goTo(int time) async {
    _rest();
    final c = active(), chart = _charts[c];
    final last = _isReady(c) ? _lastEnd(c) : null;
    if (chart == null || last == null) return _say(_tooFar);
    final to = math.min(time, last), bars = c.controller.loadedBars;
    bool there() => c.controller.endOf(bars.time(0).toInt()) <= to;
    if (!there()) {
      final mine = _going = _Going(chart);
      notifyListeners();
      while (
          _going == mine && !there() && c.loader.hasOlder && chart.pages > 0) {
        chart.pages--;
        await c.loader.loadOlder();
      }
      if (_going != mine) return;
      _going = null;
      if (!there()) return _say(_tooFar);
    }
    _picking = false;
    _moveTo(to, reveal: true);
  }

  void _say(String message) {
    _message = message;
    notifyListeners();
  }

  /// The active chart can make a step.
  bool get _canStep {
    final c = active();
    return _time != null && _isReady(c) && !isReaching(c);
  }

  /// The moment one bar later; null: that one is not over, or not there.
  int? get _next {
    final next = active().controller.nextReplayTime;
    return next == null || next > clock().millisecondsSinceEpoch ? null : next;
  }

  void stepForward() {
    if (!_canStep) return;
    _message = null;
    if (_next case final next?) return _moveTo(next);
    pause();
    _say(_present);
  }

  void stepBack() {
    if (!_canStep) return;
    pause();
    _message = null;
    final before = active().controller.previousReplayTime;
    before == null ? notifyListeners() : _moveTo(before);
  }

  void toggle() {
    if (playing) return pause();
    if (_time == null) return;
    _message = null;
    if (_canStep && _next == null) return _say(_present);
    _play();
    notifyListeners();
  }

  void _play() {
    _timer?.cancel();
    _timer = Timer.periodic(_speed, (_) => stepForward());
  }

  void pause() {
    if (!playing) return;
    _timer?.cancel();
    _timer = null;
    notifyListeners();
  }

  /// Nothing goes on by itself, and nothing is said.
  void _rest() {
    _timer?.cancel();
    _timer = null;
    _going = null;
    _message = null;
  }

  /// Live again, at the last bar.
  void stop() {
    if (!on) return;
    _rest();
    final was = _time ?? (_picking ? _before : null);
    _time = null;
    _picking = false;
    for (final c in cells()) {
      c.controller.setReplayTime(null);
      if (was != null) c.controller.scrollToLast();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _rest();
    for (final c in [..._charts.keys]) {
      detach(c);
    }
    super.dispose();
  }
}

final class _Chart {
  _Chart(this.unlisten);

  final void Function() unlisten;
  int pages = Replay._maxPages;
  bool reaching = false;
}

final class _Going {
  _Going(this.chart);

  final _Chart chart;
}
