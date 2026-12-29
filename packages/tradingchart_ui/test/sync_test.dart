import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/layout_panel.dart';
import 'package:tradingchart_ui/src/terminal/split_view.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';
import 'terminal_helpers.dart';

/// All bars end here: Friday, 11 December 2026.
final end = t0 + 10 * day;

/// Bars up to [end] in every timeframe: 9000 minutes, 2000 hours, 400 days
/// and 24 months.
List<Bar> bars(String id, Timeframe t) => switch ('$t') {
      '1M' => [
          for (var i = 0; i < 24; i++)
            bar(DateTime.utc(2025, 1 + i).millisecondsSinceEpoch)
        ],
      '1D' => run(400, start: end - 400 * day, step: day),
      '60' => run(2000, start: end - 2000 * hour, step: hour),
      _ => run(9000, start: end - 9000 * minute),
    };

void main() {
  late SplitTester t;
  late TestSource source;
  setUp(() {
    source = TestSource(
        ids: five,
        timeframesText: ['1', '60', '1D', '1M'],
        data: bars,
        page: 300);
    t = SplitTester()..source = source;
  });

  TradingChartController chart(WidgetTester tester, int i) =>
      t.chart(tester, i);
  ({double from, double to}) times(WidgetTester tester, int i) =>
      chart(tester, i).visibleTimes!;

  /// Same moments, up to [by] ms.
  void same(double a, double b, [num by = 1]) =>
      expect(a, closeTo(b, by.toDouble()));

  /// Where the bar that starts at [time] is on the screen.
  Offset at(WidgetTester tester, int i, int time) {
    final c = chart(tester, i);
    final box = tester.getRect(find.byType(TradingChart).at(i));
    final x =
        c.viewport.value.indexToX(c.barBefore(time).toDouble(), c.plotWidth!);
    expect(x, inInclusiveRange(0, c.plotWidth!), reason: 'on the screen');
    return Offset(box.left + x, box.center.dy);
  }

  Future<void> drag(WidgetTester tester, int i, double dx) async {
    await tester.dragFrom(t.middle(tester, i), Offset(dx, 0));
    await settle(tester);
  }

  Future<TestGesture> mouse(WidgetTester tester) async {
    final m = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await m.addPointer(location: Offset.zero);
    return m;
  }

  group('crosshair', () {
    testDesktop('marks the bar that holds the moment', (tester) async {
      source.page = 3000;
      t.save('r1,1,1,1', ['AAA', 'BBB', 'CCC', 'DDD'],
          timeframes: ['60', '1D', '1M', '1']);
      await t.open(tester, null, size: const Size(1200, 1000));
      List<int?> marks() =>
          [for (var i = 0; i < 4; i++) chart(tester, i).markedTime.value];
      final m = await mouse(tester);
      final ten = end - 14 * hour;
      await m.moveTo(at(tester, 0, ten));
      final month = DateTime.utc(2026, 12).millisecondsSinceEpoch;
      expect(marks(), [null, end - day, month, ten]);
      // The other way: the first of the smaller bars.
      await m.moveTo(at(tester, 1, end - 2 * day));
      expect(marks(), [end - 2 * day, null, month, end - 2 * day]);
      await m.moveTo(at(tester, 1, end - 30 * day));
      expect(marks()[3], isNull, reason: 'no minutes of that day are there');
      // The mouse leaves.
      await m.moveTo(at(tester, 0, ten));
      expect(marks()[1], isNotNull);
      await m.moveTo(Offset.zero);
      expect(marks(), everyElement(isNull));
      // Off, while the pointer is there.
      await m.moveTo(at(tester, 0, ten));
      final layout = find.byType(LayoutButton);
      tester
          .widget<LayoutButton>(layout)
          .onSync(const SyncSwitches(crosshair: false));
      await tester.pump();
      expect(marks(), everyElement(isNull));
      await m.moveTo(at(tester, 1, end - 2 * day));
      expect(marks(), everyElement(isNull));
      tester.widget<LayoutButton>(layout).onSync(const SyncSwitches());
      await tester.pump();
      expect(marks()[0], end - 2 * day, reason: 'at once');
    });

    testDesktop('marks the price in charts of the same symbol', (tester) async {
      t.save('r1,1,1', ['AAA', 'AAA', 'BBB'], timeframes: ['60', '1D', '60']);
      await t.open(tester, null, size: const Size(1200, 1000));
      List<double?> marks() =>
          [for (var i = 0; i < 3; i++) chart(tester, i).markedPrice.value];
      final m = await mouse(tester);
      final p = at(tester, 0, end - 14 * hour);
      await m.moveTo(p);
      final price = marks()[1]!;
      expect(price, chart(tester, 0).crosshairPrice);
      expect(price, inInclusiveRange(98, 103));
      expect(marks(), [null, price, null]);
      await m.moveTo(p + const Offset(0, 40));
      expect(marks()[1], lessThan(price), reason: 'lower on the screen');
      // The scale moves under a pointer that rests.
      final before = marks()[1];
      final c = chart(tester, 0);
      c.setScale(PaneLayout.mainId, c.panes.main.scale.manual(0, 50));
      await tester.pump();
      expect(marks()[1], isNot(before));
      expect(marks()[1], inInclusiveRange(0, 50));
      tester
          .widget<LayoutButton>(find.byType(LayoutButton))
          .onSync(const SyncSwitches(crosshair: false));
      await tester.pump();
      expect(marks(), everyElement(isNull));
      tester
          .widget<LayoutButton>(find.byType(LayoutButton))
          .onSync(const SyncSwitches());
      await m.moveTo(Offset.zero);
      expect(marks(), everyElement(isNull));
    });

    testDesktop('gaps, and days that start at 22:00 UTC', (tester) async {
      final days = [
        for (final b in run(100, start: end - 100 * day, step: day))
          bar(b.time - 2 * hour)
      ];
      // No hours for one day.
      final gap = end - 5 * day - 2 * hour;
      source.data = (id, t) => t == Timeframe.parse('1D')
          ? days
          : [
              for (final b in bars(id, t))
                if (b.time < gap || b.time >= gap + day) b
            ];
      t.save('c1,1', ['AAA', 'BBB'], timeframes: ['60', '1D']);
      await t.open(tester, null);
      final m = await mouse(tester);
      await m.moveTo(at(tester, 0, end - 3 * hour));
      expect(chart(tester, 1).markedTime.value, end - day - 2 * hour);
      await m.moveTo(at(tester, 0, end - 1 * hour));
      expect(chart(tester, 1).markedTime.value, end - hour,
          reason: 'the next day, which has no bar yet');
      // After the last bar.
      final c = chart(tester, 0);
      c.viewport.value = ChartViewport(
          barSpacing: c.viewport.value.barSpacing,
          rightIndex: c.bars.length + 9);
      await tester.pump();
      await m.moveTo(
          at(tester, 0, end) + Offset(c.viewport.value.barSpacing * 4, 0));
      expect(chart(tester, 1).markedTime.value, end + 3 * hour);
      await m.moveTo(at(tester, 1, gap));
      expect(chart(tester, 0).markedTime.value, isNull);
      await m.moveTo(at(tester, 1, gap + day));
      expect(chart(tester, 0).markedTime.value, gap + day);
    });

    testDesktop('builds nothing', (tester) async {
      t.save('c1,1', ['AAA', 'BBB'], timeframes: ['60', '1D']);
      await t.open(tester, null);
      final m = await mouse(tester);
      await m.moveTo(at(tester, 0, end - 3 * hour));
      await tester.pump();
      final built = <Type>{};
      debugOnRebuildDirtyWidget = (e, _) => built.add(e.widget.runtimeType);
      await m.moveTo(at(tester, 0, end - 26 * hour));
      await tester.pump();
      debugOnRebuildDirtyWidget = null;
      expect(chart(tester, 1).markedTime.value, end - 2 * day);
      expect(
          built.intersection({
            TradingTerminal,
            TradingChartScaffold,
            SplitView,
            ChartArea,
            TradingChart
          }),
          isEmpty);
    });
  });

  group('time', () {
    testDesktop('the same right edge, with its own zoom', (tester) async {
      t.save('c1,1', ['AAA', 'BBB'],
          timeframes: ['60', '1'], sync: const SyncSwitches(time: true));
      await t.open(tester, null);
      await drag(tester, 0, 120);
      same(times(tester, 1).to, times(tester, 0).to);
      expect(times(tester, 0).to, lessThan(end));
      expect(chart(tester, 1).viewport.value.barSpacing, 8);
      expect(chart(tester, 0).viewport.value.barSpacing, 8);
    });

    testDesktop('the range: both edges, also after the last bar',
        (tester) async {
      t.save('c1,1', ['AAA', 'BBB'],
          timeframes: ['60', '60'], sync: const SyncSwitches(range: true));
      await t.open(tester, null, size: const Size(1100, 700));
      for (final dx in [100.0, -260.0]) {
        await drag(tester, 0, dx);
        same(times(tester, 1).to, times(tester, 0).to);
        same(times(tester, 1).from, times(tester, 0).from);
      }
      expect(times(tester, 0).to, greaterThan(end));
      // Another width: still the same range.
      await tester.drag(
          find.byKey(const ValueKey('line null 0')), const Offset(100, 0));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(chart(tester, 0).plotWidth,
          greaterThan(chart(tester, 1).plotWidth! + 100));
      same(times(tester, 1).from, times(tester, 0).from);
    });

    testDesktop('days on a minute chart: as thin as bars get', (tester) async {
      t.save('c1,1', ['AAA', 'BBB'],
          timeframes: ['1D', '1'], sync: const SyncSwitches(range: true));
      await t.open(tester, null);
      await drag(tester, 0, 40);
      expect(chart(tester, 1).viewport.value.barSpacing,
          ChartViewport.minBarSpacing);
      final days = times(tester, 0);
      // The pointer over the other chart, and its prices, change nothing.
      final m = await mouse(tester);
      await m.moveTo(t.middle(tester, 1));
      await m.removePointer();
      source.live[1].$2.add((time: end + minute, price: 100, volume: 0));
      await t.press(tester, 1);
      source.live[1].$2.add((time: end + 2 * minute, price: 100, volume: 0));
      await settle(tester);
      expect(times(tester, 0), days);
      await drag(tester, 1, 40);
      expect(times(tester, 0), isNot(days));
    });
  });

  group('older bars', () {
    int asked(String id) => source.calls.where((c) => c.id == id).length;

    testDesktop('come, but not without end', (tester) async {
      source.page = 100;
      t.save('c1,1', ['AAA', 'BBB'],
          timeframes: ['1D', '1'], sync: const SyncSwitches(time: true));
      await t.open(tester, null);
      final before = asked('BBB');
      await drag(tester, 0, 1); // no movement: a click
      await tester.dragFrom(t.middle(tester, 0), const Offset(300, 0),
          kind: PointerDeviceKind.mouse);
      await settle(tester);
      await settle(tester);
      final first = asked('BBB') - before;
      expect(first, inInclusiveRange(10, 12));
      expect(chart(tester, 1).viewport.value.xToIndex(0, 300), lessThan(300));
      await settle(tester);
      expect(asked('BBB') - before, first);
      await tester.dragFrom(t.middle(tester, 0), const Offset(30, 0),
          kind: PointerDeviceKind.mouse);
      await settle(tester);
      await settle(tester);
      expect(asked('BBB') - before, inInclusiveRange(first + 10, first + 13));
    });

    testDesktop('as many as needed, each once', (tester) async {
      source.page = 100;
      t.save('c1,1', ['AAA', 'BBB'],
          timeframes: ['60', '1'], sync: const SyncSwitches(time: true));
      await t.open(tester, null);
      await drag(tester, 0, 120);
      await settle(tester);
      same(times(tester, 1).to, times(tester, 0).to);
      expect(times(tester, 1).from, greaterThan(chart(tester, 1).bars.time(0)));
      final all = [
        for (var i = 0; i < chart(tester, 1).bars.length; i++)
          chart(tester, 1).bars.time(i).toInt()
      ];
      expect(all.length, lessThan(1200));
      expect([for (var i = 1; i < all.length; i++) all[i] - all[i - 1]],
          everyElement(minute));
      expect({for (final c in source.calls) (c.id, c.before)},
          hasLength(source.calls.length));
    });

    testDesktop('the end of the bars, and another symbol', (tester) async {
      source.data = (id, t) =>
          id == 'BBB' ? run(150, start: end - 150 * minute) : bars(id, t);
      source.page = 100;
      t.save('c1,1', ['AAA', 'BBB'],
          timeframes: ['1D', '1'], sync: const SyncSwitches(time: true));
      await t.open(tester, null);
      await drag(tester, 0, 200);
      final n = asked('BBB');
      expect(n, lessThanOrEqualTo(4));
      expect(chart(tester, 1).bars.length, 150);
      await drag(tester, 0, 50);
      expect(asked('BBB'), n);
      // Another symbol while a page is on its way.
      final data = source.data;
      await t.press(tester, 1);
      source.data = null;
      tester
          .widget<WatchlistPanel>(find.byType(WatchlistPanel))
          .onOpen(SymbolInfo(id: 'CCC'));
      await settle(tester);
      source.data = data;
      source.calls.last.answer.complete(run(100, start: end - 100 * minute));
      await settle(tester);
      expect(asked('BBB'), n);
      expect(asked('CCC'), inInclusiveRange(10, 13));
      expect(t.errors, isEmpty);
    });
  });

  testDesktop('built bars that come page by page', (tester) async {
    source =
        TestSource(ids: five, timeframesText: ['1'], data: bars, page: 3000);
    t
      ..source = source
      ..save('c1,1', ['AAA', 'BBB'],
          timeframes: ['60', '60'], sync: const SyncSwitches(time: true));
    await t.open(tester, null);
    await drag(tester, 0, 400);
    final to = times(tester, 0).to;
    expect(to, lessThan(end - 40 * hour));
    await t.press(tester, 1);
    source.data = null;
    await tester.tap(find.byKey(const ValueKey('watch CCC')));
    await settle(tester);
    final all = bars('CCC', Timeframe.minutes(1));
    for (var left = 9000; left > 7200; left -= 600) {
      source.calls.last.answer.complete(all.sublist(left - 600, left));
      await settle(tester);
      expect(chart(tester, 1).viewport.value.rightIndex, 2,
          reason: 'at its oldest bar until those of that time come');
    }
    source.calls.last.answer.complete(all.sublist(0, 7200));
    await settle(tester);
    same(times(tester, 1).to, to);
  });

  testDesktop('no loops', (tester) async {
    t.save('c1,1,1', ['AAA', 'BBB', 'CCC'],
        timeframes: ['60', '60', '1D'], sync: const SyncSwitches(range: true));
    await t.open(tester, null, size: const Size(1200, 700));
    final moves = [0, 0, 0];
    for (var i = 0; i < 3; i++) {
      chart(tester, i).viewport.addListener(() => moves[i]++);
    }
    final g = await tester.startGesture(t.middle(tester, 0),
        kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(30, 0));
    await tester.pump();
    moves.fillRange(0, 3, 0);
    await g.moveBy(const Offset(10, 0));
    expect(moves[0], 1);
    expect(moves.skip(1), everyElement(lessThanOrEqualTo(1)));
    await g.up();
    await settle(tester);
    // What comes in elsewhere moves nobody.
    final leader = times(tester, 0);
    source.live[1].$2.add((time: end + hour, price: 100, volume: 0));
    await settle(tester);
    expect(times(tester, 0), leader);
  });

  testDesktop('live prices keep the charts together', (tester) async {
    t.save('c1,1', ['AAA', 'BBB'],
        timeframes: ['1', '1'], sync: const SyncSwitches(range: true));
    await t.open(tester, null);
    await tester.dragFrom(t.middle(tester, 0), const Offset(-30, 0),
        kind: PointerDeviceKind.mouse);
    await settle(tester);
    double gap() =>
        (t.chart(tester, 1).visibleTimes!.to -
            t.chart(tester, 0).visibleTimes!.to) /
        minute;
    expect(gap(), closeTo(0, 0.01));
    final gaps = <double>[];
    for (var k = 0; k < 3; k++) {
      for (var i = 0; i < 2; i++) {
        t.source.live[i].$2
            .add((time: end + k * minute, price: 100, volume: 0));
      }
      await settle(tester);
      gaps.add(gap());
    }
    expect(gaps, everyElement(closeTo(0, 0.01)));
  });

  for (final wheel in [false, true]) {
    testDesktop('one step right after a new bar, wheel: $wheel',
        (tester) async {
      t.save('c1,1', ['AAA', 'BBB'],
          timeframes: ['1', '1'], sync: const SyncSwitches(time: true));
      await t.open(tester, null);
      await tester.dragFrom(t.middle(tester, 0), const Offset(500, 0),
          kind: PointerDeviceKind.mouse);
      await settle(tester);
      for (var i = 0; i < 2; i++) {
        t.source.live[i].$2.add((time: end, price: 100, volume: 0));
      }
      await wait(tester, 600);
      final p = t.middle(tester, 1);
      if (wheel) {
        final m = TestPointer(9, PointerDeviceKind.mouse)..hover(p);
        await tester.sendEventToBinding(m.scroll(const Offset(60, 0)));
      } else {
        await tester.tapAt(p);
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(p);
      }
      await settle(tester);
      await wait(tester, 500);
      expect(t.chart(tester, 0).visibleTimes!.to,
          closeTo(t.chart(tester, 1).visibleTimes!.to, 1));
    });
  }

  testDesktop('a chart that still flies does not disturb', (tester) async {
    source.page = 3000;
    t.save('c1,1', ['AAA', 'BBB'],
        timeframes: ['1', '1'], sync: const SyncSwitches(time: true));
    await t.open(tester, null);
    await tester.flingFrom(t.middle(tester, 0), const Offset(150, 0), 2500);
    await tester.pump(const Duration(milliseconds: 50));
    final g = await tester.startGesture(t.middle(tester, 1));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(-10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await g.up();
    await wait(tester, 6000);
    expect(
        (t.chart(tester, 0).visibleTimes!.to -
                t.chart(tester, 1).visibleTimes!.to) /
            minute,
        closeTo(0, 0.01));
  });

  testDesktop('the last bar stays on narrow charts of days', (tester) async {
    t.save('c1,1,1', ['AAA', 'BBB', 'CCC'],
        timeframes: ['1', '60', '1D'], sync: const SyncSwitches(range: true));
    await t.open(tester, null, size: const Size(1100, 700));
    await tester.dragFrom(t.middle(tester, 0), const Offset(-20, 0),
        kind: PointerDeviceKind.mouse);
    await settle(tester);
    final c = t.chart(tester, 2);
    expect(c.viewport.value.indexToX(c.bars.length - 1.0, c.plotWidth!),
        lessThan(c.plotWidth!));
  });
  testDesktop('to the last bar from the menu, after a new bar', (tester) async {
    t.save('c1,1', ['AAA', 'BBB'],
        timeframes: ['1', '1'], sync: const SyncSwitches(time: true));
    await t.open(tester, null);
    await drag(tester, 0, 500);
    await tester.tapAt(t.middle(tester, 1), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    for (final (_, live) in source.live) {
      live.add((time: end, price: 100, volume: 0));
    }
    chart(tester, 1).scrollToLast(); // what the menu does
    same(times(tester, 0).to, times(tester, 1).to);
    expect(times(tester, 0).to, greaterThan(end));
  });

  testDesktop('switched on: at once', (tester) async {
    t.save('c1,1', ['AAA', 'BBB'], timeframes: ['60', '60']);
    await t.open(tester, null);
    await drag(tester, 0, 100);
    expect(times(tester, 1).to, greaterThan(end));
    await t.press(tester, 1);
    await t.sync(tester, 'Date range');
    same(times(tester, 0).to, times(tester, 1).to);
    expect(times(tester, 0).to, greaterThan(end));
    // Off: each on its own.
    await t.sync(tester, 'Date range');
    final other = times(tester, 1);
    await drag(tester, 0, 100);
    expect(times(tester, 1), other);
  });

  testDesktop('another symbol or interval comes back to that time',
      (tester) async {
    t.save('c1,1', ['AAA', 'BBB'],
        timeframes: ['60', '60'], sync: const SyncSwitches(time: true));
    await t.open(tester, null);
    await drag(tester, 0, 160);
    final to = times(tester, 0).to;
    expect(to, lessThan(end - 10 * hour));
    Future<void> open(String id) async {
      await tester.tap(find.byKey(ValueKey('watch $id')));
      await settle(tester);
      await settle(tester);
    }

    await open('CCC'); // the one that leads
    expect(t.titles(tester), ['CCC', 'BBB']);
    same(times(tester, 0).to, to);
    same(times(tester, 1).to, to);
    await t.press(tester, 1);
    await open('AAA');
    same(times(tester, 1).to, to);
    await tester.tap(button('1D'));
    await settle(tester);
    expect(chart(tester, 1).interval, const Duration(days: 1));
    same(times(tester, 1).to, to);
    same(times(tester, 0).to, to);
  });

  testDesktop('the wheel leads without a press', (tester) async {
    t.save('c1,1', ['AAA', 'BBB'],
        timeframes: ['60', '60'], sync: const SyncSwitches(range: true));
    await t.open(tester, null);
    final before = times(tester, 0);
    final p = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(t.middle(tester, 1));
    await tester.sendEventToBinding(p.scroll(const Offset(0, 100)));
    await settle(tester);
    expect(t.scaffold(tester).title, 'AAA');
    expect(times(tester, 0), isNot(before));
    same(times(tester, 0).from, times(tester, 1).from);
  });

  testDesktop('charts that are not on the screen', (tester) async {
    t.save('c1,1', ['AAA', 'BBB'],
        timeframes: ['60', '60'], sync: const SyncSwitches(range: true));
    await t.open(tester, null);
    await tester.tap(find.byKey(const ValueKey('maximize')));
    await settle(tester);
    await drag(tester, 0, 200);
    final leader = times(tester, 0);
    await tester.tap(find.byKey(const ValueKey('maximize')));
    await settle(tester);
    same(times(tester, 1).to, leader.to);
    same(times(tester, 1).from, times(tester, 0).from);
    // Taking turns: one that was never open yet, too.
    await tester.pumpWidget(const SizedBox()); // saves a last time
    await settle(tester);
    t.save('r2,2', ['AAA', 'BBB', 'CCC', 'DDD'],
        timeframes: ['60', '60', '60', '60'],
        sync: const SyncSwitches(range: true));
    await t.open(tester, null, size: phone);
    await drag(tester, 0, 100);
    final now = times(tester, 0);
    await tester.tap(find.byKey(const ValueKey('chart 2')));
    await settle(tester);
    expect(t.scaffold(tester).title, 'BBB');
    same(times(tester, 0).to, now.to);
    same(times(tester, 0).from, now.from);
  });

  testDesktop('fewer charts', (tester) async {
    t.save('c1,1', ['AAA', 'BBB'],
        timeframes: ['60', '60'], sync: const SyncSwitches(range: true));
    await t.open(tester, null);
    await t.press(tester, 1);
    await t.layout(tester, 'r1');
    await drag(tester, 0, 100);
    final to = times(tester, 0).to;
    await t.layout(tester, 'c1,1');
    same(times(tester, 1).to, to);
    expect(tester.takeException(), isNull);
  });
}
