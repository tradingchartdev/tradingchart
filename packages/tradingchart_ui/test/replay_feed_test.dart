import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/cell.dart';
import 'package:tradingchart_ui/src/terminal/compare.dart';
import 'package:tradingchart_ui/src/terminal/loader.dart';
import 'package:tradingchart_ui/src/terminal/replay.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'terminal_helpers.dart';

final m1 = Timeframe.minutes(1),
    h1 = Timeframe.minutes(60),
    d1 = Timeframe(BarUnit.day, 1);

/// The last loaded bars start here or before: it is half past, in a day.
final now0 = t0 + 10 * day + 12 * hour + 30 * minute + 30000;

/// 20 days of minutes, 100 days of hours, 400 days. The last bars of all are
/// not over at [now0].
List<Bar> history(String id, Timeframe t) {
  final step = t.duration.inMilliseconds;
  final last = now0 ~/ step * step;
  final n = t == d1
      ? 400
      : t == h1
          ? 2400
          : 28800;
  return run(n,
      start: last - (n - 1) * step, step: step, price: id == 'BBB' ? 200 : 100);
}

/// Charts without a screen.
class Rig {
  Rig({TestSource? source, int speed = 1000})
      : source = source ??
            TestSource(
                ids: ['AAA', 'BBB', 'CCC'],
                timeframesText: ['1', '60', '1D'],
                data: history,
                page: 300) {
    replay = Replay(
        cells: () => cells,
        active: () => cells[active],
        clock: () => DateTime.fromMillisecondsSinceEpoch(now, isUtc: true),
        speed: Duration(milliseconds: speed));
  }

  final TestSource source;
  final cells = <ChartCell>[];
  late final Replay replay;
  final errors = <Object>[];
  int active = 0, now = now0;

  ChartCell get cell => cells[active];
  TradingChartController c([int i = 0]) => cells[i].controller;
  SymbolInfo sym(String id) => source.symbols.firstWhere((s) => s.id == id);

  Future<void> add(WidgetTester tester, String id, Timeframe t,
      {List<String> compare = const []}) async {
    final controller = TradingChartController(volume: false);
    void onError(Object e, StackTrace s) => errors.add(e);
    final loader =
        ChartLoader(source: source, controller: controller, onError: onError);
    final feed = CompareFeed(
        source: source,
        controller: controller,
        main: loader,
        infos: {},
        translate: (s) => s,
        onError: onError);
    final cell = ChartCell(cells.length, controller, loader, feed);
    for (final (i, s) in compare.indexed) {
      controller.addCompared(ComparedSeries(id: s, color: i));
    }
    cells.add(cell);
    replay.attach(cell);
    loader.open(sym(id), t);
    await settle(tester);
  }

  void remove(int i) {
    final cell = cells.removeAt(i);
    replay.detach(cell);
    cell.feed.dispose();
    cell.loader.dispose();
    cell.controller.dispose();
  }

  void end() {
    replay.dispose();
    while (cells.isNotEmpty) {
      remove(0);
    }
  }

  /// No bar that shows ended after the moment.
  void noFuture() {
    final t = replay.time!;
    for (final cell in cells) {
      final c = cell.controller;
      for (final b in [
        c.bars,
        for (final s in c.comparison.series) c.comparedBars(s.id)
      ]) {
        if (b.isEmpty) continue;
        expect(barEnd(b.time(b.length - 1).toInt(), cell.loader.timeframe!),
            lessThanOrEqualTo(t));
      }
      expect(c.replayTime, t);
    }
  }
}

List<Bar> all(BarData b) => [for (var i = 0; i < b.length; i++) b[i]];
int last(BarData b) => b.time(b.length - 1).toInt();

