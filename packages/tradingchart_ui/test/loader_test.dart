import 'dart:async';

import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/loader.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'terminal_helpers.dart';

class SavingSource extends TestSource implements SavedBarsSource {
  SavingSource(this.saved) : super(timeframesText: ['1'], page: 10000);
  final List<Bar> saved;
  @override
  Future<List<Bar>> savedBars(SymbolInfo s, Timeframe t) async => saved;
}

void main() {
  final m1 = Timeframe.minutes(1), h1 = Timeframe.minutes(60);
  late TestSource source;
  late TradingChartController c;
  late ChartLoader loader;
  late List<Object> errors;

  void make(TestSource s) {
    source = s;
    c = TradingChartController();
    errors = [];
    loader =
        ChartLoader(source: s, controller: c, onError: (e, _) => errors.add(e));
  }

  SymbolInfo sym(String id) => source.symbols.firstWhere((s) => s.id == id);
  void end() {
    loader.dispose();
    c.dispose();
  }

  List<Bar> bars() => [for (var i = 0; i < c.bars.length; i++) c.bars[i]];

  testWidgets('a late answer for an earlier symbol is dropped', (tester) async {
    make(TestSource());
    loader.open(sym('AAA'), m1);
    loader.open(sym('BBB'), m1);
    expect(loader.status, LoadStatus.loading);
    source.calls[1].answer.complete(run(5, price: 200));
    await settle(tester);
    expect((loader.status, c.bars.length), (LoadStatus.ready, 5));
    source.calls[0].answer.complete(run(9));
    await settle(tester);
    expect(bars(), run(5, price: 200));
    loader.open(sym('CCC'), m1);
    loader.open(sym('AAA'), m1);
    source.calls[2].answer.completeError('late');
    source.calls[3].answer.complete(run(3));
    await settle(tester);
    expect(errors, isEmpty);
    expect(c.bars.length, 3);
    end();
  });

  testWidgets('bid and ask: of the shown symbol only', (tester) async {
    final quotes = {
      for (final id in ['AAA', 'BBB']) id: StreamController<BidAsk?>()
    };
    source = TestSource();
    c = TradingChartController();
    loader = ChartLoader(
        source: source,
        controller: c,
        onError: (e, _) => fail('$e'),
        bidAsk: (s) => quotes[s.id]!.stream);
    loader.open(sym('AAA'), m1);
    quotes['AAA']!.add((bid: 1, ask: 2));
    await tester.pump();
    expect(c.bidAsk.value, (bid: 1.0, ask: 2.0));
    loader.open(sym('BBB'), m1);
    expect(c.bidAsk.value, null, reason: 'not the one of the symbol before');
    quotes['AAA']!.add((bid: 3, ask: 4));
    await tester.pump();
    expect(c.bidAsk.value, null);
    quotes['BBB']!.add((bid: 5, ask: 6));
    await tester.pump();
    expect(c.bidAsk.value, (bid: 5.0, ask: 6.0));
    end();
  });

  testWidgets('events: of the shown symbol only', (tester) async {
    ChartEvent event(int time) => ChartEvent(
        time: time,
        kind: 'Results',
        color: 0xFFFF0000,
        mark: const SizedBox(),
        details: (_, __) => const SizedBox());
    final told = {
      for (final id in ['AAA', 'BBB']) id: StreamController<List<ChartEvent>>()
    };
    source = TestSource();
    c = TradingChartController();
    loader = ChartLoader(
        source: source,
        controller: c,
        onError: (e, _) => fail('$e'),
        events: (s) => told[s.id]!.stream);
    loader.open(sym('AAA'), m1);
    told['AAA']!.add([event(1)]);
    await tester.pump();
    expect(c.events.value.single.time, 1);
    loader.open(sym('BBB'), m1);
    expect(c.events.value, isEmpty);
    told['AAA']!.add([event(2)]);
    told['BBB']!.add([event(3)]);
    await tester.pump();
    expect(c.events.value.single.time, 3);
    end();
  });

  group('bars on the device', () {
    testWidgets('show at once; the newest page goes over them', (tester) async {
      final all = run(30);
      make(SavingSource(all.sublist(0, 20)));
      loader.open(sym('AAA'), m1);
      await settle(tester);
      expect((loader.status, c.bars.length), (LoadStatus.ready, 20));
      // A price must not close the gap before the bars do.
      source.tick(all.last.time, 777);
      expect(c.bars.length, 20);
      c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 12);
      source.calls.single.answer.complete(all.sublist(10));
      await settle(tester);
      expect(bars().sublist(0, 29), all.sublist(0, 29));
      expect(c.bars.close(29), 777);
      expect(c.viewport.value.rightIndex, 12, reason: 'the user moved it');
      loader.loadOlder();
      await settle(tester);
      expect(source.calls.last.before, all.first.time);
      end();
    });

    testWidgets('too old ones go away; none is as always', (tester) async {
      final all = run(30);
      make(SavingSource(all.sublist(0, 5)));
      loader.open(sym('AAA'), m1);
      await settle(tester);
      source.calls.single.answer.complete(all.sublist(10));
      await settle(tester);
      expect(bars(), all.sublist(10));
      end();
      make(SavingSource(const []));
      loader.open(sym('AAA'), m1);
      await settle(tester);
      expect(loader.status, LoadStatus.loading);
      source.calls.single.answer.complete(all);
      await settle(tester);
      expect(bars(), all);
      end();
    });

    testWidgets('stay when the source fails, and it is asked again',
        (tester) async {
      final all = run(30);
      make(SavingSource(all.sublist(0, 20))..barsError = 'down');
      loader.open(sym('AAA'), m1);
      await settle(tester);
      expect((loader.status, c.bars.length), (LoadStatus.ready, 20));
      expect(errors, ['down']);
      (source..barsError = null).data = (_, __) => all;
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      expect(bars(), all);
      end();
    });

    testWidgets('build bigger timeframes', (tester) async {
      final all = run(1200);
      make(SavingSource(all.sublist(0, 1000))..data = (_, __) => all);
      loader.open(sym('AAA'), Timeframe.minutes(2));
      await settle(tester);
      expect(bars(), joinBars(all, m1, Timeframe.minutes(2)));
      end();
    });

    testWidgets('of an earlier symbol are dropped', (tester) async {
      make(SavingSource(run(20)));
      loader.open(sym('AAA'), m1);
      loader.open(sym('BBB'), m1);
      await settle(tester);
      expect(source.calls.map((c) => c.id), ['BBB']);
      end();
    });
  });

  testWidgets('the chart has the pip of its symbol', (tester) async {
    make(TestSource());
    loader.open(SymbolInfo(id: 'AAA', pip: 0.01), m1);
    expect(c.pip, 0.01);
    loader.open(sym('BBB'), m1);
    expect(c.pip, isNull);
    end();
  });

  testWidgets('another symbol has bricks of the automatic size again',
      (tester) async {
    make(TestSource());
    c
      ..chartType = ChartType.renko
      ..brickSize = 5;
    for (final (i, (id, t, size)) in [
      ('AAA', m1, 5.0), // as it was saved
      ('AAA', h1, 5.0),
      ('BBB', m1, null)
    ].indexed) {
      loader.open(sym(id), t);
      source.calls[i].answer.complete(run(30));
      await settle(tester);
      expect(c.brickSize, size);
    }
    end();
  });

  testWidgets('a new timeframe keeps drawings and indicators', (tester) async {
    make(TestSource(timeframesText: ['1', '5']));
    c
      ..addIndicator(Rsi(14))
      ..addDrawing(const Drawing(
          id: 'x', tool: 'horizontalLine', anchors: [(time: 0, price: 1)]));
    loader.open(sym('AAA'), m1);
    source.calls.last.answer.complete(run(30));
    await settle(tester);
    loader.open(sym('AAA'), Timeframe.minutes(5));
    expect(c.bars.isEmpty, isTrue);
    source.calls.last.answer.complete(run(30, step: 5 * minute));
    await settle(tester);
    expect(c.drawings.value.drawings, hasLength(1));
    expect(c.indexOfIndicator(Rsi(14).id), isNonNegative);
    expect(c.interval, const Duration(minutes: 5));
    end();
  });

  testWidgets('live prices', (tester) async {
    make(TestSource());
    loader.open(sym('AAA'), m1);
    source.tick(t0 + 4 * minute + 1, 150); // before the bars
    source.calls.last.answer.complete(run(5));
    await settle(tester);
    expect(c.bars.close(4), 150);
    source.tick(t0 + 5 * minute, 160, volume: 3);
    expect(c.bars.length, 6);
    expect(c.bars.volume(5), 3);
    source.tick(t0, 1); // much too late
    source.tick(t0 + 6 * minute, double.nan);
    expect(c.bars.length, 6);
    expect(errors, hasLength(1));
    final old = source.live.last.$2;
    loader.open(sym('BBB'), m1);
    expect(old.hasListener, isFalse);
    end();
  });

  testWidgets('failure, retry, empty', (tester) async {
    make(TestSource());
    loader.open(sym('AAA'), m1);
    source.calls.last.answer.completeError('no network');
    await settle(tester);
    expect(loader.status, LoadStatus.failed);
    expect(errors, ['no network']);
    source.tick(t0, 5);
    expect(c.bars.isEmpty, isTrue); // not a chart of one bar
    loader.open(sym('AAA'), m1);
    expect(loader.status, LoadStatus.loading);
    source.calls.last.answer.complete([]);
    await settle(tester);
    expect(loader.status, LoadStatus.empty);
    source.tick(t0 + 30000, 5);
    expect((loader.status, c.bars.length, c.bars.time(0)),
        (LoadStatus.ready, 1, t0));
    end();
  });

  testWidgets('bars that are not valid fail the load', (tester) async {
    make(TestSource());
    loader.open(sym('AAA'), m1);
    source.calls.last.answer
        .complete([Bar(time: t0, open: 1, high: 1, low: 2, close: 1)]);
    await settle(tester);
    expect((loader.status, errors.length), (LoadStatus.failed, 1));
    end();
  });

  testWidgets('built timeframes', (tester) async {
    final all = run(40000, start: t0 + 17 * minute);
    make(TestSource(data: (_, __) => all, page: 5000));
    await loader.open(sym('AAA'), h1);
    expect(source.calls, hasLength(2)); // 150 bars are there
    expect(c.bars.length, inInclusiveRange(165, 167));
    source.page = 500;
    source.calls.clear();
    await loader.open(sym('AAA'), h1);
    expect(source.calls.every((k) => k.t == m1), isTrue);
    expect(source.calls, hasLength(10)); // 10 pages come first
    expect(c.bars.length, inInclusiveRange(82, 84));
    var before = c.bars.length;
    while (true) {
      await loader.loadOlder();
      if (c.bars.length == before) break;
      before = c.bars.length;
    }
    expect(bars(), joinBars(all, m1, h1, complete: true));
    expect(errors, isEmpty);
    end();
  });

  testWidgets('small pages: each call gives a whole bar', (tester) async {
    final all = run(3000);
    make(TestSource(data: (_, __) => all, page: 25));
    await loader.open(sym('AAA'), h1);
    expect(source.calls, hasLength(10));
    final before = c.bars.length;
    await loader.loadOlder();
    expect(c.bars.length, before + 1);
    end();
  });

  testWidgets('older bars of a timeframe of the source', (tester) async {
    final all = run(250);
    make(TestSource(data: (_, __) => all));
    await loader.open(sym('AAA'), m1);
    expect(c.bars.length, 100);
    await loader.loadOlder();
    expect(c.bars.length, 200);
    await loader.loadOlder();
    expect(bars(), all);
    await loader.loadOlder();
    final asked = source.calls.length;
    await loader.loadOlder(); // the end is known
    expect(source.calls.length, asked);
    end();
  });

  testWidgets('many older bars come in one go', (tester) async {
    final all = run(1050);
    for (final t in [m1, Timeframe.minutes(5)]) {
      make(TestSource(data: (_, __) => all));
      await loader.open(sym('AAA'), t);
      final shown = c.bars.length;
      var changes = 0;
      c.addListener(() => changes++);
      await loader.loadUntil(shown + 50);
      expect(c.bars.length, greaterThanOrEqualTo(shown + 50));
      expect(c.bars.length, lessThan(shown + 160));
      expect(changes, 1);
      final asked = source.calls.length;
      await loader.loadUntil(10);
      expect(source.calls, hasLength(asked), reason: 'there are enough');
      await loader.loadUntil(100000);
      expect(bars(), joinBars(all, m1, t, complete: true));
      expect(loader.hasOlder, isFalse);
      end();
    }
  });

  testWidgets('many older bars: an error, another symbol', (tester) async {
    make(TestSource(data: (_, __) => run(1000)));
    await loader.open(sym('AAA'), m1);
    source.barsError = 'no network';
    await loader.loadUntil(500);
    expect((errors.length, c.bars.length), (1, 100));
    source
      ..barsError = null
      ..data = null; // the test answers
    final loading = loader.loadUntil(500);
    await settle(tester);
    source.data = (_, __) => run(40, price: 200);
    await loader.open(sym('BBB'), m1);
    await loading;
    source.calls[source.calls.length - 2].answer.complete(run(100));
    await settle(tester);
    expect(bars(), run(40, price: 200));
    end();
  });

  testWidgets('older bars that fail can be asked for again', (tester) async {
    make(TestSource(data: (_, __) => run(250)));
    await loader.open(sym('AAA'), m1);
    source.barsError = 'no network';
    var done = false;
    loader.loadOlder().then((_) => done = true);
    await settle(tester);
    expect(errors, ['no network']);
    await tester.pump(const Duration(seconds: 1));
    expect(errors, hasLength(1), reason: 'told once');
    source.barsError = null;
    expect(done, isFalse);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect((done, c.bars.length), (true, 200));
    // Closing while it waits.
    source.barsError = 'no network';
    loader.loadOlder();
    await settle(tester);
    end();
    await tester.pump(const Duration(minutes: 1));
    expect(errors, hasLength(2));
  });

  testWidgets('a built bar that needs more than ten pages', (tester) async {
    final all = run(4 * 1440 + 20 * 60);
    make(TestSource(data: (_, __) => all));
    final d1 = Timeframe.parse('1D');
    await loader.open(sym('AAA'), d1);
    expect(loader.status, LoadStatus.ready);
    source.tick(all.last.time + 1, 101);
    while (true) {
      final n = c.bars.length;
      await loader.loadOlder();
      if (c.bars.length == n) break;
    }
    expect(
        bars().map((b) => b.time), [for (var i = 0; i < 5; i++) t0 + i * day]);
    expect(errors, isEmpty);
    end();
  });

  testWidgets('a new live bar does not end the history', (tester) async {
    final all = run(3000);
    make(TestSource(data: (_, __) => all, page: 25));
    await loader.open(sym('AAA'), h1);
    final first = c.bars.time(0);
    source.data = null; // the test answers
    final older = loader.loadOlder();
    await settle(tester);
    source.tick(all.last.time + hour, 100);
    source.data = (_, __) => all;
    source.calls.last.answer.complete(all.sublist(2725, 2750));
    await older;
    expect(c.bars.time(0), lessThan(first));
    end();
  });

  testWidgets('two that ask for older bars at once get one page',
      (tester) async {
    final all = run(350);
    make(TestSource(data: (_, __) => all));
    await loader.open(sym('AAA'), m1);
    loader.loadOlder();
    loader.loadOlder();
    await settle(tester);
    expect(source.calls, hasLength(2));
    expect(bars(), all.sublist(150));
    await loader.loadOlder();
    expect(bars(), all.sublist(50));
    end();
  });

  testWidgets('switching frees a chart that waits for older bars',
      (tester) async {
    make(TestSource());
    loader.open(sym('AAA'), m1);
    source.calls.last.answer.complete(run(5));
    await settle(tester);
    var done = false;
    loader.loadOlder().then((_) => done = true);
    await settle(tester);
    expect(done, isFalse);
    loader.open(sym('BBB'), m1);
    await settle(tester);
    expect(done, isTrue);
    end();
  });

  test('what a source can serve', () {
    List<String> offered(List<String> has, List<String> want) => [
          for (final t in ChartLoader.offered(TestSource(timeframesText: has),
              [for (final w in want) Timeframe.parse(w)]))
            t.text
        ];
    const want = ['30S', '1', '5', '240', '1D', '1W', '1M'];
    expect(offered(['1'], want), ['1', '5', '240', '1D']);
    expect(offered(['1', '1D'], want), ['1', '5', '240', '1D', '1W', '1M']);
    expect(offered(['1S'], want), ['30S', '1', '5']); // 4h: 14400 bars
    expect(offered([], want), isEmpty);
  });

  testWidgets('the biggest usable timeframe is asked for', (tester) async {
    make(TestSource(timeframesText: ['1', '15', '30', '1D']));
    for (final (want, asked) in [
      ('45', '15'),
      ('60', '30'),
      ('1W', '1D'),
      ('7', '1')
    ]) {
      loader.open(sym('AAA'), Timeframe.parse(want));
      expect(source.calls.last.t.text, asked);
    }
    expect(() => loader.open(sym('AAA'), Timeframe.seconds(5)),
        throwsArgumentError);
    end();
  });

  testWidgets('a broken stream: retry times, gap filled, view stays',
      (tester) async {
    var all = run(300);
    make(TestSource(data: (_, __) => all));
    await loader.open(sym('AAA'), m1);
    c.viewport.value = const ChartViewport(barSpacing: 10, rightIndex: 60);
    for (final wait in [1, 2, 4, 8, 16, 30, 30]) {
      final n = source.live.length;
      source.live.last.$2.addError('gone');
      await tester.pump(Duration(seconds: wait, milliseconds: -10));
      expect(source.live.length, n, reason: '$wait s');
      await tester.pump(const Duration(milliseconds: 10));
      expect(source.live.length, n + 1, reason: '$wait s');
    }
    expect(errors, ['gone']); // told once
    all = run(320);
    source.tick(all.last.time + 1, 77);
    source.tick(all.last.time + 2, 78);
    await settle(tester);
    expect(c.bars.length, 120);
    expect(bars().sublist(0, 119), all.sublist(200, 319));
    expect(c.bars.close(119), 78);
    expect(
        c.viewport.value, const ChartViewport(barSpacing: 10, rightIndex: 60));
    // Prices came for a while: the times start again.
    await tester.pump(const Duration(seconds: 10));
    source.live.last.$2.close();
    await tester.pump(const Duration(seconds: 1));
    expect(source.live, hasLength(9));
    end();
  });

  testWidgets('a stream that gives one price and ends is not hammered',
      (tester) async {
    make(TestSource(data: (_, __) => run(100)));
    await loader.open(sym('AAA'), m1);
    for (var s = 0; s < 40; s++) {
      final (_, live) = source.live.last;
      if (live.hasListener) {
        source.tick(t0 + 100 * minute + s, 100);
        live.close();
      }
      await tester.pump(const Duration(seconds: 1));
    }
    expect(source.live.length, lessThan(8));
    // One that lives for a while starts the times again.
    await tester.pump(const Duration(seconds: 30));
    source.tick(t0 + 101 * minute, 100);
    await tester.pump(const Duration(seconds: 11));
    final n = source.live.length;
    source.live.last.$2.close();
    await tester.pump(const Duration(seconds: 1));
    expect(source.live.length, n + 1);
    end();
  });

  testWidgets('a long gap takes more pages, a very long one a new load',
      (tester) async {
    var all = run(300);
    make(TestSource(data: (_, __) => all));
    await loader.open(sym('AAA'), m1);
    all = run(750);
    await loader.refresh();
    expect(bars(), all.sublist(200));
    final epoch = c.epoch;
    all = run(5000);
    await loader.refresh();
    expect(c.epoch, greaterThan(epoch));
    expect(bars(), all.sublist(4900));
    end();
  });

  testWidgets('a gap in a built timeframe', (tester) async {
    var all = run(6000);
    make(TestSource(data: (_, __) => all, page: 700));
    await loader.open(sym('AAA'), h1);
    all = run(9100);
    await loader.refresh();
    final want = joinBars(all, m1, h1);
    expect(bars(), want.sublist(want.length - c.bars.length));
    end();
  });

  testWidgets('filling fails: prices wait, then go on', (tester) async {
    make(TestSource(data: (_, __) => run(100)));
    await loader.open(sym('AAA'), m1);
    source.barsError = 'no network';
    loader.refresh();
    await settle(tester);
    source.tick(t0 + 200 * minute, 50);
    expect(c.bars.length, 100);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect(c.bars.length, 101);
    expect(errors, hasLength(3));
    end();
  });

  testWidgets('refresh while loading does nothing; after a failure it loads',
      (tester) async {
    make(TestSource());
    loader.open(sym('AAA'), m1);
    loader.refresh();
    expect(source.calls, hasLength(1));
    source.calls.last.answer.completeError('x');
    await settle(tester);
    loader.refresh();
    expect((loader.status, source.calls.length), (LoadStatus.loading, 2));
    end();
  });

  testWidgets('the interval of a month is its real length', (tester) async {
    int month(int y, int m) => DateTime.utc(y, m).millisecondsSinceEpoch;
    make(TestSource(timeframesText: ['1M']));
    loader.open(sym('AAA'), Timeframe.parse('1M'));
    source.calls.last.answer
        .complete([bar(month(2026, 12)), bar(month(2027, 1))]);
    await settle(tester);
    expect(c.interval, const Duration(days: 31));
    source.tick(month(2027, 2) + 5, 1);
    expect(c.interval, const Duration(days: 28));
    end();
  });

  group('a source that behaves badly', () {
    testWidgets('overlapping, repeated and unordered pages', (tester) async {
      make(TestSource());
      loader.open(sym('AAA'), m1);
      final all = run(30);
      source.calls.last.answer.complete([...all.sublist(20).reversed, all[25]]);
      await settle(tester);
      expect(bars(), all.sublist(20));
      loader.loadOlder();
      await settle(tester);
      source.calls.last.answer.complete(all.sublist(10, 28));
      await settle(tester);
      expect(bars(), all.sublist(10));
      loader.loadOlder();
      await settle(tester);
      source.calls.last.answer.complete(all.sublist(10)); // nothing older
      await settle(tester);
      final asked = source.calls.length;
      await loader.loadOlder();
      expect(source.calls.length, asked);
      expect(errors, isEmpty);
      end();
    });

    testWidgets('methods that throw at once', (tester) async {
      make(_Throwing());
      await loader.open(sym('AAA'), m1);
      expect(loader.status, LoadStatus.failed);
      expect(errors, isNotEmpty);
      end();
    });

    testWidgets('a stream that ends at once', (tester) async {
      make(_Ending());
      await loader.open(sym('AAA'), m1);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 2));
      expect((source as _Ending).opened, 3);
      expect(errors, hasLength(1));
      end();
    });
  });

  testWidgets('closing during every kind of wait', (tester) async {
    make(TestSource()); // first load
    loader.open(sym('AAA'), m1);
    end();
    source.calls.last.answer.complete(run(5));
    await settle(tester);

    make(TestSource()); // older bars
    loader.open(sym('AAA'), m1);
    source.calls.last.answer.complete(run(5));
    await settle(tester);
    loader.loadOlder();
    await settle(tester);
    end();
    source.calls.last.answer.completeError('late');
    await settle(tester);

    make(TestSource(data: (_, __) => run(9))); // gap, then the retry
    await loader.open(sym('AAA'), m1);
    source.barsError = 'x';
    loader.refresh();
    await settle(tester);
    source.live.last.$2.close();
    end();
    await tester.pump(const Duration(minutes: 1));
    expect(source.live, hasLength(1));
  });

  testWidgets('bars come back to the start of a line', (tester) async {
    final all = run(1050);
    double ago(int n) => all[all.length - n].time.toDouble();
    Drawing line(String id, int from, int to, {String tool = 'trendLine'}) =>
        Drawing(id: id, tool: tool, anchors: [
          (time: ago(from), price: 100),
          if (tool != 'horizontalLine') (time: ago(to), price: 101)
        ]);
    Future<int> shown(Drawing d) async {
      make(TestSource(data: (_, __) => all));
      c.setDrawings(DrawingSet([d]));
      await loader.open(sym('AAA'), m1);
      await settle(tester);
      final n = c.bars.length;
      end();
      return n;
    }

    expect(await shown(line('a', 450, 20)), 500);
    expect(await shown(line('a', 450, 300)), 100, reason: 'out of sight');
    expect(await shown(line('a', 450, 300, tool: 'ray')), 500);
    expect(await shown(line('a', 450, 0, tool: 'horizontalLine')), 100);
    expect(await shown(line('a', 90, 20)), 100);

    // Drawn later, as on another chart of the symbol.
    make(TestSource(data: (_, __) => all));
    await loader.open(sym('AAA'), m1);
    await settle(tester);
    c.setDrawings(DrawingSet([line('a', 250, 20)]));
    await settle(tester);
    expect(c.bars.length, 300);
    end();
  });
}

class _Throwing extends TestSource {
  @override
  Future<List<Bar>> bars(SymbolInfo s, Timeframe t, {int? before}) =>
      throw StateError('bars');
  @override
  Stream<PriceTick> ticks(SymbolInfo s) => throw StateError('ticks');
}

class _Ending extends TestSource {
  _Ending() : super(data: (_, __) => run(5));
  int opened = 0;
  @override
  Stream<PriceTick> ticks(SymbolInfo s) {
    opened++;
    return const Stream.empty();
  }
}
