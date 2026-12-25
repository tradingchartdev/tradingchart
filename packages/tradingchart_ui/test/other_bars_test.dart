import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/compare.dart';
import 'package:tradingchart_ui/src/terminal/loader.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'terminal_helpers.dart';

/// For each bar the close of the bar of [symbol] at its time.
class Follows extends Indicator {
  Follows(this.symbol, {this.frame, this.color = 1});
  final String symbol;
  final Timeframe? frame;
  final int color;
  final from = <int>[];

  @override
  String get id => 'follows_$symbol${frame?.text ?? ''}';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;
  @override
  List<PlotSpec> get plots => [LinePlot(name: 'x', color: color)];
  @override
  List<BarsKey> otherBars(BarsKey chart) =>
      [(symbol: symbol, timeframe: frame ?? chart.timeframe)];
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      throw StateError('computeWith is called');
  @override
  void computeWith(BarData bars, int fromIndex, List<Float64List> out,
      BarsKey? chart, List<BarData> others) {
    from.add(fromIndex);
    for (var i = fromIndex; i < bars.length; i++) {
      final k = others.isEmpty ? 0 : others.single.countUntil(bars.time(i));
      out[0][i] = k == 0 ? double.nan : others.single.close(k - 1);
    }
  }

  @override
  Map<String, Object?> toJson() => {'type': id};
}

/// Finds out what it needs only while it computes.
class Finds extends Follows {
  Finds(super.symbol);
  bool _knows = false;

  @override
  String get id => 'finds_$symbol';
  @override
  List<BarsKey> otherBars(BarsKey chart) =>
      _knows ? super.otherBars(chart) : const [];
  @override
  void computeWith(BarData bars, int fromIndex, List<Float64List> out,
      BarsKey? chart, List<BarData> others) {
    super.computeWith(bars, fromIndex, out, chart, others);
    if (bars.length > 0) _knows = true;
  }
}