void main() {
  late Rig r;

  testWidgets('no chart ever shows the future', (tester) async {
    r = Rig();
    await r.add(tester, 'AAA', m1, compare: ['BBB', 'CCC']);
    await r.add(tester, 'BBB', h1, compare: ['AAA']);
    await r.add(tester, 'CCC', d1, compare: ['AAA', 'BBB']);
    await r.replay.goTo(now0 - 4 * hour);
    final rng = Random(5);
    var forward = 0;
    for (var i = 0; i < 300; i++) {
      r.active = i < 100 ? 0 : rng.nextInt(3);
      final c = r.cell.controller, before = c.bars.length;
      final back = rng.nextInt(3) == 0;
      final target = back ? c.previousReplayTime : c.nextReplayTime;
      back ? r.replay.stepBack() : r.replay.stepForward();
      await settle(tester);
      final can = target != null && target <= now0;
      expect(c.bars.length, can ? before + (back ? -1 : 1) : before,
          reason: 'step $i');
      if (can && !back) forward++;
      r.noFuture();
    }
    expect(forward, greaterThan(100));
    expect(r.errors, isEmpty);
    r.end();
  });

  group('picking', () {
    testWidgets('starts with a bar of any chart', (tester) async {
      r = Rig();
      await r.add(tester, 'AAA', m1);
      await r.add(tester, 'AAA', h1);
      expect(r.replay.on, isFalse);
      r.c().startDrawing('trendLine');
      r.replay.pick();
      expect(
          (r.replay.on, r.replay.picking, r.replay.time), (true, true, null));
      expect(r.c().activeTool, null);
      final hourly = last(r.c(1).bars) - 3 * hour;
      r.replay.picked(r.cells[1], hourly);
      expect((r.replay.picking, r.replay.time), (false, hourly + hour));
      expect(last(r.c(1).bars), hourly);
      expect(last(r.c().bars), hourly + hour - minute);
      r.noFuture();

      // Again: all bars are there to pick from, also later ones.
      r.replay.pick();
      expect(last(r.c().bars), now0 - 30000);
      final minutes = last(r.c().bars) - 20 * minute;
      r.replay.picked(r.cells[0], minutes);
      expect(last(r.c().bars), minutes);
      expect(last(r.c(1).bars), hourly + 2 * hour);
      r.end();
    });

    testWidgets('the running bar gives the last finished one', (tester) async {
      r = Rig();
      await r.add(tester, 'AAA', m1);
      r.replay.pick();
      r.replay.picked(r.cell, last(r.c().bars));
      expect(r.replay.time, now0 - 30000);
      expect(last(r.c().bars), now0 - 30000 - minute);
      r.end();
    });

    testWidgets('cancelled: back to what was', (tester) async {
      r = Rig();
      await r.add(tester, 'AAA', m1);
      final view = r.c().viewport.value;
      r.replay
        ..pick()
        ..cancelPick();
      expect(r.replay.on, isFalse);
      expect(r.c().viewport.value, view);
      await r.replay.goTo(now0 - hour);
      final t = r.replay.time;
      r.replay
        ..pick()
        ..pick() // twice changes nothing
        ..cancelPick();
      expect((r.replay.time, r.replay.picking), (t, false));
      r.noFuture();
      r.replay
        ..pick()
        ..stop();
      expect(r.replay.on, isFalse);
      expect(r.c().replayTime, null);
      r.end();
    });
  });

  group('playing', () {
    for (final ms in Replay.speeds) {
      testWidgets('one bar in $ms ms', (tester) async {
        r = Rig(speed: ms);
        await r.add(tester, 'AAA', m1);
        await r.replay.goTo(now0 - 2 * hour);
        final n = r.c().bars.length;
        r.replay.toggle();
        for (var i = 0; i < 5; i++) {
          await tester.pump(Duration(milliseconds: ms));
        }
        expect(r.c().bars.length, n + 5);
        r.replay.toggle();
        await tester.pump(const Duration(minutes: 1));
        expect((r.c().bars.length, r.replay.playing), (n + 5, false));
        r.end();
      });
    }

    testWidgets('another speed goes on at once', (tester) async {
      r = Rig(speed: 10000);
      await r.add(tester, 'AAA', m1);
      await r.replay.goTo(now0 - 2 * hour);
      final n = r.c().bars.length;
      r.replay.toggle();
      await tester.pump(const Duration(seconds: 1));
      r.replay.speed = const Duration(milliseconds: 100);
      await tester.pump(const Duration(milliseconds: 100));
      expect(r.c().bars.length, n + 1);
      r.end();
    });

    testWidgets('ends at the present, without the running bar', (tester) async {
      r = Rig(speed: 100);
      await r.add(tester, 'AAA', m1);
      await r.replay.goTo(now0 - 3 * minute);
      r.replay.toggle();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(r.replay.playing, isFalse);
      expect(r.replay.message, 'You are at the present');
      expect(last(r.c().bars), now0 - 30000 - minute);
      r.replay.toggle();
      expect(r.replay.playing, isFalse, reason: 'it says so at once');
      expect(r.replay.message, isNotNull);
      // A minute later that bar is over.
      r.now += minute;
      r.source.tick(now0 + minute, 150);
      r.replay.stepForward();
      expect(r.replay.message, null);
      expect(last(r.c().bars), now0 - 30000);
      r.replay.stepForward();
      expect(last(r.c().bars), now0 - 30000);
      expect(r.replay.message, isNotNull);
      r.end();
    });

    testWidgets('step back pauses, and ends at the first bar', (tester) async {
      r = Rig(speed: 100);
      await r.add(tester, 'AAA', m1);
      await r.replay.goTo(now0 - hour);
      r.replay
        ..toggle()
        ..stepBack();
      expect(r.replay.playing, isFalse);
      await r.replay.goTo(r.c().endOf(r.c().loadedBars.time(1).toInt()));
      expect(r.c().bars.length, 2);
      r.replay
        ..stepBack()
        ..stepBack()
        ..stepBack();
      expect(r.c().bars.length, 1);
      r.end();
    });
  });

  testWidgets('what arrives in a replay is there after it', (tester) async {
    Future<List<List<Bar>>> play(bool replay) async {
      final bars = {
        for (final t in [m1, h1]) t: history('AAA', t)
      };
      final source = TestSource(
          timeframesText: ['1', '60'], data: (_, t) => bars[t]!, page: 300);
      r = Rig(source: source, speed: 100);
      await r.add(tester, 'AAA', m1);
      await r.add(tester, 'AAA', h1);
      if (replay) {
        await r.replay.goTo(now0 - 3 * hour);
        r.replay.toggle();
      }
      Future<void> tick(int time, double price) async {
        for (final (_, s) in source.live) {
          if (s.hasListener) s.add((time: time, price: price, volume: 1));
        }
        await tester.pump(const Duration(milliseconds: 100));
        if (replay) r.noFuture();
      }

      await tick(now0 + 1000, 120);
      await tick(now0 + minute, 121);
      source.barsError = 'offline';
      final older = [for (final c in r.cells) c.loader.loadOlder()];
      await tester.pump(const Duration(milliseconds: 100));
      source.barsError = null;
      await tester.pump(const Duration(seconds: 3));
      await Future.wait(older);
      // The streams break; ten minutes are missing.
      for (final (_, s) in [...source.live]) {
        s.addError('gone');
      }
      for (final t in [m1, h1]) {
        final list = bars[t]!, step = t.duration.inMilliseconds;
        for (var k = 1; k <= (t == m1 ? 10 : 1); k++) {
          list.add(bar(last(r.c().loadedBars) ~/ step * step + k * step, 130));
        }
      }
      await tester.pump(const Duration(seconds: 2));
      await tick(now0 + 12 * minute, 140);
      await settle(tester);
      if (replay) {
        r.noFuture();
        r.replay.stop();
      }
      final result = [for (final c in r.cells) all(c.controller.bars)];
      for (final c in r.cells) {
        expect(c.controller.replayTime, null);
        final v = c.controller.viewport.value;
        if (replay) {
          expect(v.rightIndex, greaterThan(c.controller.bars.length - 1));
        }
      }
      r.end();
      return result;
    }

    final live = await play(false), replayed = await play(true);
    expect(replayed[0], live[0]);
    expect(replayed[1], live[1]);
    expect(live[0].length, greaterThan(600));
  });

  group('reaching', () {
    testWidgets('older pages until the chart gets there', (tester) async {
      r = Rig();
      await r.add(tester, 'AAA', h1);
      await r.add(tester, 'AAA', m1);
      expect(r.source.calls.length, 2);
      r.replay.pick();
      r.replay.picked(r.cell, last(r.c().bars) - 24 * hour);
      expect(r.replay.isReaching(r.cells[1]), isTrue);
      expect(r.replay.isOut(r.cells[1]), isFalse);
      await settle(tester);
      expect(r.replay.isReaching(r.cells[1]), isFalse);
      expect(r.c(1).bars.isEmpty, isFalse);
      r.noFuture();
      // Another interval keeps the moment.
      final t = r.replay.time;
      r.cells[0].loader.open(r.sym('BBB'), m1);
      await settle(tester);
      expect(r.replay.time, t);
      expect(last(r.c().bars), t! - minute);
      // So does a chart that is added.
      await r.add(tester, 'CCC', m1);
      expect(last(r.c(2).bars), t - minute);
      r.end();
    });

    testWidgets('no more, though an older page is still on its way',
        (tester) async {
      r = Rig();
      await r.add(tester, 'AAA', h1);
      await r.add(tester, 'AAA', m1);
      r.source.barsError = StateError('down');
      r.replay.pick();
      r.replay.picked(r.cells[0], last(r.c().bars) - 24 * hour);
      await settle(tester);
      expect(r.replay.isReaching(r.cells[1]), isTrue);
      // A bar that both have.
      r.active = 1;
      r.replay.pick();
      expect(r.replay.isReaching(r.cells[1]), isFalse);
      r.replay.picked(r.cells[1], last(r.c(1).bars) - 100 * minute);
      expect(r.replay.isReaching(r.cells[1]), isFalse);
      final n = r.c(1).bars.length;
      r.replay.stepForward();
      expect(r.c(1).bars.length, n + 1);
      r.replay.stop();
      expect(r.replay.isReaching(r.cells[1]), isFalse);
      r.end();
      await tester.pump(const Duration(minutes: 5));
    });

    testWidgets('picking after no bars shows the last ones', (tester) async {
      r = Rig(
          source: TestSource(
              timeframesText: ['60'],
              data: (id, t) => id == 'BBB'
                  ? run(48, start: now0 ~/ hour * hour - 47 * hour, step: hour)
                  : history(id, t),
              page: 300));
      await r.add(tester, 'AAA', h1);
      await r.add(tester, 'BBB', h1);
      await r.replay.goTo(now0 - 50 * hour);
      expect(r.c(1).bars.isEmpty, isTrue);
      r.replay.pick();
      expect(r.c(1).viewport.value.rightIndex, greaterThanOrEqualTo(47));
      r.end();
    });

    testWidgets('100 pages at most', (tester) async {
      r = Rig();
      r.source.page = 10;
      await r.add(tester, 'AAA', d1);
      await r.add(tester, 'AAA', m1);
      await r.replay.goTo(now0 - 5 * day);
      for (var i = 0; i < 20; i++) {
        await settle(tester);
      }
      expect(r.source.calls.where((c) => c.t == m1), hasLength(101));
      expect(r.replay.isOut(r.cells[1]), isTrue);
      r.replay.stepForward();
      await settle(tester);
      expect(r.source.calls.where((c) => c.t == m1), hasLength(101));
      expect(r.replay.isOut(r.cells[1]), isTrue);
      r.end();
    });

    testWidgets('a symbol younger than the moment is out, and comes later',
        (tester) async {
      final source = TestSource(
          timeframesText: ['60'],
          data: (id, t) => id == 'BBB'
              ? run(48, start: now0 ~/ hour * hour - 47 * hour, step: hour)
              : history(id, t),
          page: 300);
      r = Rig(source: source);
      await r.add(tester, 'AAA', h1);
      await r.add(tester, 'BBB', h1);
      await r.replay.goTo(now0 - 50 * hour);
      await settle(tester);
      expect(r.replay.isOut(r.cells[1]), isTrue);
      expect(r.replay.isOut(r.cells[0]), isFalse);
      for (var i = 0; i < 5; i++) {
        r.replay.stepForward();
      }
      expect(r.replay.isOut(r.cells[1]), isFalse);
      expect(r.c(1).bars.isEmpty, isFalse);
      r.end();
    });

    testWidgets('go to a date', (tester) async {
      r = Rig();
      await r.add(tester, 'AAA', m1);
      final first = r.c().loadedBars.time(0);
      final going = r.replay.goTo(now0 - 24 * hour);
      expect((r.replay.going, r.replay.time), (true, null));
      await settle(tester);
      await going;
      expect((r.replay.going, r.replay.time), (false, now0 - 24 * hour));
      expect(r.c().loadedBars.time(0), lessThan(first));
      // Scrolled away: the moment is on the screen all the same.
      r.c().viewport.value = const ChartViewport(rightIndex: 20);
      await r.replay.goTo(now0 - 10 * hour);
      expect(
          r.c().viewport.value.rightIndex, greaterThan(r.c().bars.length - 1));
      // After the present: the last finished bar.
      await r.replay.goTo(now0 + 100 * day);
      expect(r.replay.time, now0 - 30000);
      // Before all there is.
      r.source.page = 5000;
      final late = r.replay.goTo(now0 - 1000 * day);
      await settle(tester);
      await late;
      expect(r.replay.message,
          'That date cannot be reached. Try a bigger interval.');
      expect(r.replay.time, now0 - 30000, reason: 'all stays');
      r.replay.stepBack();
      expect(r.replay.message, null);
      r.end();
    });
  });

  group('changes in between', () {
    /// A source whose older pages the test answers.
    Future<TestSource> slow(WidgetTester tester) async {
      final source = TestSource(ids: ['AAA', 'BBB'], timeframesText: ['1']);
      r = Rig(source: source, speed: 100);
      for (final id in ['AAA', 'BBB']) {
        await r.add(tester, id, m1);
        source.calls.last.answer
            .complete(run(100, start: now0 ~/ minute * minute - 99 * minute));
        await settle(tester);
      }
      source.calls.clear();
      return source;
    }

    testWidgets('while going: stop, pick, another date, symbol, detach',
        (tester) async {
      for (final (name, act) in [
        ('stop', () => r.replay.stop()),
        ('pick', () => r.replay.pick()),
        ('symbol', () => r.cell.loader.open(r.sym('BBB'), m1)),
        (
          'detach',
          () {
            r.remove(0);
          }
        ),
        ('dispose', () => r.replay.dispose()),
      ]) {
        final source = await slow(tester);
        r.replay.goTo(now0 - 5 * hour);
        await settle(tester);
        expect(r.replay.going, isTrue, reason: name);
        act();
        final disposed = name == 'dispose';
        source.calls.first.answer
            .complete(run(300, start: now0 ~/ minute * minute - 399 * minute));
        await settle(tester);
        if (!disposed) {
          expect(r.replay.going, isFalse, reason: name);
          expect(r.replay.time, null, reason: name);
          expect(r.replay.message, null, reason: name);
          r.end();
        } else {
          while (r.cells.isNotEmpty) {
            final cell = r.cells.removeLast();
            cell.feed.dispose();
            cell.loader.dispose();
            cell.controller.dispose();
          }
        }
        expect(tester.takeException(), null);
      }
    });

    testWidgets('a second date wins', (tester) async {
      final source = await slow(tester);
      r.replay.goTo(now0 - 5 * hour);
      await settle(tester);
      await r.replay.goTo(now0 - hour);
      expect(r.replay.time, now0 - hour);
      source.calls.first.answer
          .complete(run(300, start: now0 ~/ minute * minute - 399 * minute));
      await settle(tester);
      expect((r.replay.time, r.replay.going), (now0 - hour, false));
      r.end();
    });

    testWidgets('while reaching and playing: nothing breaks or lives on',
        (tester) async {
      final source = await slow(tester);
      await r.replay.goTo(now0 - hour);
      r.replay.toggle();
      // The other symbol loads: steps wait for it.
      r.cell.loader.open(r.sym('BBB'), m1);
      final t = r.replay.time;
      await tester.pump(const Duration(seconds: 1));
      expect((r.replay.time, r.replay.playing), (t, true));
      source.calls.last.answer
          .complete(run(20, start: now0 ~/ minute * minute - 19 * minute));
      await settle(tester);
      expect(r.replay.isReaching(r.cell), isTrue);
      await tester.pump(const Duration(seconds: 1));
      expect(r.replay.time, t);
      // The active chart is another one: it goes on.
      r.active = 1;
      await tester.pump(const Duration(milliseconds: 100));
      expect(r.replay.time, greaterThan(t!));
      r.remove(0);
      r.active = 0;
      source.calls.last.answer
          .complete(run(300, start: now0 ~/ minute * minute - 399 * minute));
      await settle(tester);
      expect(r.replay.playing, isTrue);
      r.replay.pick();
      await tester.pump(const Duration(seconds: 1));
      expect(r.replay.time, null);
      expect(r.errors, isEmpty);
      r.end();
      // testWidgets fails if a timer is left.
    });
  });
}
