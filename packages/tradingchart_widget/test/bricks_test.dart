import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

Bar at(int i, double c) =>
    Bar(time: i * 60000, open: c, high: c, low: c, close: c, volume: 1);

/// Works only on bars of time, and keeps what it saw.
final class TimeOnly extends Indicator {
  int seen = 0;
  @override
  String get id => 'time_only';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;
  @override
  bool get needsTime => true;
  @override
  int get hiddenCount => 1;
  @override
  final List<PlotSpec> plots = const [LinePlot(name: 'T', color: 0xFF4C8DF6)];
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    seen = bars.length;
    for (var i = fromIndex; i < bars.length; i++) {
      out[0][i] = out[1][i] = bars.close(i);
    }
  }

  @override
  List<Shape> shapes(PaneSpace space, BarData bars, List<Float64List> values,
          int from, int to) =>
      const [Segment((x: 0, y: 0), (x: 9, y: 9))];

  @override
  Map<String, Object?> toJson() => {'type': 'time_only'};
}

void main() {
  TradingChartController renko(List<Bar> bars, {double? size = 1}) =>
      TradingChartController()
        ..brickSize = size
        ..chartType = ChartType.renko
        ..setBars(bars);

  List<(double, double)> bodies(TradingChartController c) => [
        for (var i = 0; i < c.bars.length; i++)
          (c.bars.open(i), c.bars.close(i))
      ];

  /// What the chart shows is what a new one shows that got the same bars.
  void same(TradingChartController c, List<Bar> bars, {int? replay}) {
    final fresh = renko(bars, size: c.brickSizeInUse);
    if (replay != null) fresh.setReplayTime(replay);
    for (var k = 0; k < c.indicatorCount; k++) {
      if (c.indicatorAt(k).id != 'volume') fresh.addIndicator(c.indicatorAt(k));
    }
    expect(bodies(c), bodies(fresh));
    for (var k = 0; k < c.indicatorCount; k++) {
      final a = c.plotValues(k), b = fresh.plotValues(k);
      for (var p = 0; p < a.length; p++) {
        expect(a[p].toList().toString(), b[p].toList().toString());
        final n = c.bars.length - 1;
        expect(
            c.plotRange(k, p).query(0, n), fresh.plotRange(k, p).query(0, n));
      }
    }
    final n = c.bars.length - 1;
    expect(c.priceRange.query(0, n), fresh.priceRange.query(0, n));
  }

  test('bars are bricks, the loaded bars stay', () {
    final c = renko([at(0, 10), at(1, 13), at(2, 13.5)]);
    expect(bodies(c), [(10, 11), (11, 12), (12, 13), (13, 13.5)]);
    expect((c.loadedBars.length, c.timeBars.length), (3, 3));
    expect(c.viewport.value.rightIndex, 3 + 5);
    c.chartType = ChartType.candles;
    expect(c.bars.length, 3);
    expect(c.brickSizeInUse, isNull);
  });

  test('live prices: bricks and indicators are those of a new chart', () {
    final bars = sampleBars(300);
    final c = renko(bars.sublist(0, 100), size: 0.4)
      ..addIndicator(Ema(5))
      ..addIndicator(Osc());
    for (final b in bars.sublist(100)) {
      for (final price in [b.open, b.high, b.low, b.close]) {
        c.updateLast(Bar(
            time: b.time,
            open: b.open,
            high: b.high,
            low: b.low,
            close: price,
            volume: b.volume));
      }
    }
    same(c, bars);
  });

  test('older history in front: the view stays on its bricks', () {
    final bars = sampleBars(2000);
    final c = renko(bars.sublist(1000), size: 0.8)..addIndicator(Ema(5));
    final n = c.bars.length;
    c.viewport.value = ChartViewport(barSpacing: 8, rightIndex: n - 60);
    final seen = c.bars[n - 60];
    c.prependBars(bars.sublist(0, 1000));
    same(c, bars);
    expect(c.bars[c.viewport.value.rightIndex.round()], seen);
  });

  test('a replay cuts the bars, the bricks follow', () {
    final bars = sampleBars(400);
    final c = renko(bars, size: 0.5)
      ..interval = const Duration(minutes: 1)
      ..addIndicator(Ema(5));
    c.setReplayTime(bars[200].time);
    same(c, bars, replay: bars[200].time);
    expect(c.bars.close(c.bars.length - 1), bars[199].close);
    for (var k = 0; k < 40; k++) {
      c.setReplayTime(c.nextReplayTime);
    }
    same(c, bars, replay: bars[240].time);
    c.setReplayTime(c.previousReplayTime);
    same(c, bars, replay: bars[239].time);
    c.setReplayTime(null);
    same(c, bars);
  });

  test('the automatic size stays while the chart does', () {
    final bars = sampleBars(600);
    final c = renko(bars.sublist(300), size: null);
    final size = c.brickSizeInUse;
    expect(size, Bricks.usualSize(BarSeries()..setAll(bars.sublist(300))));
    c.prependBars(bars.sublist(0, 300));
    c.updateLast(at(bars.last.time ~/ 60000 + 1, 900));
    expect(c.brickSizeInUse, size);
    c.brickSize = 2;
    expect(c.brickSizeInUse, 2);
    c.brickSize = null;
    expect(c.brickSizeInUse, size);
    expect(() => c.brickSize = 0, throwsArgumentError);
  });

  test('another type keeps the moment that is seen', () {
    final bars = sampleBars(2000);
    final c = TradingChartController()..setBars(bars);
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 900);
    c
      ..brickSize = 0.5
      ..chartType = ChartType.renko;
    final t = c.timeAt(c.viewport.value.rightIndex);
    expect((t - bars[900].time).abs(), lessThan(20 * 60000));
    c.scrollToLast();
    c.chartType = ChartType.candles;
    expect(c.viewport.value.rightIndex, 1999 + 5);
  });

  test('the template keeps type and size', () {
    final c = renko(sampleBars(100), size: 0.5);
    final d = TradingChartController()..setBars(sampleBars(100));
    d.applyTemplate(c.template);
    expect((d.chartType, d.brickSize), (ChartType.renko, 0.5));
    expect(bodies(d), bodies(c));
  });

  test('an indicator that needs time gets the bars, and draws nothing', () {
    final x = TimeOnly();
    final c = renko([at(0, 10), at(1, 13)])..addIndicator(x);
    final k = c.indexOfIndicator(x.id);
    expect(x.seen, 2);
    c.updateLast(at(2, 14));
    expect(x.seen, 3);
    expect(c.plotValues(k)[0].every((v) => v.isNaN), isTrue);
    expect(c.plotValues(k)[0].length, c.bars.length);
    c.chartType = ChartType.candles;
    expect(c.plotValues(k)[0], [10, 13, 14]);
    expect(x.seen, 3);
  });

  testWidgets('draws both types, without a countdown', (tester) async {
    for (final type in [ChartType.renko, ChartType.range]) {
      final c = TradingChartController()
        ..chartType = type
        ..setBars(sampleBars(300));
      await tester.pumpWidget(host(TradingChart(controller: c)));
      c.updateLast(at(sampleBars(300).last.time ~/ 60000 + 1, 130));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
