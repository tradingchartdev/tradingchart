import 'dart:async';
import 'dart:math';

import 'package:tradingchart_ui/tradingchart_ui.dart';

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

/// Joins [bars] into bars of [periodMs]. A first one that may miss its
/// beginning is left out: older history brings it, whole.
List<Bar> aggregate(List<Bar> bars, int periodMs) {
  final out = <Bar>[];
  for (final b in bars) {
    final start = b.time - b.time % periodMs;
    if (out.isEmpty && b.time != start) continue;
    if (out.isEmpty || out.last.time != start) {
      out.add(
        Bar(
          time: start,
          open: b.open,
          high: b.high,
          low: b.low,
          close: b.close,
          volume: b.volume,
        ),
      );
    } else {
      final last = out.removeLast();
      out.add(
        Bar(
          time: start,
          open: last.open,
          high: max(last.high, b.high),
          low: min(last.low, b.low),
          close: b.close,
          volume: last.volume + b.volume,
        ),
      );
    }
  }
  return out;
}

/// Five made-up instruments.
List<Feed> demoFeeds() => [
  FakeFeed(),
  FakeFeed(title: 'BOREAS', seed: 11, price: 78.4, precision: 2),
  FakeFeed(title: 'COMET', seed: 13, price: 41250, precision: 1),
  FakeFeed(title: 'DRIFT', seed: 17, price: 152.35, precision: 3),
  FakeFeed(title: 'EMBER', seed: 19, price: 2310, precision: 2),
];

/// Random-walk 1-minute bars: works offline, used by tests and the demo.
class FakeFeed implements Feed {
  FakeFeed({
    this.title = 'AURORA',
    this.precision = 5,
    double price = 1.1,
    int seed = 7,
    int count = 20000,
  }) : _step = price / 1100,
       _all = _randomWalk(count, seed, price);

  /// How far a bar can move.
  final double _step;

  static const _page = 2000;
  final List<Bar> _all;

  @override
  final String title;
  @override
  final int precision;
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
      price += (rng.nextDouble() - 0.5) * _step / 5;
      return (time: time, price: price);
    });
  }

  static List<Bar> _randomWalk(int count, int seed, double price) {
    final rng = Random(seed);
    final step = price / 1100;
    final start = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
    var close = price;
    return List.generate(count, (i) {
      final open = close;
      close = open + (rng.nextDouble() - 0.5) * step;
      return Bar(
        time: start + i * 60000,
        open: open,
        high: max(open, close) + rng.nextDouble() * step / 2,
        low: min(open, close) - rng.nextDouble() * step / 2,
        close: close,
        volume: 100 + rng.nextDouble() * 900,
      );
    });
  }
}
