import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/background_painter.dart';
import 'package:tradingchart_widget/src/render/overlay_painter.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

const minute = 60000, hour = 60 * minute, day = 24 * hour;
final t0 = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;

List<Bar> bars(int n, int step, {int? start}) => [
      for (var i = 0; i < n; i++)
        Bar(
            time: (start ?? t0) + i * step,
            open: 100,
            high: 101 + i % 7,
            low: 99,
            close: 100.0 + i % 5,
            volume: 1)
    ];

void main() {
  /// Ten hours, a gap of two days, ten hours.
  final gap = [
    ...bars(10, hour),
    ...bars(10, hour, start: t0 + 9 * hour + 2 * day)
  ];

  test('time and index', () {
    final c = TradingChartController()..setBars(gap);
    for (final i in [-3.0, 0.0, 0.5, 7.25, 9.5, 19.0, 23.0]) {
      expect(c.indexAt(c.timeAt(i)), closeTo(i, 1e-9), reason: '$i');
    }
    expect(c.timeAt(-1), t0 - hour);
    expect(c.timeAt(0.5), t0 + hour / 2);
    expect(c.timeAt(9.5), t0 + 9 * hour + day);
    expect(c.timeAt(20), t0 + 18 * hour + 2 * day + hour);
    expect(c.barBefore(t0 - 1), -1);
    expect(c.barBefore(t0), 0);
    expect(c.barBefore(t0 + hour + 5), 1);
    expect(c.barBefore(t0 + day), 9);
    expect(c.barBefore(t0 + 99 * day), 19);
  });

  test('without bars or width nothing happens', () {
    final c = TradingChartController();
    expect(() => c.timeAt(0), throwsStateError);
    expect(() => c.indexAt(0), throwsStateError);
    expect(c.barBefore(5), -1);
    expect(c.visibleTimes, isNull);
    expect(c.crosshairBar, isNull);
    final before = c.viewport.value;
    c
      ..showUntil(5)
      ..showTimes(1, 5, width: 300)
      ..focus();
    expect(c.viewport.value, before);
    c.setBars(gap);
    final last = c.viewport.value;
    expect(c.visibleTimes, isNull);
    c
      ..showTimes(1, 5)
      ..showTimes(5, 5, width: 300)
      ..showTimes(6, 5, width: 300);
    expect(c.viewport.value, last);
    c.showUntil(t0 + 5.0 * hour);
    expect(c.viewport.value.rightIndex, 4);
  });

  Future<TradingChartController> pump(WidgetTester tester, List<Bar> list,
      {Size size = const Size(664, 300), Duration? interval}) async {
    final c = TradingChartController()
      ..interval = interval
      ..setBars(list);
    await tester.pumpWidget(
        host(TradingChart(key: UniqueKey(), controller: c), size: size));
    return c;
  }

  testWidgets('labels: whole days are dates in every time zone',
      (tester) async {
    final monday = DateTime.utc(2026, 12, 20, 22).millisecondsSinceEpoch;
    final c = TradingChartController()
      ..interval = const Duration(days: 1)
      ..setBars(bars(5, day, start: monday));
    Future<(String, List<String>)> labels(int hours) async {
      await tester.pumpWidget(host(TradingChart(
          key: UniqueKey(),
          controller: c,
          timeZoneOffset: Duration(hours: hours))));
      final painters = [
        for (final p
            in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
          p.painter
      ];
      return (
        painters.whereType<OverlayPainter>().single.formatTime(monday),
        painters.whereType<BackgroundPainter>().single.labels.texts.toList()
      );
    }

    c.viewport.value = const ChartViewport(rightIndex: 4, barSpacing: 90);
    for (final hours in [-8, 0, 7]) {
      final (cross, axis) = await labels(hours);
      expect(cross, 'Mon 21 Dec 2026', reason: '$hours');
      expect(axis, containsAll(['22', '23', '24', '25']), reason: '$hours');
      expect(axis, isNot(contains('20')), reason: '$hours');
    }
    c
      ..interval = const Duration(hours: 1)
      ..setBars(bars(5, hour, start: monday));
    expect((await labels(-8)).$1, 'Sun 20 Dec 2026 14:00');
    expect((await labels(7)).$1, 'Mon 21 Dec 2026 05:00');
  });

  testWidgets('two intervals meet at the right edge', (tester) async {
    final minutes = await pump(tester, bars(24 * 60, minute));
    final hours = await pump(tester, bars(24, hour));
    expect(minutes.plotWidth, isNull, reason: 'its chart is gone');
    expect(hours.plotWidth, 600);
    hours.viewport.value = const ChartViewport(rightIndex: 10);
    final to = hours.visibleTimes!.to;
    expect(to, t0 + 11 * hour);
    minutes.showUntil(to);
    expect(minutes.viewport.value.rightIndex, 10 * 60 + 59);
  });

  testWidgets('its own times change nothing', (tester) async {
    final c = await pump(tester, bars(3000, minute));
    for (final spacing in [0.5, 8.0, 100.0]) {
      final v = ChartViewport(barSpacing: spacing, rightIndex: 2900.25);
      c.viewport.value = v;
      final t = c.visibleTimes!;
      c.showTimes(t.from, t.to);
      expect(c.viewport.value.barSpacing, closeTo(spacing, 1e-6));
      expect(c.viewport.value.rightIndex, closeTo(2900.25, 1e-6));
    }
    c.viewport.value = const ChartViewport(rightIndex: 1000);
    final t = c.visibleTimes!;
    c.prependBars(bars(500, minute, start: t0 - 500 * minute));
    expect(c.visibleTimes!.from, closeTo(t.from, 1));
    expect(c.visibleTimes!.to, closeTo(t.to, 1));
    // More than fits: the right edge is right.
    c.showTimes(t0 - 400.0 * minute, t0 + 2900.0 * minute);
    expect(c.viewport.value.barSpacing, 0.5);
    expect(c.visibleTimes!.to, closeTo(t0 + 2900 * minute, 1));
    // Before all bars: the oldest ones.
    c.showUntil(t0 - 9.0 * day);
    expect(c.viewport.value.rightIndex, 2);
  });

  testWidgets('the bar under the crosshair', (tester) async {
    final c = await pump(tester, bars(200, minute));
    c.viewport.value = const ChartViewport(rightIndex: 150);
    expect(c.crosshairBar, isNull);
    c.crosshair.value = const Offset(596, 50);
    expect(c.crosshairBar, 150);
    c.crosshair.value = const Offset(610, 50); // the price axis
    expect(c.crosshairBar, isNull);
  });

  testWidgets('the crosshair goes on after the last bar', (tester) async {
    final c = await pump(tester, bars(200, minute));
    // Room for ten bars beside the last one.
    c.viewport.value = const ChartViewport(rightIndex: 209);
    expect(c.crosshairTime, isNull);
    void at(double index) => c.crosshair.value =
        Offset(c.viewport.value.indexToX(index, c.plotWidth!), 50);
    at(150);
    expect(c.crosshairTime, t0 + 150 * minute);
    at(205.2);
    expect(c.crosshairTime, t0 + 205 * minute);
    expect(c.crosshairBar, 199, reason: 'the legend keeps the last bar');
    // Months are not all as long.
    c
      ..barEnd = ((start) => barEnd(start, Timeframe.parse('1M')))
      ..setBars([
        for (var i = 0; i < 12; i++)
          Bar(
              time: DateTime.utc(2026, 1 + i).millisecondsSinceEpoch,
              open: 1,
              high: 1,
              low: 1,
              close: 1,
              volume: 1)
      ])
      ..viewport.value = const ChartViewport(rightIndex: 20);
    at(14);
    expect(c.crosshairTime, DateTime.utc(2027, 3).millisecondsSinceEpoch);
    // Before the first bar there is nothing.
    at(-3);
    expect(c.crosshairTime, DateTime.utc(2026).millisecondsSinceEpoch);
    // Nobody knows when the next brick comes.
    c
      ..barEnd = null
      ..chartType = ChartType.range
      ..setBars(bars(200, minute));
    final n = c.bars.length;
    c.viewport.value = ChartViewport(rightIndex: n + 9);
    at(n + 5);
    expect(c.crosshairTime, c.bars.time(n - 1));
  });

  testWidgets('a marked bar', (tester) async {
    final c = await pump(tester, sampleBars(120), size: const Size(600, 300));
    c.addIndicator(Osc());
    await tester.pump();
    final chart = find.byType(TradingChart);
    c.markedTime.value = c.bars.time(90).toInt();
    await tester.pump();
    await expectLater(chart, matchesGoldenFile('goldens/marked.png'));
    // No bar starts there.
    c.markedTime.value = c.bars.time(90).toInt() + 5;
    await tester.pump();
    await expectLater(chart, matchesGoldenFile('goldens/marked_none.png'));
    // The chart's own crosshair wins.
    c.crosshair.value = const Offset(200, 80);
    await tester.pump();
    await expectLater(chart, matchesGoldenFile('goldens/marked_crosshair.png'));
    c.markedTime.value = c.bars.time(90).toInt();
    await tester.pump();
    await expectLater(chart, matchesGoldenFile('goldens/marked_crosshair.png'));
  });

  testWidgets('from a price to its place and back', (tester) async {
    final fresh = TradingChartController();
    addTearDown(fresh.dispose);
    expect((fresh.priceToY(1), fresh.yToPrice(1)), (null, null)); // not shown
    final c = await pump(tester, sampleBars(120), size: const Size(600, 300));
    c.addIndicator(Osc());
    await tester.pump();
    c.crosshair.value = const Offset(200, 80);
    final price = c.crosshairPrice!;
    expect(c.yToPrice(80), price);
    expect(c.priceToY(price), closeTo(80, 1e-6));
    expect(c.yToPrice(260), isNull); // another pane
    expect(c.priceToY(price * 100), isNull);
    c.maximizePane(c.panes.panes.last.id);
    await tester.pump();
    expect(c.priceToY(price), isNull);
  });

  testWidgets('a marked price', (tester) async {
    final c = await pump(tester, sampleBars(120), size: const Size(600, 300));
    c.addIndicator(Osc());
    c.crosshair.value = const Offset(200, 80);
    await tester.pump();
    final price = c.crosshairPrice!;
    c.crosshair.value = const Offset(200, 260); // another pane
    expect(c.crosshairPrice, isNull);
    c.crosshair.value = null;
    expect(c.crosshairPrice, isNull);
    c
      ..markedTime.value = c.bars.time(90).toInt()
      ..markedPrice.value = price;
    await tester.pump();
    await expectLater(find.byType(TradingChart),
        matchesGoldenFile('goldens/marked_price.png'));
    c.markedPrice.value = 1e9; // off the scale
    await tester.pump();
    await expectLater(
        find.byType(TradingChart), matchesGoldenFile('goldens/marked.png'));
  });

  testWidgets('marking repaints without building', (tester) async {
    var builds = 0;
    final c = TradingChartController()..setBars(sampleBars(120));
    await tester.pumpWidget(host(TradingChart(
        controller: c,
        legendBuilder: (_, __) {
          builds++;
          return const SizedBox();
        })));
    final before = builds;
    for (var i = 100; i < 110; i++) {
      c.markedTime.value = c.bars.time(i).toInt();
      await tester.pump();
    }
    expect(builds, before);
  });

  testWidgets('tiny charts have no legend', (tester) async {
    for (final (size, legend) in const [
      (Size(1, 1), false),
      (Size(40, 40), false),
      (Size(64, 24), false),
      (Size(150, 120), false),
      (Size(200, 90), false),
      (Size(161, 101), true),
    ]) {
      final c = await pump(tester, sampleBars(50), size: size);
      c
        ..addIndicator(Osc())
        ..markedTime.value = c.bars.time(49).toInt();
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$size');
      expect(find.byType(DefaultLegend), legend ? findsOneWidget : findsNothing,
          reason: '$size');
    }
  });

  testWidgets('labels: each bar by the clock of its own time', (tester) async {
    final summer = DateTime.utc(2026, 7, 1, 12).millisecondsSinceEpoch;
    final winter = DateTime.utc(2026, 12, 1, 12).millisecondsSinceEpoch;
    final c = await pump(tester, bars(5, hour));
    c.offsetAt = PlaceClock.of('Europe/London')!.offset;
    await tester.pump();
    final cross = [
      for (final p in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
        if (p.painter case final OverlayPainter o) o.formatTime
    ].single;
    expect(cross(summer), 'Wed 1 Jul 2026 13:00');
    expect(cross(winter), 'Tue 1 Dec 2026 12:00');
  });

  testWidgets('focus', (tester) async {
    final a = TradingChartController()..setBars(sampleBars(50));
    final b = TradingChartController()..setBars(sampleBars(50));
    for (final c in [a, b]) {
      c
        ..addDrawing(const Drawing(
            id: 'x', tool: 'horizontalLine', anchors: [(time: 0, price: 100)]))
        ..select('x');
    }
    await tester.pumpWidget(host(Column(children: [
      Expanded(child: TradingChart(controller: a, autofocus: true)),
      Expanded(child: TradingChart(controller: b)),
    ])));
    await tester.pump();
    b.focus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    expect(a.drawings.value.drawings, hasLength(1));
    expect(b.drawings.value.drawings, isEmpty);
    await tester.pumpWidget(const SizedBox());
    b.focus();
  });

  test('showTimes of less than a few bars keeps the right edge', () {
    final c = TradingChartController()
      ..setBars([
        for (var i = 0; i < 100; i++)
          Bar(time: i * 86400000, open: 1, high: 1, low: 1, close: 1)
      ])
      ..showTimes(99.2 * 86400000, 99.4 * 86400000, width: 180);
    final v = c.viewport.value;
    expect(v.rightIndex, closeTo(98.4, 1e-6));
    c.dispose();
  });
}
