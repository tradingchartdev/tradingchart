import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/compare.dart';
import 'package:tradingchart_ui/src/terminal/loader.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'terminal_helpers.dart';

/// Lookups wait for the test when [manual].
class LookupSource extends TestSource {
  LookupSource({super.ids, super.timeframesText, super.data, super.page});

  bool manual = false;
  Object? lookupError;
  final lookups = <(List<String>, Completer<void>)>[];

  @override
  Future<List<SymbolInfo>> lookup(List<String> ids) async {
    final answer = Completer<void>();
    lookups.add((ids, answer));
    if (!manual) answer.complete();
    await answer.future;
    if (lookupError case final e?) throw e;
    return super.lookup(ids);
  }
}

void main() {
  final m1 = Timeframe.minutes(1), m5 = Timeframe.minutes(5);
  late LookupSource source;
  late TradingChartController c;
  late ChartLoader main;
  late CompareFeed feed;
  late List<Object> errors;
  final infos = <String, SymbolInfo>{};

  void make(LookupSource s) {
    source = s;
    infos.clear();
    errors = [];
    c = TradingChartController();
    main = ChartLoader(
        source: s, controller: c, onError: (e, _) => errors.add('main $e'));
    feed = CompareFeed(
        source: s,
        controller: c,
        main: main,
        infos: infos,
        translate: (s) => s.toUpperCase(),
        onError: (e, _) => errors.add(e));
  }

  void end() {
    feed.dispose();
    main.dispose();
    c.dispose();
  }

  void add(String id) => c.addCompared(
      ComparedSeries(id: id, color: freeCompareColor(c.comparison)));
  SymbolInfo sym(String id) => source.symbols.firstWhere((s) => s.id == id);
  int count(String id) => c.comparedBars(id).length;
  double first(String id) => c.comparedBars(id).time(0);
  ComparedSeries line(String id) =>
      c.comparison.series.firstWhere((s) => s.id == id);
  Iterable<BarsCall> calls(String id) => source.calls.where((k) => k.id == id);
  Iterable<String> open() =>
      source.live.where((l) => l.$2.hasListener).map((l) => l.$1);
  void tick(String id, int time, double price) => source.live
      .lastWhere((l) => l.$1 == id && l.$2.hasListener)
      .$2
      .add((time: time, price: price, volume: 0));

  LookupSource answering({int n = 200, int page = 100, List<String>? frames}) =>
      LookupSource(
          page: page,
          timeframesText: frames ?? ['1', '1D'],
          data: (id, t) => run(n,
              price: 10.0 * id.codeUnitAt(0), step: t.duration.inMilliseconds));

  testWidgets('bars, live prices and names; the main symbol first',
      (tester) async {
    make(answering());
    source.symbols = [
      SymbolInfo(id: 'AAA'),
      SymbolInfo(id: 'BBB', name: 'Bee'),
      SymbolInfo(id: 'CCC')
    ];
    add('BBB');
    add('CCC');
    expect(source.calls, isEmpty, reason: 'nothing before the chart');
    main.open(sym('AAA'), m1);
    await settle(tester);
    expect(source.calls.first.id, 'AAA');
    expect(source.lookups.single.$1, ['BBB', 'CCC']);
    expect((count('BBB'), count('CCC')), (100, 100));
    expect((line('BBB').name, line('BBB').note), ('Bee', null));
    expect(infos.keys, ['BBB', 'CCC']);
    final view = c.viewport.value, last = c.bars.close(99);
    final before = c.comparedBars('BBB').time(99).toInt();
    tick('BBB', before + 5, 777);
    expect(c.comparedBars('BBB').close(99), 777);
    tick('BBB', before + minute, 778);
    expect(count('BBB'), 101);
    expect(
        (c.viewport.value, c.bars.close(99), c.bars.length), (view, last, 100));
    expect(errors, isEmpty);
    end();
  });

  testWidgets('added later: known symbols need no lookup', (tester) async {
    make(answering());
    main.open(sym('AAA'), m1);
    await settle(tester);
    infos['BBB'] = sym('BBB');
    add('BBB');
    await settle(tester);
    expect(source.lookups, isEmpty);
    expect(count('BBB'), 100);
    // The chart's own symbol too.
    add('AAA');
    await settle(tester);
    expect(count('AAA'), 100);
    end();
  });

  testWidgets('slow, failing and empty beside a good one', (tester) async {
    make(LookupSource(ids: ['AAA', 'BBB', 'CCC', 'DDD', 'EEE']));
    for (final id in ['BBB', 'CCC', 'DDD', 'EEE', 'GONE']) {
      add(id);
    }
    main.open(sym('AAA'), m1);
    source.calls.single.answer.complete(run(50));
    await settle(tester);
    expect((main.status, c.bars.length), (LoadStatus.ready, 50));
    expect(
        (line('GONE').note, line('GONE').canRetry), ('UNKNOWN SYMBOL', false));
    calls('CCC').single.answer.completeError('down');
    calls('DDD').single.answer.complete([]);
    calls('EEE').single.answer.complete(run(50));
    await settle(tester);
    expect((line('BBB').note, line('EEE').note), (null, null));
    expect((line('CCC').note, line('CCC').canRetry), ('COULD NOT LOAD', true));
    expect((line('DDD').note, line('DDD').canRetry), ('NO DATA', false));
    expect(errors, ['down']);
    expect(count('EEE'), 50);

    feed.retry('CCC');
    expect(line('CCC').note, isNull);
    await settle(tester);
    calls('CCC').last.answer.complete(run(50));
    await settle(tester);
    expect((count('CCC'), line('CCC').note), (50, null));
    // The first price of an empty one.
    tick('DDD', t0, 5);
    expect((count('DDD'), line('DDD').note), (1, null));
    feed.retry('nobody');
    end();
  });

  testWidgets('a lookup that fails is done again', (tester) async {
    make(answering()..lookupError = 'offline');
    add('BBB');
    add('CCC');
    main.open(sym('AAA'), m1);
    await settle(tester);
    expect(c.bars.length, 100);
    expect(errors, ['offline']);
    expect((line('BBB').note, line('BBB').canRetry), ('COULD NOT LOAD', true));
    source.lookupError = null;
    feed.retry('BBB');
    await settle(tester);
    expect((count('BBB'), count('CCC')), (100, 0));
    end();
  });

  testWidgets('a source that throws at once', (tester) async {
    make(answering());
    source.data = (id, t) => id == 'BBB' ? throw StateError('no') : run(100);
    add('BBB');
    main.open(sym('AAA'), m1);
    await settle(tester);
    expect((c.bars.length, line('BBB').canRetry), (100, true));
    expect(errors, hasLength(1));
    end();
  });

  testWidgets('one bad price', (tester) async {
    make(answering());
    add('BBB');
    main.open(sym('AAA'), m1);
    await settle(tester);
    tick('BBB', t0 + 199 * minute, double.nan);
    tick('BBB', t0 + 199 * minute, 5);
    expect(errors, hasLength(1));
    expect(c.comparedBars('BBB').close(99), 5);
    end();
  });

  testWidgets('removed while it loads', (tester) async {
    make(LookupSource()..manual = true);
    add('BBB');
    add('CCC');
    main.open(sym('AAA'), m1);
    source.calls.single.answer.complete(run(50));
    await settle(tester);
    c.removeCompared('BBB');
    source.lookups.single.$2.complete();
    await settle(tester);
    expect(calls('BBB'), isEmpty);
    expect(open(), ['AAA', 'CCC']);
    c.removeCompared('CCC');
    expect(open(), ['AAA']);
    calls('CCC').single.answer.complete(run(50));
    await settle(tester);
    // And added again: a line of its own.
    add('CCC');
    await settle(tester);
    expect(count('CCC'), 0);
    calls('CCC').last.answer.complete(run(20));
    await settle(tester);
    expect(count('CCC'), 20);
    expect(errors, isEmpty);
    expect(tester.takeException(), isNull);
    end();
  });

  testWidgets('the end while things load', (tester) async {
    for (final at in ['lookup', 'bars', 'older']) {
      make(LookupSource(page: 10)..manual = at == 'lookup');
      if (at == 'older') source.data = null;
      add('BBB');
      main.open(sym('AAA'), m1);
      source.calls.single.answer.complete(run(50));
      await settle(tester);
      if (at == 'older') {
        calls('BBB').single.answer.complete(run(10, start: t0 + 40 * minute));
        await settle(tester);
        expect(calls('BBB'), hasLength(2));
      }
      final last = c.comparedBars('BBB').length;
      feed.dispose();
      expect(open(), ['AAA']);
      if (at == 'lookup') {
        source.lookups.single.$2.complete();
      } else {
        calls('BBB').last.answer.complete(run(5));
      }
      await settle(tester);
      expect(count('BBB'), last);
      c.removeCompared('BBB'); // it hears nothing any more
      main.dispose();
      c.dispose();
      expect(errors, isEmpty);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('another interval loads again, another symbol does not',
      (tester) async {
    make(answering(frames: ['1', '1D']));
    add('BBB');
    main.open(sym('AAA'), m1);
    await settle(tester);
    final asked = calls('BBB').length;
    main.open(sym('CCC'), m1);
    await settle(tester);
    expect(calls('BBB'), hasLength(asked));
    expect(count('BBB'), 100);
    main.open(sym('CCC'), Timeframe(BarUnit.day, 1));
    await tester.pump();
    expect(calls('BBB'), hasLength(asked + 1));
    expect(calls('BBB').last.t, Timeframe(BarUnit.day, 1));
    expect([for (final k in source.calls.skip(source.calls.length - 2)) k.id],
        ['CCC', 'BBB']);
    await settle(tester);
    expect(c.comparedBars('BBB').time(1) - first('BBB'), day);
    expect(open(), ['CCC', 'BBB']);
    end();
  });

  testWidgets('late bars of the interval before', (tester) async {
    make(LookupSource(timeframesText: ['1', '5']));
    add('BBB');
    main.open(sym('AAA'), m1);
    await settle(tester);
    main.open(sym('AAA'), m5);
    await settle(tester);
    calls('BBB').first.answer.complete(run(50));
    await settle(tester);
    expect(count('BBB'), 0);
    calls('BBB').last.answer.complete(run(30, step: 5 * minute));
    await settle(tester);
    expect(count('BBB'), 30);
    end();
  });

  testWidgets('built from smaller bars', (tester) async {
    make(answering(n: 3000, page: 1000));
    add('BBB');
    main.open(sym('AAA'), m5);
    await settle(tester);
    expect(calls('BBB').first.t, m1);
    expect(c.comparedBars('BBB').time(1) - first('BBB'), 5 * minute);
    end();
  });

  testWidgets('a broken stream and what was missed', (tester) async {
    var n = 100;
    make(LookupSource());
    source.data = (id, t) => run(id == 'BBB' ? n : 100);
    add('BBB');
    main.open(sym('AAA'), m1);
    await settle(tester);
    source.live.lastWhere((l) => l.$1 == 'BBB').$2.addError('gone');
    await settle(tester);
    expect(errors, ['gone']);
    n = 110;
    await tester.pump(const Duration(seconds: 1));
    tick('BBB', t0 + 110 * minute, 42);
    await settle(tester);
    expect(count('BBB'), 111);
    n = 120;
    feed.refresh();
    await settle(tester);
    expect(count('BBB'), 120);
    end();
  });

  group('older bars', () {
    testWidgets('until the first main bar', (tester) async {
      make(LookupSource());
      source
        ..page = 100
        // The other symbol has a bar only every fourth minute of the main one,
        // counted the other way round: four times as many bars.
        ..data = (id, t) =>
            id == 'AAA' ? run(400, step: minute) : run(1600, step: minute ~/ 4);
      add('BBB');
      main.open(sym('AAA'), m1);
      await settle(tester);
      expect(first('BBB'), lessThanOrEqualTo(c.bars.time(0)));
      final asked = calls('BBB').length;
      await settle(tester);
      expect(calls('BBB'), hasLength(asked), reason: 'enough');
      await main.loadOlder();
      await settle(tester);
      expect(first('BBB'), lessThanOrEqualTo(c.bars.time(0)));
      expect(calls('BBB').map((k) => k.before).toSet(),
          hasLength(calls('BBB').length));
      end();
    });

    /// Two minutes of [settle]: many pages.
    Future<void> long(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        await settle(tester);
      }
    }

    testWidgets('a coin over a market that is closed', (tester) async {
      make(LookupSource(page: 100));
      source.data = (id, t) => run(id == 'AAA' ? 1000 : 1000 + 60 * 60);
      add('BBB');
      main.open(sym('AAA'), m1);
      await long(tester);
      expect(first('BBB'), lessThanOrEqualTo(c.bars.time(0)));
      end();
    });

    testWidgets('100 pages at most after the last main bar', (tester) async {
      make(LookupSource(page: 10));
      source.data = (id, t) => run(id == 'AAA' ? 100 : 100 + 5000);
      add('BBB');
      main.open(sym('AAA'), m1);
      await long(tester);
      expect(calls('BBB'), hasLength(101));
      end();
    });

    testWidgets('a line that opens anew starts from nothing', (tester) async {
      make(LookupSource(page: 100));
      var seconds = 6000;
      source.data =
          (id, t) => id == 'AAA' ? run(100) : run(seconds ~/ 6, step: 6000);
      add('BBB');
      main.open(sym('AAA'), m1);
      await long(tester);
      expect(first('BBB'), c.bars.time(0));
      final asked = calls('BBB').length;
      seconds += 1200 * 6; // too many pages to fill
      feed.refresh();
      await long(tester);
      expect(calls('BBB').length, greaterThan(asked + 20));
      expect(first('BBB'), c.bars.time(0));
      end();
    });

    testWidgets('at most 10 pages for each main page', (tester) async {
      make(LookupSource());
      source.data = (id, t) => id == 'AAA'
          ? run(4000)
          : run(4000 * 60, step: 1000); // 60 times as many
      source.page = 100;
      add('BBB');
      main.open(sym('AAA'), m1);
      await settle(tester);
      expect(calls('BBB'), hasLength(11));
      unawaited(main.loadOlder());
      await settle(tester);
      expect(calls('BBB'), hasLength(21));
      // Two main pages at once: one loop, no page twice.
      await main.loadOlder();
      await main.loadOlder();
      for (var i = 0; i < 4; i++) {
        await settle(tester);
      }
      expect(calls('BBB'), hasLength(41));
      expect(calls('BBB').map((k) => k.before).toSet(), hasLength(41));
      // Added late: it may load as many as those before.
      add('CCC');
      for (var i = 0; i < 6; i++) {
        await settle(tester);
      }
      expect(calls('CCC'), hasLength(41));
      // Another main symbol starts anew.
      main.open(sym('CCC'), m1);
      await settle(tester);
      expect(errors, isEmpty);
      end();
    });

    testWidgets('a source that ends', (tester) async {
      make(LookupSource());
      source.data =
          (id, t) => id == 'AAA' ? run(300) : run(20, start: t0 + 280 * minute);
      add('BBB');
      main.open(sym('AAA'), m1);
      await settle(tester);
      expect(calls('BBB'), hasLength(2));
      await main.loadOlder();
      await settle(tester);
      expect(calls('BBB'), hasLength(2));
      expect(count('BBB'), 20);
      end();
    });
  });

  testWidgets('only what changed reaches the chart', (tester) async {
    make(answering());
    add('BBB');
    main.open(sym('AAA'), m1);
    await settle(tester);
    var heard = 0;
    c.addListener(() => heard++);
    tick('BBB', t0 + 199 * minute, 5);
    expect(heard, 1);
    tick('BBB', t0 + 200 * minute, 6); // a new bar, and the interval is set
    expect(heard, 2);
    end();
  });

  test('colours: the first free one', () {
    expect(freeCompareColor(const Comparison()), compareColors.first);
    expect(
        freeCompareColor(Comparison(series: [
          for (final i in [0, 2])
            ComparedSeries(id: '$i', color: compareColors[i])
        ])),
        compareColors[1]);
    expect(
        freeCompareColor(Comparison(series: [
          for (var i = 0; i < 5; i++)
            ComparedSeries(id: '$i', color: compareColors[i])
        ])),
        compareColors.first);
  });
}
