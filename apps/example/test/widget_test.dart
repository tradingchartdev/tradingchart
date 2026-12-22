import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_example/feed.dart';
import 'package:tradingchart_example/main.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

/// Answers history when the test says so. Never ticks.
class SlowFeed implements Feed {
  SlowFeed(this.title, this.price);

  @override
  final String title;
  final double price;
  final answer = Completer<void>();

  @override
  int get precision => 2;
  @override
  int get periodMs => 60000;

  @override
  Future<List<Bar>> history({int? before}) async {
    if (before != null) return const [];
    await answer.future;
    return [
      for (var i = 0; i < 120; i++)
        Bar(
          time: i * 60000,
          open: price,
          high: price + 1,
          low: price - 1,
          close: price,
        ),
    ];
  }

  @override
  Stream<Tick> ticks() => const Stream.empty();
}

void main() {
  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is UiButton && w.label == label);
  TradingChartController chart(WidgetTester tester) =>
      tester.widget<TradingChart>(find.byType(TradingChart)).controller;

  /// Not pumpAndSettle: the feed timers never settle.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('runs with live ticks; template JSON', (tester) async {
    final feeds = demoFeeds();
    expect(feeds.map((f) => f.title).toSet(), hasLength(5));
    await tester.pumpWidget(
      ExampleApp(feed: feeds.first, more: feeds.sublist(1)),
    );
    await tester.pump();
    final before = chart(tester).bars.length;
    await tester.pump(const Duration(seconds: 12));
    expect(chart(tester).bars.length, greaterThan(before));
    for (final f in feeds) {
      expect(find.text(f.title), findsWidgets);
    }
    await tester.tap(button('Template JSON'));
    await settle(tester);
    expect(find.textContaining('"type": "template"'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox()); // cancels the feeds
  });

  testWidgets('timeframes are built from the 1m bars', (tester) async {
    await tester.pumpWidget(ExampleApp(feed: FakeFeed()));
    await tester.pump();
    final minutes = chart(tester).bars.length;
    await tester.tap(button('Timeframe'));
    await settle(tester);
    await tester.tap(find.text('15m'));
    await settle(tester);
    final bars = chart(tester).bars;
    expect(bars.length, closeTo(minutes / 15, 2));
    expect(chart(tester).interval, const Duration(minutes: 15));
    for (var i = 0; i < bars.length; i++) {
      expect(bars.time(i) % (15 * 60000), 0);
    }
    // Older history lands before it, in whole bars.
    final first = bars.time(0);
    chart(tester).viewport.value = const ChartViewport(rightIndex: 20);
    await tester.pump();
    await tester.drag(find.byType(TradingChart), const Offset(100, 0));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(chart(tester).bars.time(0), lessThan(first));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('drawings belong to their instrument', (tester) async {
    final a = SlowFeed('AAA', 100)..answer.complete();
    final b = SlowFeed('BBB', 200)..answer.complete();
    await tester.pumpWidget(ExampleApp(feed: a, more: [b]));
    await settle(tester);
    final c = chart(tester);
    c.addDrawing(
      const Drawing(
        id: 'x',
        tool: 'horizontalLine',
        anchors: [(time: 0, price: 100)],
      ),
    );
    await tester.tap(find.text('BBB'));
    await settle(tester);
    expect(c.bars.close(0), 200);
    expect(c.drawings.value.drawings, isEmpty);
    await tester.tap(find.text('AAA'));
    await settle(tester);
    expect(c.bars.close(0), 100);
    expect(c.drawings.value.drawings.single.id, 'x');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('switching quickly ends on the last one tapped', (tester) async {
    final feeds = [
      for (final (i, n) in ['AAA', 'BBB', 'CCC'].indexed)
        SlowFeed(n, 100.0 * (i + 1)),
    ];
    await tester.pumpWidget(ExampleApp(feed: feeds[0], more: feeds.sublist(1)));
    await tester.pump();
    await tester.tap(find.text('BBB'));
    await tester.pump();
    await tester.tap(find.text('CCC'));
    await tester.pump();
    for (final f in [feeds[2], feeds[0], feeds[1]]) {
      f.answer.complete();
      await settle(tester);
      expect(chart(tester).bars.close(0), 300);
    }
    await tester.pumpWidget(const SizedBox());
  });

  test('mergeTick updates the open bar and starts new ones', () {
    const last = Bar(time: 60000, open: 1, high: 2, low: 1, close: 1.5);
    expect(
      mergeTick(last, 90000, 3, 60000),
      const Bar(time: 60000, open: 1, high: 3, low: 1, close: 3, volume: 1),
    );
    expect(mergeTick(last, 30000, 0.5, 60000).time, 60000); // late tick
    expect(
      mergeTick(last, 125000, 4, 60000),
      const Bar(time: 120000, open: 4, high: 4, low: 4, close: 4, volume: 1),
    );
  });

  test('aggregate joins bars and drops a first one that is not whole', () {
    Bar bar(int minute, double close) => Bar(
      time: minute * 60000,
      open: close - 1,
      high: close + 2,
      low: close - 2,
      close: close,
      volume: 10,
    );
    final bars = [for (var m = 3; m < 12; m++) bar(m, m.toDouble())];
    expect(aggregate(bars, 60000), bars);
    // A gap after the first bar changes nothing.
    expect(
      aggregate([bar(0, 1), bar(10, 2), bar(11, 3)], 300000),
      hasLength(2),
    );
    expect(aggregate(bars, 5 * 60000), const [
      Bar(time: 300000, open: 4, high: 11, low: 3, close: 9, volume: 50),
      Bar(time: 600000, open: 9, high: 13, low: 8, close: 11, volume: 20),
    ]);
    expect(aggregate(const [], 300000), isEmpty);
  });
}
