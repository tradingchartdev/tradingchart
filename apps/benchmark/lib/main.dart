import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

const barCount = int.fromEnvironment('BARS', defaultValue: 50000);
const exitWhenDone = bool.fromEnvironment('EXIT');
const drawingCount = int.fromEnvironment('DRAWINGS');

/// How many of [catalogMix] to add.
const indicatorCount = int.fromEnvironment('INDICATORS');
const withUi = bool.fromEnvironment('UI');

/// Symbols in a watchlist beside the chart, with 50 quotes a second.
const watchCount = int.fromEnvironment('WATCHLIST');

/// More than 1: a whole terminal with that many live charts that share the
/// crosshair and the date range.
const chartCount = int.fromEnvironment('CHARTS');

/// Compared symbols, each with [barCount] bars and 10 prices a second.
const compareCount = int.fromEnvironment('COMPARE');

/// A replay with 10 steps a second in place of the panning.
const replay = bool.fromEnvironment('REPLAY');

final List<Indicator> catalogMix = [
  Bollinger(20),
  Ichimoku(),
  Supertrend(10),
  Vwap(),
  Rsi(14),
  Macd(),
  Stochastic(),
  Adx(),
];

void main() => runApp(const MaterialApp(home: BenchPage()));

List<Bar> randomWalk(int count, {int seed = 7}) {
  final rng = Random(seed);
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

class WatchSource extends ListSymbolSource {
  @override
  final symbols = [
    for (var i = 0; i < watchCount; i++) SymbolInfo(id: 'SYM$i', precision: 2),
  ];
  @override
  List<Timeframe> get timeframes => [Timeframe.minutes(1)];
  @override
  Future<List<Bar>> bars(SymbolInfo s, Timeframe t, {int? before}) async => [];
  @override
  Stream<PriceTick> ticks(SymbolInfo s) => const Stream.empty();

  /// The first 30 change: those on the screen, the hardest case.
  @override
  Stream<Map<String, SymbolQuote>> quotes(Set<String> ids) async* {
    SymbolQuote quote(int i) =>
        SymbolQuote(price: 100 + sin(i) * 2, previousClose: 100);
    yield {for (final (i, id) in ids.indexed) id: quote(i)};
    yield* Stream.periodic(
      const Duration(milliseconds: 20),
      (i) => {'SYM${i % min(30, watchCount)}': quote(i)},
    );
  }
}

/// Every symbol has [barCount] bars and 5 prices a second.
class LiveSource extends ListSymbolSource {
  @override
  final symbols = [
    for (var i = 0; i < chartCount; i++) SymbolInfo(id: 'SYM$i', precision: 5),
  ];
  @override
  List<Timeframe> get timeframes => [Timeframe.minutes(1)];
  @override
  Future<List<Bar>> bars(SymbolInfo s, Timeframe t, {int? before}) async =>
      before == null ? randomWalk(barCount, seed: s.id.hashCode) : [];
  @override
  Stream<PriceTick> ticks(SymbolInfo s) {
    final last = randomWalk(barCount, seed: s.id.hashCode).last;
    return Stream.periodic(
      const Duration(milliseconds: 200),
      (i) => (
        time: last.time + i * 200,
        price: last.close + sin(i / 5) * 0.0005,
        volume: 1.0,
      ),
    );
  }

  @override
  Stream<Map<String, SymbolQuote>> quotes(Set<String> ids) =>
      const Stream.empty();

  /// A state as if a user had chosen all this.
  MemoryStorage storage() => MemoryStorage()
    ..values['terminal'] = jsonEncode(
      TerminalState(
        watchlists: [
          Watchlist('Bench', [for (final s in symbols) WatchSymbol(s.id)]),
        ],
        layout: ChartLayout.menu[chartCount]!.last,
        sync: const SyncSwitches(range: true),
        charts: [
          for (final s in symbols)
            ChartSetup(symbol: s.id, timeframe: Timeframe.minutes(1)),
        ],
      ),
    );
}

class BenchPage extends StatefulWidget {
  const BenchPage({super.key});

  @override
  State<BenchPage> createState() => _BenchPageState();
}

/// 5 s of panning or replay, then 5 s of zooming in and out, with 10 ticks a second.
class _BenchPageState extends State<BenchPage>
    with SingleTickerProviderStateMixin {
  final _controller = TradingChartController(pricePrecision: 5);
  final _timings = <FrameTiming>[];
  late final Ticker _ticker;
  late final Timer _ticks;

  /// Milliseconds each step of the replay took, on and back. They run between
  /// frames, so the frame timings do not have them.
  final _on = <double>[], _back = <double>[];
  bool _stepping = replay;
  String _result = 'running ($barCount bars)';

  final _live = LiveSource();
  late final _storage = _live.storage();
  final _watched = WatchSource();
  late final _state = TerminalState(
    watchlists: [
      Watchlist('Bench', [for (final s in _watched.symbols) WatchSymbol(s.id)]),
    ],
  );

  @override
  void initState() {
    super.initState();
    if (chartCount < 2) _controller.setBars(randomWalk(barCount));
    _controller.addIndicator(Ema(20));
    for (var i = 0; i < compareCount; i++) {
      _controller
        ..addCompared(ComparedSeries(id: 'C$i', color: 0xFFE8710A + i * 60))
        ..setComparedBars('C$i', randomWalk(barCount, seed: i));
    }
    catalogMix.take(indicatorCount).forEach(_controller.addIndicator);
    if (drawingCount > 0) {
      _controller
        ..moveIndicator('volume', newPane: true)
        ..addIndicator(Sma(50), newPane: true)
        ..setDrawings(
          DrawingSet([for (var k = 0; k < drawingCount; k++) _drawing(k)]),
        );
    }
    if (replay) {
      final b = _controller.bars;
      _controller.setReplayTime(
        _controller.endOf(b.time(b.length - 200).toInt()),
      );
    }
    SchedulerBinding.instance.addTimingsCallback(_timings.addAll);
    _ticks = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (chartCount > 1) return; // it has its own prices
      if (_stepping) _step(_controller.nextReplayTime, _on);
      final all = _controller.loadedBars;
      final last = all[all.length - 1];
      _controller.updateLast(
        Bar(
          time: last.time,
          open: last.open,
          high: last.high + 0.00001,
          low: last.low,
          close: last.close + 0.00001,
          volume: last.volume + 1,
        ),
      );
      for (var i = 0; i < compareCount; i++) {
        final b = _controller.comparedBars('C$i');
        final close = b.close(b.length - 1) + 0.00001;
        _controller.updateCompared(
          'C$i',
          Bar(
            time: last.time,
            open: close,
            high: close,
            low: close,
            close: close,
          ),
        );
      }
    });
    _ticker = createTicker(_frame)..start();
  }

  void _step(int? time, List<double> into) {
    final watch = Stopwatch()..start();
    _controller.setReplayTime(time);
    into.add(watch.elapsedMicroseconds / 1000);
  }

  /// Drawing [k]: cycles through all tools, each about 30 bars wide, further
  /// back in time as k grows. Brushes have 2000 points and regressions read
  /// all bars.
  Drawing _drawing(int k) {
    final b = _controller.bars;
    final types = _controller.drawingTools.types.toList();
    final tool = _controller.drawingTools[types[k % types.length]]!;
    final freehand = tool.placement == ToolPlacement.freehand;
    final count = freehand
        ? 2000
        : tool.anchorCount < 0
        ? 5
        : tool.minAnchors;
    final width = tool.type == 'regressionTrend' ? b.length : 30;
    final from = b.length - 1 - k * 7;
    Anchor at(int j) {
      if (tool.paneFixed) return (time: k % 10 / 10, price: 0.1);
      final i = from - width * (count - 1 - j) / max(1, count - 1);
      final bar = i.round().clamp(0, b.length - 1);
      final swing = (freehand ? sin(j / 50) : (j.isOdd ? 1 : -1)) * 0.002;
      return (
        time: b.time(b.length - 1) - (b.length - 1 - i) * 60000,
        price: b.close(bar) + swing,
      );
    }

    return Drawing(
      id: 'b$k',
      tool: tool.type,
      style: tool.defaultStyle,
      props: tool.defaultProps,
      anchors: [for (var j = 0; j < count; j++) at(j)],
    );
  }

  void _frame(Duration elapsed) {
    final s = elapsed.inMilliseconds / 1000;
    final width =
        _controller.plotWidth ?? MediaQuery.sizeOf(context).width - 64;
    if (chartCount > 1) {
      _controller.crosshair.value = Offset(
        width * (0.5 + 0.4 * sin(s * 3)),
        80 + 40 * sin(s * 5),
      );
    }
    final v = _controller.viewport.value;
    if (s < 5 && replay) return;
    _stepping = false;
    if (s < 5) {
      _controller.viewport.value = v.pan(3);
    } else if (s < 10) {
      _controller.viewport.value = v.zoom(
        sin(s * 2) > 0 ? 1.02 : 0.98,
        width / 2,
        width,
      );
    } else {
      _finish();
    }
  }

  void _finish() {
    _ticker.stop();
    _ticks.cancel();
    SchedulerBinding.instance.removeTimingsCallback(_timings.addAll);
    for (var i = 0; replay && i < 20; i++) {
      _step(_controller.previousReplayTime, _back);
    }
    double pct(List<double> xs, int p) {
      final s = [...xs]..sort();
      return s.isEmpty ? 0 : s[((p / 100) * (s.length - 1)).round()];
    }

    final build = [
      for (final t in _timings) t.buildDuration.inMicroseconds / 1000,
    ];
    final raster = [
      for (final t in _timings) t.rasterDuration.inMicroseconds / 1000,
    ];
    final report = {
      'bars': barCount,
      'panes': _controller.panes.panes.length,
      'indicators': _controller.indicatorCount,
      'drawings': drawingCount,
      'ui': withUi || watchCount > 0,
      'watchlist': watchCount,
      'compared': compareCount,
      'charts': max(1, chartCount),
      'frames': _timings.length,
      if (replay)
        for (final p in [50, 90]) ...{
          'step_p$p': pct(_on, p),
          'back_p$p': pct(_back, p),
        },
      for (final p in [50, 90, 99]) ...{
        'build_p$p': pct(build, p),
        'raster_p$p': pct(raster, p),
      },
    };
    // ignore: avoid_print
    print('BENCH ${jsonEncode(report)}');
    setState(
      () => _result = const JsonEncoder.withIndent('  ').convert(report),
    );
    if (exitWhenDone) exit(0);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _ticks.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Expanded(
          child: chartCount > 1
              ? TradingTerminal(
                  source: _live,
                  storage: _storage,
                  controller: _controller,
                  onError: Error.throwWithStackTrace,
                )
              : withUi || watchCount > 0
              ? TradingChartScaffold(
                  controller: _controller,
                  title: 'BENCH',
                  leftWidth: 300,
                  leftBuilder: (_, _) => watchCount == 0
                      ? const Text('list')
                      : WatchlistPanel(
                          source: _watched,
                          state: _state,
                          onChange: (_) {},
                          onOpen: (_) {},
                          onAdd: () {},
                          onError: Error.throwWithStackTrace,
                        ),
                )
              : TradingChart(controller: _controller),
        ),
        Padding(padding: const EdgeInsets.all(8), child: Text(_result)),
      ],
    ),
  );
}
