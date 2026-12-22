import 'bar.dart';
import 'json.dart';
import 'timeframe.dart';

/// One instrument of a [SymbolSource].
final class SymbolInfo {
  /// [name] is what the user sees; default: [id]. Throws [ArgumentError] for
  /// an empty id or a precision outside 0 to 12.
  SymbolInfo({
    required this.id,
    String? name,
    this.description = '',
    this.category = '',
    this.precision = 2,
  }) : name = name ?? id {
    if (id.isEmpty) throw ArgumentError.value(id, 'id', 'must not be empty');
    if (this.name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    if (precision < 0 || precision > 12) {
      throw ArgumentError.value(precision, 'precision', 'must be 0..12');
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
          precision: readOptInt(json, 'precision') ?? 2);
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

  /// Decimals of its prices.
  final int precision;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'category': category,
        'precision': precision,
      };

  @override
  bool operator ==(Object other) =>
      other is SymbolInfo &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      other.category == category &&
      other.precision == precision;

  @override
  int get hashCode => Object.hash(id, name, description, category, precision);

  @override
  String toString() => 'SymbolInfo($id)';
}

/// The latest price of a symbol, for lists.
final class SymbolQuote {
  const SymbolQuote(
      {required this.price, this.previousClose, this.bid, this.ask});

  final double price;

  /// What [change] is measured from. Null: no change is shown.
  final double? previousClose;
  final double? bid;
  final double? ask;

  double? get change => switch (previousClose) {
        final before? => price - before,
        null => null,
      };

  double? get changePercent => switch (previousClose) {
        null || 0 => null,
        final before => (price - before) / before.abs() * 100,
      };

  @override
  bool operator ==(Object other) =>
      other is SymbolQuote &&
      other.price == price &&
      other.previousClose == previousClose &&
      other.bid == bid &&
      other.ask == ask;

  @override
  int get hashCode => Object.hash(price, previousClose, bid, ask);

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
