import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

const minute = 60000, hour = 60 * minute, day = 24 * hour;

/// Tuesday, midnight UTC.
final t0 = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;

Bar bar(int time, [double price = 100]) => Bar(
    time: time,
    open: price,
    high: price + 1,
    low: price - 1,
    close: price,
    volume: 10);

/// [n] bars from [start] on, with prices around [price].
List<Bar> run(int n, {int? start, int step = minute, double price = 100}) => [
      for (var i = 0; i < n; i++)
        bar((start ?? t0) + i * step, price + (i * 7 % 13) / 10)
    ];

typedef BarsCall = ({
  String id,
  Timeframe t,
  int? before,
  Completer<List<Bar>> answer
});

/// A source the test controls. With [data] it answers by itself, in pages.
class TestSource extends ListSymbolSource {
  TestSource(
      {List<String>? ids,
      this.timeframesText = const ['1'],
      this.data,
      this.page = 100})
      : symbols = [
          for (final i in ids ?? ['AAA', 'BBB', 'CCC']) SymbolInfo(id: i)
        ];

  @override
  List<SymbolInfo> symbols;
  final List<String> timeframesText;
  @override
  List<Timeframe> get timeframes =>
      [for (final t in timeframesText) Timeframe.parse(t)];

  /// All bars of a symbol.
  List<Bar> Function(String id, Timeframe t)? data;
  int page;
  Object? barsError;
  final calls = <BarsCall>[];

  @override
  Future<List<Bar>> bars(SymbolInfo s, Timeframe t, {int? before}) {
    final call =
        (id: s.id, t: t, before: before, answer: Completer<List<Bar>>());
    calls.add(call);
    if (barsError case final e?) {
      call.answer.completeError(e);
    } else if (data case final data?) {
      final all = [
        for (final b in data(s.id, t))
          if (before == null || b.time < before) b
      ];
      call.answer
          .complete(all.length > page ? all.sublist(all.length - page) : all);
    }
    return call.answer.future;
  }

  /// Live streams, in the order they were opened.
  final live = <(String, StreamController<PriceTick>)>[];

  @override
  Stream<PriceTick> ticks(SymbolInfo s) {
    final c = StreamController<PriceTick>(sync: true);
    live.add((s.id, c));
    return c.stream;
  }

  void tick(int time, double price, {double volume = 0}) =>
      live.last.$2.add((time: time, price: price, volume: volume));

  final quoteStreams =
      <(Set<String>, StreamController<Map<String, SymbolQuote>>)>[];

  @override
  Stream<Map<String, SymbolQuote>> quotes(Set<String> ids) {
    final c = StreamController<Map<String, SymbolQuote>>(sync: true);
    quoteStreams.add((ids, c));
    return c.stream;
  }
}

/// Lets futures finish; no time passes.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump();
  }
}
