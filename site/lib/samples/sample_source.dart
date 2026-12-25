import 'dart:async';
import 'dart:math';

import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

/// Twelve made-up symbols with prices that move. Your own source asks your
/// server instead.
class SampleSource extends ListSymbolSource {
  final _random = Random(5);
  final _bars = <String, List<Bar>>{};
  final _price = <String, double>{};

  // #region symbols
  @override
  final symbols = [
    _symbol('AURORA', 'Aurora Airlines', 'Shares', 184.2),
    _symbol('BOREAS', 'Boreas Energy', 'Shares', 62.75),
    _symbol('CIRRUS', 'Cirrus Software', 'Shares', 412.6),
    _symbol('DRIFT', 'Drift Motors', 'Shares', 27.4),
    _symbol('EMBER', 'Ember Foods', 'Shares', 95.1),
    _symbol('FJORD', 'Fjord Shipping', 'Shares', 143.8),
    _symbol('SUNSTONE', 'Sunstone, one ounce', 'Metals', 2380),
    _symbol('MOONSTONE', 'Moonstone, one ounce', 'Metals', 31.2),
    _symbol('REDROCK', 'Redrock, one pound', 'Metals', 4.35),
    _symbol('COMET', 'Comet coin', 'Coins', 64200),
    _symbol('NEBULA', 'Nebula coin', 'Coins', 3150),
    _symbol('PULSAR', 'Pulsar coin', 'Coins', 148.5),
  ];

  static final _firstPrice = <String, double>{};
  static SymbolInfo _symbol(String id, String text, String kind, double price) {
    _firstPrice[id] = price;
    return SymbolInfo(
      id: id,
      description: text,
      category: kind,
      precision: price < 10 ? 4 : 2,
    );
  }
  // #endregion

  // #region bars
  /// What this source has. The chart builds 5 minutes, 4 hours, 1 week and
  /// others from these.
  @override
  final timeframes = [
    Timeframe.minutes(1),
    Timeframe.minutes(60),
    Timeframe(BarUnit.day, 1),
  ];

  /// 1,000 bars at a time: the newest ones, or those just before [before].
  @override
  Future<List<Bar>> bars(SymbolInfo s, Timeframe t, {int? before}) async {
    final all = _bars['${s.id} $t'] ??= sampleBars(
      count: 4000,
      step: t.duration,
      price: _priceOf(s.id),
      seed: s.id.length * 7 + s.id.codeUnits.last + t.duration.inMinutes,
    );
    final older = before == null
        ? all
        : all.where((bar) => bar.time < before).toList();
    return older.sublist(max(0, older.length - 1000));
  }
  // #endregion

  // #region live
  double _priceOf(String id) => _price[id] ?? _firstPrice[id]!;

  double _move(String id) =>
      _price[id] = _priceOf(id) * (1 + (_random.nextDouble() - 0.5) * 0.0006);

  /// The price of one symbol, twice a second.
  @override
  Stream<PriceTick> ticks(SymbolInfo s) => Stream.periodic(
    const Duration(milliseconds: 500),
    (_) => (
      time: DateTime.now().millisecondsSinceEpoch,
      price: _move(s.id),
      volume: _random.nextDouble() * 5,
    ),
  );

  /// For the watchlist: first all prices, then only what changed.
  @override
  Stream<Map<String, SymbolQuote>> quotes(Set<String> ids) async* {
    SymbolQuote quote(String id) => SymbolQuote(
      price: _priceOf(id),
      // Yesterday's price, for the change in percent.
      previousClose: _firstPrice[id]! * (0.97 + id.length % 5 * 0.013),
    );
    yield {for (final id in ids) id: quote(id)};
    final list = ids.toList();
    if (list.isEmpty) return;
    yield* Stream.periodic(const Duration(milliseconds: 700), (_) {
      final id = list[_random.nextInt(list.length)];
      _move(id);
      return {id: quote(id)};
    });
  }

  // #endregion
}
