import 'package:flutter/foundation.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'cell.dart';
import 'loader.dart';
import 'state.dart';

/// Makes the charts of a layout follow the one the user moves, in time, and
/// marks the moment under the pointer in all of them, and the price in those
/// of the same symbol.
final class ChartSync {
  /// Older pages that one movement may load for a chart that follows.
  static const _maxPages = 10;

  SyncSwitches _switches = const SyncSwitches();
  final _followers = <ChartCell, _Follower>{};

  /// The one the user touched last.
  ChartCell? _leader;

  /// What all show, once it is known.
  ({double from, double to})? _common;

  /// [_common] is what the leader shows. Not so when it leads but was not
  /// moved yet: it may be unable to show all of it.
  bool _owns = false;

  /// Charts are being moved from here.
  bool _following = false;

  /// The one with the pointer.
  ChartCell? _pointed;

  bool get _on => _switches.time || _switches.range;

  /// Follows [s]. What is new starts from [leader].
  void switchTo(SyncSwitches s, ChartCell leader) {
    final fresh = (s.time && !_switches.time) || (s.range && !_switches.range);
    _switches = s;
    if (!_on) {
      _common = null;
    } else if (fresh) {
      _leader = leader;
      _common = null;
      _take();
    }
    _mark();
  }

  void attach(ChartCell c) {
    final f = _Follower(() => _barsChanged(c), () => _moved(c),
        () => _pointerMoved(c), () => _statusChanged(c));
    _followers[c] = f;
    c.controller.addListener(f.barsChanged);
    c.controller.viewport.addListener(f.moved);
    c.controller.crosshair.addListener(f.pointed);
    c.loader.addListener(f.status);
  }

  void detach(ChartCell c) {
    final f = _followers.remove(c)!;
    c.controller.removeListener(f.barsChanged);
    c.controller.viewport.removeListener(f.moved);
    c.controller.crosshair.removeListener(f.pointed);
    c.loader.removeListener(f.status);
    if (_leader == c) _leader = null;
    if (_pointed == c) {
      _pointed = null;
      _mark();
    }
  }

  /// The user is about to move [c].
  void lead(ChartCell c) {
    if (c == _leader) return;
    _leader = c;
    _owns = false;
  }

  /// After a frame: charts that have another width now show the same again.
  void laidOut() {
    var changed = false;
    _followers.forEach((c, f) {
      changed = changed || f.width != c.controller.plotWidth;
      f.width = c.controller.plotWidth;
    });
    if (!changed || !_on) return;
    _owns || _common == null ? _take() : _followAll();
  }

  static bool _ready(ChartCell c) =>
      c.loader.status == LoadStatus.ready && !c.controller.bars.isEmpty;

  static double _first(ChartCell c) =>
      c.controller.bars.isEmpty ? double.nan : c.controller.bars.time(0);

  void _moved(ChartCell c) {
    if (c == _pointed) _mark();
    if (_following || !_on || !_ready(c)) return;
    final f = _followers[c]!, leads = c == _leader;
    // Older bars and new prices move a chart too: that is not the user.
    final older = f.first != _first(c);
    final other = older || f.length != c.controller.bars.length;
    if (leads && (_owns || !other)) return _take();
    // Closer to what it should show. Without the loop here, it could ask for
    // older bars without end.
    if (older ? f.loading : _owns) _show(c);
  }

  /// The bars changed, and the chart has moved for it.
  void _barsChanged(ChartCell c) {
    _followers[c]!
      ..first = _first(c)
      ..length = c.controller.bars.length;
    // The price under a pointer that rests can be another one now.
    if (c == _pointed) _mark();
    // A replay can show the first bar of a chart, and hide them all.
    if (c.controller.replayTime != null) _statusChanged(c);
  }

