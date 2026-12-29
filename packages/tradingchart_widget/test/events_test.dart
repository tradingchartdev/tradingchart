import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/events.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

void main() {
  late TradingChartController c;

  /// [at]: minutes from the first of 60 bars of a minute.
  ChartEvent event(int at, {int rank = 0}) => ChartEvent(
      time: c.bars.time(0).toInt() + at * 60000 + 5000,
      kind: 'Results',
      color: 0xFFFF0000,
      rank: rank,
      mark: const ColoredBox(color: Color(0xFF00FF00)),
      details: (_, known) => Text('$at ${known ? 'known' : 'to come'}'));

  Future<void> show(WidgetTester tester, {void Function(int)? onPick}) async {
    c = TradingChartController(volume: false)..setBars(sampleBars(60));
    c.viewport.value = const ChartViewport(barSpacing: 10, rightIndex: 65);
    addTearDown(c.dispose);
    await tester.pumpWidget(host(TradingChart(
        controller: c,
        onPickBar: onPick,
        timeZoneOffset: const Duration(hours: 7),
        clock: () => DateTime.utc(2026, 12, 1, 1))));
  }

  final marks = find.byWidgetPredicate((w) =>
      w is Semantics && (w.properties.label ?? '').startsWith('Results'));
  double xOf(int bar) => c.viewport.value.indexToX(bar.toDouble(), 736);

  testWidgets('marks at past and future bars; none far away or before the bars',
      (tester) async {
    await show(tester);
    c.events.value = [event(-3), event(30), event(62), event(500)];
    await tester.pump();
    expect([
      for (var i = 0; i < marks.evaluate().length; i++)
        tester.getCenter(marks.at(i)).dx
    ], [
      xOf(30),
      xOf(62)
    ]);
    expect(tester.getRect(marks.first).bottom, lessThan(400 - 24));

    c.theme = c.theme.copyWith(showEvents: false);
    await tester.pump();
    expect(marks, findsNothing);
    c.theme = c.theme.copyWith(showEvents: true);
    c.chartType = ChartType.renko;
    await tester.pump();
    expect(marks, findsNothing);
    c.chartType = ChartType.candles;
    c.interval = const Duration(days: 7);
    await tester.pump();
    expect(marks, findsNothing);
  });

  testWidgets('close ones share the mark of the highest rank', (tester) async {
    await show(tester);
    c.events.value = [event(30), event(31, rank: 2), event(31), event(40)];
    final groups = eventGroups(c, 736);
    expect([for (final g in groups) (g.bar, g.events.length, g.top.rank)],
        [(31, 3, 2), (40, 1, 0)]);
    c.viewport.value = const ChartViewport(barSpacing: 10, rightIndex: 64.5);
    expect([for (final g in eventGroups(c, 736)) g.bar], [31, 40],
        reason: 'the same after a move');
    c.viewport.value = const ChartViewport(barSpacing: 20, rightIndex: 65);
    expect(eventGroups(c, 736).length, 3);
  });

  testWidgets('the mouse opens the card, in the time of the chart',
      (tester) async {
    await show(tester);
    c.events.value = [event(30), event(50)];
    await tester.pump();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(100, 100));
    await mouse.moveTo(tester.getCenter(marks.first));
    await tester.pump();
    expect(find.text('Results'), findsOneWidget);
    expect(find.text('Tue 1 Dec 2026 07:30:05'), findsOneWidget);
    expect(find.text('30 known'), findsOneWidget);
    await mouse.moveTo(tester.getCenter(marks.last));
    await tester.pump();
    expect(find.text('30 known'), findsNothing);
    expect(find.text('50 known'), findsOneWidget);
    await mouse.moveTo(const Offset(100, 100));
    await tester.pump();
    expect(find.text('50 known'), findsNothing);
  });

  testWidgets('a tap opens and closes it, and never moves the chart',
      (tester) async {
    await show(tester);
    c.events.value = [event(30)];
    await tester.pump();
    final before = c.viewport.value;
    await tester.tap(marks);
    await tester.pump();
    expect(find.text('30 known'), findsOneWidget);
    await tester.tap(marks);
    await tester.pump();
    expect(find.text('30 known'), findsNothing);
    await tester.drag(marks, const Offset(-60, 0), warnIfMissed: false);
    expect(c.viewport.value, before);
    await tester.tap(marks);
    await tester.pump();
    await tester.tapAt(const Offset(200, 150));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('30 known'), findsNothing);
  });

  testWidgets('in a replay it does not tell what is to come', (tester) async {
    await show(tester);
    c.events.value = [event(20), event(33)];
    c.setReplayTime(c.bars.time(30).toInt());
    c.viewport.value = const ChartViewport(barSpacing: 10, rightIndex: 40);
    await tester.pump();
    await tester.tap(marks.last);
    await tester.pump();
    expect(find.text('33 to come'), findsOneWidget);
    await tester.tap(marks.first);
    await tester.pump();
    expect(find.text('20 known'), findsOneWidget);
  });

  testWidgets('marks leave the pointer to a tool and to picking a bar',
      (tester) async {
    int? picked;
    await show(tester, onPick: (t) => picked = t);
    c.events.value = [event(30)];
    await tester.pump();
    await tester.tapAt(tester.getCenter(marks));
    await tester.pump(const Duration(seconds: 1));
    expect(picked, c.bars.time(30));
    expect(find.text('30 known'), findsNothing);

    await show(tester);
    c.events.value = [event(30)];
    c.startDrawing('trendLine');
    await tester.pump();
    await tester.tapAt(tester.getCenter(marks));
    await tester.pump(const Duration(seconds: 1));
    expect(c.placedAnchors, 1);
  });

  testWidgets('a card of many fits on a small chart', (tester) async {
    await show(tester);
    await tester.pumpWidget(
        host(TradingChart(controller: c), size: const Size(250, 160)));
    c.events.value = [for (var k = 0; k < 9; k++) event(55, rank: k)];
    await tester.pump();
    await tester.tap(marks);
    await tester.pump();
    expect(tester.takeException(), null);
    expect(find.text('and 8 more'), findsOneWidget);
  });
}
