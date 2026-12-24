import 'bar.dart';
import 'json.dart';
import 'timeframe.dart';

/// One instrument of a [SymbolSource].
final class SymbolInfo {
  /// [name] is what the user sees; default: [id]. Throws [ArgumentError] for
  /// an empty id, a precision outside 0 to 12 or a [pip] that is not above 0.
  SymbolInfo({
    required this.id,
    String? name,
    this.description = '',
    this.category = '',
    this.exchange = '',
    this.precision = 2,
    this.pip,
    this.groups = const {},
  }) : name = name ?? id {
    if (id.isEmpty) throw ArgumentError.value(id, 'id', 'must not be empty');
    if (this.name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    if (precision < 0 || precision > 12) {
      throw ArgumentError.value(precision, 'precision', 'must be 0..12');
    }
    if (pip case final p? when !(p > 0 && p.isFinite)) {
      throw ArgumentError.value(p, 'pip', 'must be above 0');
    }
  }

  /// Only [id] is required. Throws [FormatException].
  factory SymbolInfo.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('a symbol must be a JSON object');
    }
    String text(String key, String or) =>
        json[key] == null ? or : readField<String>(json, key);
    final id = readField<String>(json, 'id');
    try {
      return SymbolInfo(
          id: id,
          name: text('name', id),
          description: text('description', ''),
          category: text('category', ''),
          exchange: text('exchange', ''),
          precision: readOptInt(json, 'precision') ?? 2,
          pip: json['pip'] == null
              ? null
              : readField<num>(json, 'pip').toDouble(),
          groups: {
            if (json['groups'] != null)
              for (final MapEntry(:key, :value)
                  in readField<Map<String, Object?>>(json, 'groups').entries)
                key: value is String
                    ? value
                    : throw FormatException('"groups" holds texts: $value')
          });
    } on ArgumentError catch (e) {
      throw FormatException('$e');
    }
  }

  /// Unique in its source.
  final String id;
  final String name;
  final String description;

  /// One of [SymbolSource.categories], or empty.
  final String category;

  /// Where its prices come from, or empty. The symbol search shows it: two
  /// symbols of different exchanges may have the same [name].
  final String exchange;

  /// Decimals of its prices.
  final int precision;

  /// Price of one pip, such as 0.0001 for EURUSD: measuring drawings then
  /// also show pips.
  final double? pip;

  /// What a watchlist can be grouped by, besides [category]: any names and
  /// values, such as `{'Sector': 'Technology', 'Exchange': 'NASDAQ'}`.
  final Map<String, String> groups;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'category': category,
        if (exchange.isNotEmpty) 'exchange': exchange,
        'precision': precision,
        if (pip != null) 'pip': pip,
        if (groups.isNotEmpty) 'groups': groups,
      };

  @override
  bool operator ==(Object other) =>
      other is SymbolInfo &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      other.category == category &&
      other.exchange == exchange &&
      other.precision == precision &&
      other.pip == pip &&
      other.groups.length == groups.length &&
      groups.entries.every((e) => other.groups[e.key] == e.value);

  @override
  int get hashCode => Object.hash(
      id,
      name,
      description,
      category,
      exchange,
      precision,
      pip,
      Object.hashAllUnordered(
          groups.entries.map((e) => Object.hash(e.key, e.value))));

  @override
  String toString() => 'SymbolInfo($id)';
}

/// The latest price of a symbol, for lists.
final class SymbolQuote {
  const SymbolQuote(
      {required this.price,
      this.previousClose,
      this.bid,
      this.ask,
      this.volume,
      this.extendedPrice});

  final double price;

  /// What [change] is measured from. Null: no change is shown.
  final double? previousClose;
  final double? bid;
  final double? ask;

  /// Traded today. Null: not known.
  final double? volume;

  /// The price before the market opens or after it closes. Null: there is
  /// none now.
  final double? extendedPrice;

  double? get change => switch (previousClose) {
        final before? => price - before,
        null => null,
      };

  double? get changePercent => switch (previousClose) {
        null || 0 => null,
        final before => (price - before) / before.abs() * 100,
      };

  /// From [price] to [extendedPrice].
  double? get extendedPercent => switch (extendedPrice) {
        final after? when price != 0 => (after - price) / price.abs() * 100,
        _ => null,
      };

  @override
  bool operator ==(Object other) =>
      other is SymbolQuote &&
      other.price == price &&
      other.previousClose == previousClose &&
      other.bid == bid &&
      other.ask == ask &&
      other.volume == volume &&
      other.extendedPrice == extendedPrice;

  @override
  int get hashCode =>
      Object.hash(price, previousClose, bid, ask, volume, extendedPrice);

  @override
  String toString() => 'SymbolQuote($price, before: $previousClose)';
}

/// Where symbols and prices come from. The app writes one for its server;
/// these packages never contact a server themselves.
abstract interface class SymbolSource {
  /// The tabs of the symbol search. May be empty.
  List<String> get categories;

  /// The timeframes [bars] can serve. Bigger ones are built from them.
  List<Timeframe> get timeframes;

  /// Symbols for [query], best first; for an empty one, those to start with.
  Future<List<SymbolInfo>> search(String query, {String? category});

  /// The symbols with these [ids], such as those of a saved list. Unknown
  /// ones are left out.
  Future<List<SymbolInfo>> lookup(List<String> ids);

  /// One page of bars of [t], one of [timeframes], oldest first: the newest
  /// ones, or those just before [before] (UTC milliseconds). Empty: there are
  /// no more.
  Future<List<Bar>> bars(SymbolInfo s, Timeframe t, {int? before});

  /// Live prices of [s]. Listened to once per call; when it ends or fails it
  /// is asked for again.
  Stream<PriceTick> ticks(SymbolInfo s);

  /// Quotes of [ids]: first all of them, then only the changed ones.
  Stream<Map<String, SymbolQuote>> quotes(Set<String> ids);
}

/// A [SymbolSource] that keeps bars on the device can also be this. A chart
/// then shows them at once, and asks for the newest ones as always.
abstract interface class SavedBarsSource {
  /// What [SymbolSource.bars] gave last for the newest page; empty: nothing.
  Future<List<Bar>> savedBars(SymbolInfo s, Timeframe t);
}

/// A [SymbolSource] with a fixed list of [symbols].
abstract class ListSymbolSource implements SymbolSource {
  List<SymbolInfo> get symbols;

  @override
  List<String> get categories => {
        for (final s in symbols)
          if (s.category.isNotEmpty) s.category
      }.toList();

  @override
  Future<List<SymbolInfo>> search(String query, {String? category}) async {
    final q = query.trim().toLowerCase();
    int rank(SymbolInfo s) {
      final id = s.id.toLowerCase();
      if (id == q) return 0;
      if (id.startsWith(q)) return 1;
      if (id.contains(q)) return 2;
      return '${s.name}\n${s.description}'.toLowerCase().contains(q) ? 3 : 4;
    }

    final found = List.generate(4, (_) => <SymbolInfo>[]);
    for (final s in symbols) {
      if (category != null && s.category != category) continue;
      final r = q.isEmpty ? 0 : rank(s);
      if (r < 4) found[r].add(s);
    }
    return [for (final part in found) ...part];
  }

  @override
  Future<List<SymbolInfo>> lookup(List<String> ids) async {
    final byId = {for (final s in symbols) s.id: s};
    return [
      for (final id in ids)
        if (byId[id] case final s?) s
    ];
  }
}
