import 'dart:async';
import 'dart:math';

import 'package:tradingchart_flutter/tradingchart_flutter.dart';

typedef Tick = ({int time, double price});

/// Where the example gets prices. The chart package itself never fetches:
/// this is the app's job.
abstract interface class Feed {
  String get title;
  int get precision;
  int get periodMs;

  /// Newest page when [before] is null, else bars older than [before].
  Future<List<Bar>> history({int? before});

  Stream<Tick> ticks();
}

/// Folds a tick into the last bar of [periodMs]-long bars. A tick older than
/// the last bar (late delivery) updates the last bar.
Bar mergeTick(Bar last, int time, double price, int periodMs) {
  final start = time - time % periodMs;
  if (start <= last.time) {
    return Bar(
      time: last.time,
      open: last.open,
      high: max(last.high, price),
      low: min(last.low, price),
      close: price,
      volume: last.volume + 1,
    );
  }
  return Bar(
    time: start,
    open: price,
    high: price,
    low: price,
    close: price,
    volume: 1,
  );
}

/// Random-walk 1-minute bars: works offline, used by tests and the demo.
class FakeFeed implements Feed {
  FakeFeed({int count = 50000}) : _all = _randomWalk(count);

  static const _page = 2000;
  final List<Bar> _all;

  @override
  String get title => 'EURUSD 1m (fake data)';
  @override
  int get precision => 5;
  @override
  int get periodMs => 60000;

  @override
  Future<List<Bar>> history({int? before}) async {
    if (before != null) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    var end = _all.length;
    if (before != null) {
      while (end > 0 && _all[end - 1].time >= before) {
        end--;
      }
    }
    return _all.sublist(max(0, end - _page), end);
  }

  /// 4 ticks a second, 3 simulated seconds apart: a new bar every 5 s.
  @override
  Stream<Tick> ticks() {
    final rng = Random(1);
    var time = _all.last.time + 1;
    var price = _all.last.close;
    return Stream.periodic(const Duration(milliseconds: 250), (_) {
      time += 3000;
      price += (rng.nextDouble() - 0.5) * 0.0002;
      return (time: time, price: price);
    });
  }

  static List<Bar> _randomWalk(int count) {
    final rng = Random(7);
    final start = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
    var close = 1.1;
    return List.generate(count, (i) {
      final open = close;
      close = open + (rng.nextDouble() - 0.5) * 0.001;
      return Bar(
        time: start + i * 60000,
        open: open,
        high: max(open, close) + rng.nextDouble() * 0.0005,
        low: min(open, close) - rng.nextDouble() * 0.0005,
        close: close,
        volume: 100 + rng.nextDouble() * 900,
      );
    });
  }
}
