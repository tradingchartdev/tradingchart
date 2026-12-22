import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

const barCount = int.fromEnvironment('BARS', defaultValue: 50000);
const exitWhenDone = bool.fromEnvironment('EXIT');
const drawingCount = int.fromEnvironment('DRAWINGS');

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

class BenchPage extends StatefulWidget {
  const BenchPage({super.key});

  @override
  State<BenchPage> createState() => _BenchPageState();
}

/// 5 s of panning, then 5 s of zooming in and out, with 10 ticks a second.
class _BenchPageState extends State<BenchPage>
    with SingleTickerProviderStateMixin {
  final _controller = TradingChartController(pricePrecision: 5);
  final _timings = <FrameTiming>[];
  late final Ticker _ticker;
  late final Timer _ticks;
  String _result = 'running ($barCount bars)';

  @override
  void initState() {
    super.initState();
    _controller
      ..setBars(randomWalk(barCount))
      ..addIndicator(Ema(20));
    if (drawingCount > 0) {
      final b = _controller.bars;
      Anchor at(int i) {
        final k = i.clamp(0, b.length - 1);
        return (time: b.time(k), price: b.close(k));
      }

      _controller
        ..moveIndicator('volume', newPane: true)
        ..addIndicator(Sma(50), newPane: true)
        ..setDrawings(
          DrawingSet([
            for (var k = 0; k < drawingCount; k++)
              Drawing(
                id: 'b$k',
                tool: 'trendLine',
                anchors: [at(b.length - 1 - k * 7), at(b.length - 31 - k * 7)],
              ),
          ]),
        );
    }
    SchedulerBinding.instance.addTimingsCallback(_timings.addAll);
    _ticks = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final last = _controller.bars[_controller.bars.length - 1];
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
    });
    _ticker = createTicker(_frame)..start();
  }

  void _frame(Duration elapsed) {
    final s = elapsed.inMilliseconds / 1000;
    final width = MediaQuery.sizeOf(context).width - 64;
    final v = _controller.viewport.value;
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
      'drawings': drawingCount,
      'frames': _timings.length,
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
        Expanded(child: TradingChart(controller: _controller)),
        Padding(padding: const EdgeInsets.all(8), child: Text(_result)),
      ],
    ),
  );
}