void main() {
  final m1 = Timeframe.minutes(1), m5 = Timeframe.minutes(5);
  late TestSource source;
  late TradingChartController c;
  late ChartLoader main;
  late CompareFeed feed;
  late List<Object> errors;

  void make(TestSource s) {
    source = s;
    errors = [];
    c = TradingChartController(volume: false);
    main = ChartLoader(
        source: s, controller: c, onError: (e, _) => errors.add('main $e'));
    feed = CompareFeed(
        source: s,
        controller: c,
        main: main,
        infos: {},
        translate: (s) => s,
        onError: (e, _) => errors.add(e));
  }

  void end() {
    feed.dispose();
    main.dispose();
    c.dispose();
  }

  SymbolInfo sym(String id) => source.symbols.firstWhere((s) => s.id == id);
  Iterable<BarsCall> calls(String id) => source.calls.where((k) => k.id == id);
  Iterable<String> open() =>
      source.live.where((l) => l.$2.hasListener).map((l) => l.$1);
  double at(int k, int i) => c.plotValues(k)[0][i];
  TestSource answering({int n = 300, int page = 100}) => TestSource(
      page: page,
      timeframesText: ['1', '5', '1D'],
      data: (id, t) => run(n,
          price: 10.0 * id.codeUnitAt(0), step: t.duration.inMilliseconds));

  testWidgets('bars that an indicator names after it has computed',
      (tester) async {
    make(answering());
    c.addIndicator(Finds('BBB'));
    main.open(sym('AAA'), m1);
    await settle(tester);
    expect(at(0, 99), closeTo(660, 2));
    expect(calls('BBB'), hasLength(1));
    expect(errors, isEmpty);
    end();
  });

  testWidgets('the bars an indicator names, live, and gone with it',
      (tester) async {
    make(answering());
    final x = Follows('BBB');
    c.addIndicator(x);
    expect(source.calls, isEmpty, reason: 'nothing before the chart');
    main.open(sym('AAA'), m1);
    await settle(tester);
    expect(source.calls.first.id, 'AAA');
    expect(at(0, 99), closeTo(660, 2));
    x.from.clear();
    final last = c.bars.time(99).toInt();
    void tick(int time, double price) => source.live
        .lastWhere((l) => l.$1 == 'BBB' && l.$2.hasListener)
        .$2
        .add((time: time, price: price, volume: 0));
    tick(last + 5, 777);
    expect(at(0, 99), 777);
    expect(x.from, [99], reason: 'not all bars again');
    c.removeIndicator(x.id);
    await settle(tester);
    expect(open(), ['AAA']);
    expect(errors, isEmpty);
    end();
  });

  testWidgets('two share the same bars; new settings keep them',
      (tester) async {
    make(answering());
    main.open(sym('AAA'), m1);
    await settle(tester);
    c.addIndicator(Follows('BBB'));
    c.addIndicator(Follows('BBB', frame: m5));
    await settle(tester);
    expect(calls('BBB').map((k) => k.t), containsAll([m1, m5]));
    final n = calls('BBB').length;
    c.replaceIndicator(Follows('BBB').id, Follows('BBB', color: 2));
    await settle(tester);
    expect(calls('BBB'), hasLength(n));
    expect(at(0, 99), closeTo(660, 2));
    end();
  });

  testWidgets('older bars of the chart bring older ones of the other',
      (tester) async {
    make(answering());
    c.addIndicator(Follows('BBB'));
    main.open(sym('AAA'), m1);
    await settle(tester);
    await main.loadOlder();
    await settle(tester);
    expect(c.bars.length, 200);
    expect(at(0, 0), closeTo(660, 2));
    end();
  });

  testWidgets('shorter bars: 10 more pages, once', (tester) async {
    // Both end now.
    make(TestSource(
        timeframesText: ['1', '60'],
        data: (id, t) =>
            run(t == m1 ? 12000 : 200, step: t.duration.inMilliseconds)));
    c.addIndicator(Follows('AAA', frame: m1));
    main.open(sym('AAA'), Timeframe.minutes(60));
    await settle(tester);
    Iterable<BarsCall> short() => calls('AAA').where((k) => k.t == m1);
    expect(short(), hasLength(11));
    await main.loadOlder();
    await settle(tester);
    expect(c.bars.length, 200);
    expect(short(), hasLength(11));
    end();
  });

  testWidgets('another symbol or timeframe of the chart', (tester) async {
    make(answering());
    c.addIndicator(Follows('BBB'));
    main.open(sym('AAA'), m1);
    await settle(tester);
    main.open(sym('CCC'), m5);
    await settle(tester);
    expect(calls('BBB').last.t, m5);
    expect(at(0, 99), closeTo(660, 2));
    expect(open(), unorderedEquals(['CCC', 'BBB']));
    end();
  });

  testWidgets('what cannot be had leaves it empty; an error is tried again',
      (tester) async {
    make(TestSource(timeframesText: ['5']));
    c.addIndicator(Follows('GONE'));
    c.addIndicator(Follows('BBB', frame: m1));
    c.addIndicator(Follows('CCC'));
    main.open(sym('AAA'), m5);
    source.calls.single.answer.complete(run(50, step: 5 * minute));
    await settle(tester);
    expect(calls('GONE'), isEmpty);
    expect(calls('BBB'), isEmpty, reason: 'no 1 minute bars there');
    calls('CCC').single.answer.completeError('down');
    await settle(tester);
    expect(errors, ['down']);
    expect(at(2, 49).isNaN, isTrue);
    await tester.pump(const Duration(seconds: 31));
    calls('CCC').last.answer.complete(run(50, step: 5 * minute, price: 7));
    await settle(tester);
    expect(at(2, 49), closeTo(7, 2));
    end();
  });

  testWidgets('no more tries for an indicator that is gone', (tester) async {
    final s = _NoLookup();
    make(s);
    c.addIndicator(Follows('BBB'));
    main.open(sym('AAA'), m1);
    await settle(tester);
    expect(s.tries, 1);
    c.removeIndicator(Follows('BBB').id);
    await settle(tester);
    s.answer.completeError('down');
    await settle(tester);
    await tester.pump(const Duration(seconds: 65));
    expect(s.tries, 1);
    end();
  });

  testWidgets('the same indicator put back keeps the other bars',
      (tester) async {
    make(answering());
    final x = Follows('BBB');
    c.addIndicator(x);
    main.open(sym('AAA'), m1);
    await settle(tester);
    c.removeIndicator(x.id);
    c.addIndicator(x);
    await settle(tester);
    expect(at(0, 50), closeTo(660, 2));
    c.applyTemplate(c.template);
    await settle(tester);
    expect(at(0, 50), closeTo(660, 2));
    end();
  });

  testWidgets('in a replay the later bars are there, but are not computed',
      (tester) async {
    make(answering());
    c.addIndicator(Follows('BBB'));
    main.open(sym('AAA'), m1);
    await settle(tester);
    c.setReplayTime(c.bars.time(50).toInt());
    final before = at(0, 49);
    source.live.last.$2
        .add((time: c.loadedBars.time(99).toInt(), price: 9999, volume: 0));
    expect(at(0, 49), before);
    end();
  });

  test('changes: computed again when it says so', () async {
    final changes = StreamController<void>.broadcast(sync: true);
    final x = _Told(changes.stream);
    final c = TradingChartController(volume: false)
      ..setBars(run(10))
      ..addIndicator(x);
    var told = 0;
    c.addListener(() => told++);
    x.value = 5;
    changes.add(null);
    expect((c.plotValues(0)[0][9], told), (5, 1));
    c.removeIndicator(x.id);
    expect(changes.hasListener, isFalse);
    c.addIndicator(x);
    c.dispose();
    expect(changes.hasListener, isFalse);
    await changes.close();
  });
}

class _NoLookup extends TestSource {
  final answer = Completer<List<SymbolInfo>>();
  int tries = 0;
  @override
  Future<List<SymbolInfo>> lookup(List<String> ids) {
    tries++;
    return answer.future;
  }
}

class _Told extends Follows {
  _Told(this.changes) : super('BBB');
  @override
  final Stream<void> changes;
  double value = 0;
  @override
  void computeWith(BarData bars, int fromIndex, List<Float64List> out,
          BarsKey? chart, List<BarData> others) =>
      out[0].fillRange(fromIndex, bars.length, value);
}