  void _statusChanged(ChartCell c) {
    final f = _followers[c]!, ready = _ready(c);
    if (ready == f.ready) return;
    f.ready = ready;
    if (!ready) return;
    _mark();
    if (!_on) return;
    if (_common == null) {
      if (c == _leader) _take();
      return;
    }
    // It may be unable to show all of it.
    if (c == _leader) _owns = false;
    _follow(c);
  }

  /// All go where the leader is.
  void _take() {
    final c = _leader;
    if (c == null || !_ready(c)) return;
    final times = c.controller.visibleTimes;
    if (times == null) return;
    _common = times;
    _owns = true;
    _followAll();
  }

  void _followAll() {
    for (final c in _followers.keys) {
      if (c != _leader || !_owns) _follow(c);
    }
  }

  void _follow(ChartCell c) {
    if (!_ready(c)) return;
    _show(c);
    _followers[c]!.pages = _maxPages;
    _loadOlder(c);
  }

  void _show(ChartCell c) {
    final common = _common;
    if (common == null) return;
    final width = _leader?.controller.plotWidth;
    _following = true;
    try {
      _switches.range
          ? c.controller.showTimes(common.from, common.to, width: width)
          : c.controller.showUntil(common.to, width: width);
    } finally {
      _following = false;
    }
  }

  /// Whether [c] has no bars where its left edge is.
  bool _isShort(ChartCell c) {
    final width = c.controller.plotWidth ?? _leader?.controller.plotWidth;
    return width != null && c.controller.viewport.value.xToIndex(0, width) < 0;
  }

  /// One loop per chart: a movement while it runs gives it more pages.
  Future<void> _loadOlder(ChartCell c) async {
    final f = _followers[c]!;
    if (f.loading) return;
    f.loading = true;
    final loader = c.loader, symbol = loader.symbol, t = loader.timeframe;
    while (_common != null && f.pages > 0 && _isShort(c)) {
      f.pages--;
      final first = _first(c);
      await loader.loadOlder();
      if (_followers[c] != f ||
          c.loader != loader ||
          loader.symbol != symbol ||
          loader.timeframe != t ||
          !(_first(c) < first)) {
        break;
      }
    }
    f.loading = false;
  }

  void _pointerMoved(ChartCell c) {
    if (c.controller.crosshair.value != null) {
      _pointed = c;
    } else if (c == _pointed) {
      _pointed = null;
    } else {
      return;
    }
    _mark();
  }

  void _mark() {
    final from = _switches.crosshair ? _pointed : null;
    final start = from?.controller.crosshairTime, t = from?.loader.timeframe;
    final end = start == null || t == null ? null : barEnd(start, t);
    final price = from?.controller.crosshairPrice;
    final symbol = from?.loader.symbol?.id;
    for (final c in _followers.keys) {
      c.controller.markedPrice.value =
          c == from || c.loader.symbol?.id != symbol ? null : price;
      final t = c.loader.timeframe;
      c.controller.markedTime.value =
          c == from || start == null || end == null || t == null
              ? null
              : markFor(c.controller, t, start, end);
    }
  }
}

/// The start of the bar of [c] that holds [start], or else of its first one
/// before [end]. After its last bar [start] itself. Null: it has no such bar.
@visibleForTesting
int? markFor(TradingChartController c, Timeframe t, int start, int end) {
  final i = c.barBefore(start), bars = c.bars;
  if (i >= 0) {
    final time = bars.time(i).toInt();
    if (start < barEnd(time, t)) return time;
    if (i == bars.length - 1) return start;
  }
  return i + 1 < bars.length && bars.time(i + 1) < end
      ? bars.time(i + 1).toInt()
      : null;
}

final class _Follower {
  _Follower(this.barsChanged, this.moved, this.pointed, this.status);

  final VoidCallback barsChanged;
  final VoidCallback moved;
  final VoidCallback pointed;
  final VoidCallback status;

  /// Its first bar and their number, before a change.
  double first = double.nan;
  int length = 0;
  double? width;
  bool ready = false;

  int pages = 0;
  bool loading = false;
}
