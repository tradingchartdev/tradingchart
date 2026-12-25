import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/replay_bar.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';
import 'terminal_helpers.dart';

/// The terminal's clock says 3:20 on 1 December: bars up to then.
final now = t0 + 200 * minute;

List<Bar> past(String id, Timeframe t) {
  final step = t.duration.inMilliseconds;
  final last = now ~/ step * step;
  return run(3000,
      start: last - 2999 * step,
      step: step,
      price: 100.0 * (five.indexOf(id) + 2));
}

TestSource source() => TestSource(
    ids: five, timeframesText: ['1', '60', '1D'], data: past, page: 300);

int lastShown(TradingChartController c) =>
    c.bars.time(c.bars.length - 1).toInt();

void main() {
  late SplitTester t;
  setUp(() => t = SplitTester()..source = source());

  TradingChartController chart(WidgetTester tester, [int i = 0]) =>
      t.chart(tester, i);

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(button(label).last);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> item(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
  }

  /// Presses bar [time] of chart [i].
  Future<void> pressBar(WidgetTester tester, int i, int time) async {
    final c = chart(tester, i);
    final box = tester.getRect(find.byType(TradingChart).at(i));
    final x =
        c.viewport.value.indexToX(c.barBefore(time).toDouble(), c.plotWidth!);
    expect(x, inInclusiveRange(0, c.plotWidth!));
    await tester.tapAt(Offset(box.left + x, box.center.dy));
    await settle(tester);
  }

  /// As after a restart of the app.
  Future<void> reopen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    t.source = source();
    await t.open(tester, null);
  }

  /// Starts at [time] of chart 0.
  Future<void> start(WidgetTester tester, int time) async {
    if (find.byType(ReplayBar).evaluate().isEmpty) await tap(tester, 'Replay');
    await pressBar(tester, 0, time);
  }

  group('on a wide screen', () {
    testDesktop('start with a press on the second chart, step, leave',
        (tester) async {
      t.save('c1,1', ['AAA', 'BBB'], timeframes: ['1', '60']);
      await t.open(tester, null);
      expect(find.byType(ReplayBar), findsNothing);
      await tap(tester, 'Replay');
      expect(find.text('Pick a bar to start from'), findsOneWidget);
      final hour = now ~/ (60 * minute) * 60 * minute - 5 * 60 * minute;
      await pressBar(tester, 1, hour);
      expect(find.text('Pick a bar to start from'), findsNothing);
      expect(lastShown(chart(tester, 1)), hour);
      expect(lastShown(chart(tester)), hour + 59 * minute);
      expect(find.text('2026-11-30 23:00'), findsOneWidget);

      // The pressed chart is the active one: steps are hours.
      await tap(tester, 'Step forward');
      expect(find.text('2026-12-01 00:00'), findsOneWidget);
      expect(lastShown(chart(tester)), hour + 119 * minute);
      await tap(tester, 'Step back');
      expect(lastShown(chart(tester, 1)), hour);
      // Minutes, once the first one is active.
      await t.press(tester, 0);
      await tap(tester, 'Step forward');
      expect(lastShown(chart(tester)), hour + 60 * minute);
      expect(lastShown(chart(tester, 1)), hour);

      await tap(tester, 'Close replay');
      expect(find.byType(ReplayBar), findsNothing);
      expect(chart(tester).replayTime, null);
      expect(chart(tester).bars.length, 300);
      expect(t.errors, isEmpty);
    });

    testDesktop('goes on where it was after a restart', (tester) async {
      await t.open(tester, 'c1,1', symbol: 'AAA');
      // Before the bars that are loaded at first.
      final time = now - 1000 * minute;
      await tap(tester, 'Replay');
      await tap(tester, 'Go to date');
      await tester.enterText(
          find.byType(EditableText).last,
          DateTime.fromMillisecondsSinceEpoch(time, isUtc: true)
              .toIso8601String()
              .substring(0, 16));
      await tester.pump();
      await tap(tester, 'Go');
      final shown = lastShown(chart(tester));
      expect(chart(tester).replayTime, time);
      await wait(tester, 600);
      await reopen(tester);
      await wait(tester, 600);
      expect(find.byType(ReplayBar), findsOneWidget);
      expect(chart(tester).replayTime, time);
      expect((lastShown(chart(tester)), lastShown(chart(tester, 1))),
          (shown, shown));
      expect(chart(tester).visibleTimes, isNotNull);
      await tap(tester, 'Close replay');
      await wait(tester, 600);
      await reopen(tester);
      expect(find.byType(ReplayBar), findsNothing);
      expect(chart(tester).replayTime, null);
      expect(t.errors, isEmpty);
    });

    testDesktop('the app hears the moment, but not while one is picked',
        (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      expect(t.replayTimes, [null]);
      final at = now - 60 * minute;
      await start(tester, at);
      await tap(tester, 'Step forward');
      await tap(tester, 'Pick a bar');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await wait(tester, 600);
      expect(t.replayTimes, [null, at + minute, at + 2 * minute]);
      await reopen(tester);
      expect(t.replayTimes.skip(3), [at + 2 * minute]);
      await tap(tester, 'Close replay');
      expect(t.replayTimes.skip(4), [null]);
    });

    testDesktop('playing is saved now and then', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await start(tester, now - 60 * minute);
      await wait(tester, 600);
      await tap(tester, 'Play');
      await wait(tester, 3000);
      await tap(tester, 'Pause');
      final time = chart(tester).replayTime;
      await wait(tester, 600);
      expect(t.storage.values['replay'], '{"time":$time}');
    });

    testDesktop('playing pauses while a date is chosen', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await start(tester, now - 60 * minute);
      await tap(tester, 'Play');
      await tap(tester, 'Go to date');
      final shown = lastShown(chart(tester));
      await tester.pump(const Duration(seconds: 3));
      expect(lastShown(chart(tester)), shown);
      await tap(tester, 'Close');
      expect(button('Play'), findsOneWidget);
    });

    testDesktop('play, speed, pause; the speed is saved', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await start(tester, now - 60 * minute);
      final n = chart(tester).bars.length;
      await tester.tap(button('Play'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(chart(tester).bars.length, n + 2);
      await tester.tap(button('Speed'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('10 bars a second'));
      await tester.pump();
      final m = chart(tester).bars.length;
      await wait(tester, 1000);
      expect(chart(tester).bars.length, m + 10);
      await tester.tap(button('Pause'));
      await tester.pump();
      final p = chart(tester).bars.length;
      await wait(tester, 1000);
      expect(chart(tester).bars.length, p);
      final saved = t.storage.values['terminal']!;
      expect(jsonDecode(saved), containsPair('replaySpeed', 100));
      // It is on its own: each step would save all again.
      final time = chart(tester).replayTime;
      expect(saved, isNot(contains('$time')));

      await reopen(tester);
      expect(chart(tester).replayTime, time);
      expect(chart(tester).bars.length, p, reason: 'it does not play');
      expect(find.text('10x'), findsOneWidget);
    });

    testDesktop('go to a date, in the time zone', (tester) async {
      await tester.pumpWidget(const SizedBox());
      await pumpUi(
          tester,
          TradingTerminal(
              source: t.source,
              initialSymbol: 'AAA',
              initialTimeframe: Timeframe.minutes(1),
              timeZoneOffset: const Duration(hours: 7),
              clock: () =>
                  DateTime.fromMillisecondsSinceEpoch(now, isUtc: true)));
      await settle(tester);
      await tap(tester, 'Replay');
      await tap(tester, 'Go to date');
      final field = find.byType(EditableText);
      expect(tester.widget<EditableText>(field).controller.text,
          '2026-12-01 10:20');
      await tester.enterText(field, '2026-13-01');
      await tester.pump();
      expect(tester.widget<UiButton>(button('Go')).onTap, null);
      await tester.enterText(field, '2026-12-01 09:00');
      await tester.pump();
      await tap(tester, 'Go');
      final c = tester.widget<TradingChart>(find.byType(TradingChart));
      expect(c.controller.replayTime, t0 + 2 * hour);
      expect(find.text('2026-12-01 09:00'), findsOneWidget);
      // Enter works too, and what cannot be reached is said.
      await tap(tester, 'Go to date');
      await tester.enterText(field, '2020-01-01');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.text('That date cannot be reached. Try a bigger interval.'),
          findsOneWidget);
      expect(c.controller.replayTime, t0 + 2 * hour);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('2026-12-01 09:00'), findsOneWidget);
    });

    testDesktop('Escape, letters and tools while picking', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await tap(tester, 'Replay');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB, character: 'b');
      await settle(tester);
      expect(find.byType(EditableText), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(ReplayBar), findsNothing);
      await start(tester, now - 60 * minute);
      final moment = chart(tester).replayTime;
      await tap(tester, 'Pick a bar');
      expect(chart(tester).replayTime, null);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(chart(tester).replayTime, moment);
      // Not picking: a press selects and draws as always.
      chart(tester).startDrawing('horizontalLine');
      await tester.tapAt(t.middle(tester, 0));
      await settle(tester);
      expect(chart(tester).drawings.value.drawings, hasLength(1));
      await tester.pump(const Duration(milliseconds: 500));
      expect(t.storage.values['drawings/AAA'], contains('horizontalLine'));
    });

    testDesktop('the line under the pointer while picking', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await tap(tester, 'Replay');
      final m = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await m.addPointer(location: t.middle(tester, 0));
      await m.moveBy(const Offset(5, 0));
      expect(chart(tester).crosshair.value, isNotNull);
      await m.removePointer();
    });

    testDesktop('the button closes a replay', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await start(tester, now - 60 * minute);
      await tap(tester, 'Replay');
      expect(find.byType(ReplayBar), findsNothing);
      expect(chart(tester).replayTime, null);
    });
  });

  group('while it plays', () {
    Future<int> play(WidgetTester tester, [int minutes = 60]) async {
      await start(tester, now - minutes * minute);
      await tester.tap(button('Play'));
      await tester.pump(const Duration(seconds: 1));
      return chart(tester).replayTime!;
    }

    Future<void> check(WidgetTester tester, int before,
        {int charts = 1}) async {
      await settle(tester);
      expect(find.byType(TradingChart), findsNWidgets(charts));
      await tester.pump(const Duration(seconds: 1));
      for (var i = 0; i < charts; i++) {
        final time = chart(tester, i).replayTime;
        expect(time, greaterThanOrEqualTo(before));
        expect(time, chart(tester).replayTime);
        expect(chart(tester, i).bars.isEmpty, isFalse);
        expect(chart(tester, i).endOf(lastShown(chart(tester, i))),
            lessThanOrEqualTo(time!));
      }
      expect(t.errors, isEmpty);
    }

    testDesktop('another symbol, interval, layouts, maximize', (tester) async {
      t.save('r1', ['AAA']);
      await t.open(tester, null);
      await tester.pump(const Duration(milliseconds: 500));
      var at = await play(tester);
      await tester.tap(find.text('BBB').first);
      await check(tester, at);
      expect(t.state().symbol, 'BBB');
      await tester.tap(button('1h'));
      at = chart(tester).replayTime!;
      await check(tester, at);
      expect(button('Pause'), findsOneWidget);
      await tester.tap(button('1m'));
      await check(tester, at);
      await tester.tap(button('Pause'));
      await tester.pump();
      await t.layout(tester, 'c1,1,1');
      await tester.tap(button('Play'));
      await check(tester, at, charts: 3);
      await tester.tap(find.byKey(const ValueKey('maximize')));
      await check(tester, at);
      await tester.tap(find.byKey(const ValueKey('maximize')));
      await check(tester, at, charts: 3);
      await tester.tap(button('Pause'));
      await tester.pump();
      await t.layout(tester, 'r1');
      await tester.tap(button('Play'));
      await check(tester, at);
    });

    testDesktop('comparing', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await play(tester);
      chart(tester)
          .addCompared(const ComparedSeries(id: 'CCC', color: 0xFF00FF00));
      await settle(tester);
      final c = chart(tester);
      expect(c.comparedBars('CCC').isEmpty, isFalse);
      expect(c.endOf(lastShown(c)), c.replayTime);
      expect(c.comparedBars('CCC').time(c.comparedBars('CCC').length - 1),
          lastShown(c));
    });

    testDesktop('charts that show the same time go on together',
        (tester) async {
      t.save('c1,1', ['AAA', 'BBB'],
          timeframes: ['1', '60'], sync: const SyncSwitches(time: true));
      await t.open(tester, null);
      await play(tester, 15);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      final a = chart(tester).visibleTimes!, b = chart(tester, 1).visibleTimes!;
      expect(b.to, closeTo(a.to, 1));
      expect(t.errors, isEmpty);
    });

    for (final sync in const [
      SyncSwitches(time: true),
      SyncSwitches(range: true)
    ]) {
      testDesktop('another interval leaves the others, ${sync.toJson()}',
          (tester) async {
        t.save('c1,1', ['AAA', 'BBB'], timeframes: ['60', '60'], sync: sync);
        await t.open(tester, null);
        await start(tester, now ~/ hour * hour - 20 * hour);
        final to = chart(tester, 1).visibleTimes!.to;
        await tester.tap(button('1D'));
        await settle(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(chart(tester).interval, const Duration(days: 1));
        expect(chart(tester, 1).visibleTimes!.to, to);
      });
    }

    testDesktop('the app goes to the background', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await play(tester);
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await settle(tester);
      expect(button('Play'), findsOneWidget);
      final time = chart(tester).replayTime;
      await tester.pump(const Duration(seconds: 3));
      expect(chart(tester).replayTime, time);
      expect(time, isNotNull);
    });

    testDesktop('another source ends it', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await play(tester);
      t.rebuild(() => t.source = source());
      await settle(tester);
      expect(find.byType(ReplayBar), findsNothing);
      expect(chart(tester).replayTime, null);
      expect(chart(tester).bars.length, 300);
      await start(tester, now - 60 * minute);
      expect(chart(tester).replayTime, isNotNull);
      expect(tester.takeException(), null);
    });

    testDesktop('the terminal goes away', (tester) async {
      final own = TradingChartController();
      addTearDown(own.dispose);
      await t.open(tester, null, symbol: 'AAA', controller: own);
      await play(tester);
      await tester.pumpWidget(const SizedBox());
      expect(own.replayTime, null, reason: 'the app may use it again');
      expect(tester.takeException(), null);
    });

    testDesktop('a step rebuilds no chart', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await start(tester, now - 60 * minute);
      final before = tester.widget(find.byType(ChartArea));
      await tap(tester, 'Step forward');
      expect(identical(tester.widget(find.byType(ChartArea)), before), isTrue);
    });
  });

  testDesktop('a symbol without bars at the moment says so', (tester) async {
    t.source = TestSource(
        ids: five,
        timeframesText: ['1'],
        page: 300,
        data: (id, tf) =>
            id == 'BBB' ? run(10, start: now - 9 * minute) : past(id, tf));
    t.save('c1,1', ['AAA', 'BBB']);
    await t.open(tester, null);
    await start(tester, now - 20 * minute);
    expect(find.text('No bars at this moment'), findsOneWidget);
    for (var i = 0; i < 15; i++) {
      await tester.tap(button('Step forward'));
    }
    await settle(tester);
    expect(find.text('No bars at this moment'), findsNothing);
    expect(chart(tester, 1).bars.isEmpty, isFalse);
  });

  for (final (name, size, scale) in [
    ('phone', phone, 1.0),
    ('a small phone', const Size(320, 568), 1.0),
    ('a phone with big letters', phone, 2.0),
  ]) {
    testWidgets('on $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await t.open(tester, null, symbol: 'AAA', size: size);
      expect(button('Replay'), findsNothing);
      await tap(tester, 'More');
      await item(tester, 'Replay');
      expect(tester.takeException(), null);
      await pressBar(tester, 0, now - 20 * minute);
      final bar = find.byType(ReplayBar);
      for (final e in find
          .descendant(of: bar, matching: find.byType(UiButton))
          .evaluate()) {
        final box = tester.getSize(find.byWidget(e.widget));
        expect(box.height, greaterThanOrEqualTo(44));
        expect(box.width, greaterThanOrEqualTo(44));
      }
      expect(tester.getRect(bar).right, lessThanOrEqualTo(size.width));
      final n = chart(tester).bars.length;
      await tap(tester, 'Step forward');
      expect(chart(tester).bars.length, n + 1);
      await tap(tester, 'Replay menu');
      await item(tester, 'Speed');
      await item(tester, '2 bars a second');
      await tester.tap(button('Play'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(chart(tester).bars.length, n + 2);
      await tester.tap(button('Pause'));
      await tester.pump();
      await tap(tester, 'Replay menu');
      await item(tester, 'Go to date');
      await tester.enterText(find.byType(EditableText), '2026-12-01 02:00');
      await tester.pump();
      await tap(tester, 'Go');
      expect(chart(tester).replayTime, t0 + 2 * hour);
      expect(tester.takeException(), null);
      await tap(tester, 'Replay menu');
      await item(tester, 'Close replay');
      expect(bar, findsNothing);
      expect(t.errors, isEmpty);
    });
  }

  testWidgets('goldens', (tester) async {
    for (final (name, size) in [('wide', wide), ('phone', phone)]) {
      t = SplitTester()..source = source();
      await t.open(tester, null, symbol: 'AAA', size: size);
      Future<void> shot(String what) async {
        await tester.pump(const Duration(seconds: 1));
        await expectLater(find.byType(WidgetsApp),
            matchesGoldenFile('goldens/replay_${what}_$name.png'));
      }

      if (size == phone) {
        await tap(tester, 'More');
        await item(tester, 'Replay');
      } else {
        await tap(tester, 'Replay');
      }
      await shot('picking');
      await pressBar(tester, 0, now - 20 * minute);
      await tester.tap(button('Play'));
      await shot('playing');
      for (var i = 0; i < 22; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await shot('message');
    }
  });
}
