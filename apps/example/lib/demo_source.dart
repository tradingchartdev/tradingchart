import 'dart:async';
import 'dart:math';

import 'package:tradingchart_ui/tradingchart_ui.dart';

/// Forty made-up symbols with random prices that move while you look: works
/// offline. Yours asks your server.
class DemoSource extends ListSymbolSource {
  DemoSource({this.clock = DateTime.now});

  final DateTime Function() clock;
  static const _page = 1000;

  @override
  final List<SymbolInfo> symbols = [
    for (final MapEntry(key: category, value: list) in _names.entries)
      for (final (id, description, price) in list)
        SymbolInfo(
          id: id,
          description: description,
          category: category,
          precision: price < 10
              ? 5
              : price < 1000
              ? 2
              : 1,
        ),
  ];

  /// 5m to 4h are built from the minutes, weeks and months from the days.
  @override
  final timeframes = [Timeframe.minutes(1), Timeframe(BarUnit.day, 1)];

  final _markets = <String, _Market>{};
  _Market _market(String id) => _markets[id] ??= _Market(
    id.codeUnits.fold(7, (a, b) => a * 31 + b),
    [
      for (final list in _names.values) ...list,
    ].firstWhere((e) => e.$1 == id).$3,
    clock,
  );

  @override
  Future<List<Bar>> bars(SymbolInfo s, Timeframe t, {int? before}) async {
    if (before != null) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    final m = _market(s.id);
    final all = t.unit == BarUnit.day ? m.days : m.minutes;
    final end = before == null
        ? all.length
        : all.where((b) => b.time < before).length;
    return all.sublist(max(0, end - _page), end);
  }

  @override
  Stream<PriceTick> ticks(SymbolInfo s) => _market(s.id).live.stream;

  @override
  Stream<Map<String, SymbolQuote>> quotes(Set<String> ids) async* {
    yield {for (final id in ids) id: _market(id).quote};
    final rng = Random(), list = ids.toList();
    yield* Stream.periodic(const Duration(milliseconds: 400), (_) {
      final id = list[rng.nextInt(list.length)];
      _market(id).tick();
      return {id: _market(id).quote};
    });
  }
}

/// One symbol's prices.
class _Market {
  _Market(int seed, double price, this.clock) : _rng = Random(seed) {
    final now = clock().millisecondsSinceEpoch;
    final minute = now - now % _minute;
    minutes = _walk(7 * 1440, minute, _minute, price, price * 0.0003);
    final from = _whole.first;
    _older = _walk(1500, from.time - _day, _day, from.open, price * 0.01);
  }

  static const _minute = 60000, _day = 1440 * _minute;
  final DateTime Function() clock;
  final Random _rng;

  /// The same prices for all charts of the symbol.
  late final StreamController<PriceTick> live = StreamController.broadcast(
    onListen: () => _timer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => tick(),
    ),
    onCancel: () => _timer?.cancel(),
  );
  Timer? _timer;
  late final List<Bar> minutes;

  /// Days before those that are made of [minutes].
  late final List<Bar> _older;

  List<Bar> get _whole =>
      joinBars(minutes, Timeframe.minutes(1), Timeframe(BarUnit.day, 1));
  List<Bar> get days => [..._older, ..._whole];

  /// [n] bars up to [end], the last one closing at [price].
  List<Bar> _walk(int n, int end, int length, double price, double step) {
    var close = price;
    return List.generate(n, (i) {
      final c = close;
      final open = max(price / 5, c + (_rng.nextDouble() - 0.5) * step * 2);
      close = open;
      return Bar(
        time: end - i * length,
        open: open,
        high: max(open, c) + _rng.nextDouble() * step / 2,
        low: min(open, c) - _rng.nextDouble() * step / 2,
        close: c,
        volume: (100 + _rng.nextDouble() * 900) * length / _minute,
      );
    }).reversed.toList();
  }

  void tick() {
    final last = minutes.last;
    final tick = (
      time: clock().millisecondsSinceEpoch,
      price: last.close * (1 + (_rng.nextDouble() - 0.5) * 0.0002),
      volume: _rng.nextDouble() * 5,
    );
    final next = addTick(last, tick, Timeframe.minutes(1));
    if (next != null) {
      if (next.time == last.time) minutes.removeLast();
      minutes.add(next);
    }
    live.add(tick);
  }

  SymbolQuote get quote {
    final today = minutes.last.time - minutes.last.time % _day;
    return SymbolQuote(
      price: minutes.last.close,
      previousClose: minutes.lastWhere((b) => b.time < today).close,
    );
  }
}

const _names = {
  'Currencies': [
    ('AURORA', 'Aurora / Boreas', 1.1),
    ('BOREAS', 'Boreas / Drift', 78.4),
    ('CIRRUS', 'Cirrus / Aurora', 0.86),
    ('DRIFT', 'Drift / Ember', 152.35),
    ('EMBER', 'Ember / Aurora', 1.27),
    ('FJORD', 'Fjord / Gale', 10.62),
    ('GALE', 'Gale / Aurora', 0.65),
    ('HALO', 'Halo / Drift', 0.91),
    ('INDIGO', 'Indigo / Aurora', 7.18),
    ('JASPER', 'Jasper / Halo', 18.4),
  ],
  'Metals': [
    ('SUNSTONE', 'Sunstone, ounce', 2310.0),
    ('MOONSTONE', 'Moonstone, ounce', 29.6),
    ('REDROCK', 'Redrock, tonne', 9840.0),
    ('BLUEROCK', 'Bluerock, tonne', 2615.0),
    ('WHITESAND', 'White sand, tonne', 412.0),
    ('BLACKSAND', 'Black sand, tonne', 388.5),
    ('STARDUST', 'Stardust, gram', 965.0),
    ('METEOR', 'Meteor iron, tonne', 1130.0),
    ('AMBER', 'Amber, kilo', 74.2),
    ('CORAL', 'Coral, kilo', 51.9),
  ],
  'Companies': [
    ('ACORN', 'Acorn Bakeries', 184.2),
    ('BRIDGE', 'Bridge Builders', 62.75),
    ('CANDLE', 'Candle Works', 23.4),
    ('DOLPHIN', 'Dolphin Shipping', 311.0),
    ('ENGINE', 'Engine House', 97.3),
    ('FALCON', 'Falcon Air', 45.15),
    ('GARDEN', 'Garden Foods', 128.6),
    ('HARBOR', 'Harbor Logistics', 210.9),
    ('ISLAND', 'Island Hotels', 38.8),
    ('JOURNEY', 'Journey Maps', 502.4),
  ],
  'Coins': [
    ('COMET', 'Comet', 41250.0),
    ('NEBULA', 'Nebula', 2280.0),
    ('PULSAR', 'Pulsar', 148.0),
    ('QUASAR', 'Quasar', 0.52),
    ('ORBIT', 'Orbit', 6.9),
    ('PHOTON', 'Photon', 0.081),
    ('RIPTIDE', 'Riptide', 14.3),
    ('TWILIGHT', 'Twilight', 33.7),
    ('VORTEX', 'Vortex', 1.94),
    ('ZENITH', 'Zenith', 580.0),
  ],
};
