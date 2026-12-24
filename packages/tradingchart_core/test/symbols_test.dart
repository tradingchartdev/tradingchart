import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

class Fixed extends ListSymbolSource {
  Fixed(this.symbols);

  @override
  final List<SymbolInfo> symbols;
  @override
  List<Timeframe> get timeframes => [Timeframe.minutes(1)];
  @override
  Future<List<Bar>> bars(SymbolInfo s, Timeframe t, {int? before}) async => [];
  @override
  Stream<PriceTick> ticks(SymbolInfo s) => const Stream.empty();
  @override
  Stream<Map<String, SymbolQuote>> quotes(Set<String> ids) =>
      const Stream.empty();
}

void main() {
  final source = Fixed([
    SymbolInfo(id: 'XEURX', category: 'Other'),
    SymbolInfo(
        id: 'GOLD', description: 'Gold in euros (EUR)', category: 'Metals'),
    SymbolInfo(id: 'EURUSD', category: 'Forex'),
    SymbolInfo(id: 'EUR', category: 'Forex'),
    SymbolInfo(id: 'NONE'),
  ]);
  Future<List<String>> ids(String q, [String? category]) async =>
      [for (final s in await source.search(q, category: category)) s.id];

  test('search puts the best match first', () async {
    expect(await ids('eur'), ['EUR', 'EURUSD', 'XEURX', 'GOLD']);
    expect(await ids(' GOLD '), ['GOLD']);
    expect(await ids('euros'), ['GOLD']);
    expect(await ids(''), ['XEURX', 'GOLD', 'EURUSD', 'EUR', 'NONE']);
    expect(await ids('eur', 'Forex'), ['EUR', 'EURUSD']);
    expect(await ids('', 'Nothing'), isEmpty);
    expect(await ids('zzz'), isEmpty);
  });

  test('lookup keeps the order asked for', () async {
    final found = await source.lookup(['GOLD', 'GONE', 'EUR']);
    expect([for (final s in found) s.id], ['GOLD', 'EUR']);
  });

  test('categories in order of first use', () {
    expect(source.categories, ['Other', 'Metals', 'Forex']);
  });

  test('exchange', () {
    final s = SymbolInfo(id: 'X:A', name: 'A', exchange: 'X');
    expect(SymbolInfo.fromJson(s.toJson()), s);
    expect(s, isNot(SymbolInfo(id: 'X:A', name: 'A')));
    expect(SymbolInfo(id: 'A').toJson(), isNot(contains('exchange')));
  });

  test('groups', () {
    SymbolInfo s(Map<String, String> groups) =>
        SymbolInfo(id: 'A', groups: groups);
    final a = s({'Sector': 'Tech', 'Exchange': 'X'});
    expect(a, s({'Exchange': 'X', 'Sector': 'Tech'}));
    expect(a.hashCode, s({'Exchange': 'X', 'Sector': 'Tech'}).hashCode);
    expect(a, isNot(s({'Sector': 'Tech', 'Country': 'X'})));
    expect(a, isNot(s({})));
    expect(SymbolInfo.fromJson(jsonDecode(jsonEncode(a))), a);
    expect(s({}).toJson(), isNot(contains('groups')));
    for (final bad in [
      3,
      {'Sector': 1}
    ]) {
      expect(() => SymbolInfo.fromJson({'id': 'A', 'groups': bad}),
          throwsFormatException);
    }
  });

  test('extended hours', () {
    const q = SymbolQuote(price: 100, volume: 5, extendedPrice: 101);
    expect(q.extendedPercent, 1);
    expect(q, isNot(const SymbolQuote(price: 100, extendedPrice: 101)));
    expect(const SymbolQuote(price: 100).extendedPercent, isNull);
    expect(
        const SymbolQuote(price: 0, extendedPrice: 1).extendedPercent, isNull);
  });

  test('symbol JSON', () {
    final s = SymbolInfo(
        id: 'A/B', name: 'A', description: 'd', category: 'c', precision: 5);
    expect(SymbolInfo.fromJson(jsonDecode(jsonEncode(s))), s);
    expect(SymbolInfo.fromJson({'id': 'X'}), SymbolInfo(id: 'X'));
    expect(SymbolInfo(id: 'X').name, 'X');
    for (final bad in [
      null, 'x', <String, Object?>{}, {'id': ''},
      {'id': 'X', 'precision': 13}, //
      {'id': 'X', 'name': 3},
    ]) {
      expect(() => SymbolInfo.fromJson(bad), throwsFormatException);
    }
    expect(() => SymbolInfo(id: ''), throwsArgumentError);
    expect(() => SymbolInfo(id: 'X', name: ''), throwsArgumentError);
    expect(() => SymbolInfo(id: 'X', precision: -1), throwsArgumentError);
    final pip = SymbolInfo(id: 'X', pip: 0.0001);
    expect(SymbolInfo.fromJson(pip.toJson()), pip);
    expect(pip, isNot(SymbolInfo(id: 'X')));
    expect(SymbolInfo(id: 'X').toJson().containsKey('pip'), isFalse);
    expect(SymbolInfo.fromJson({'id': 'X', 'pip': 1}).pip, 1);
    expect(() => SymbolInfo.fromJson({'id': 'X', 'pip': 0}),
        throwsFormatException);
    expect(() => SymbolInfo(id: 'X', pip: double.nan), throwsArgumentError);
  });

  test('quote changes', () {
    const q = SymbolQuote(price: 110, previousClose: 100);
    expect((q.change, q.changePercent), (10, 10));
    expect(const SymbolQuote(price: 110).change, isNull);
    expect(const SymbolQuote(price: 110).changePercent, isNull);
    expect(const SymbolQuote(price: 5, previousClose: 0).change, 5);
    expect(const SymbolQuote(price: 5, previousClose: 0).changePercent, isNull);
    const below = SymbolQuote(price: -5, previousClose: -10); // up 5
    expect(below.changePercent, 50);
    expect(const SymbolQuote(price: 1, bid: 1),
        const SymbolQuote(price: 1, bid: 1));
  });
}
