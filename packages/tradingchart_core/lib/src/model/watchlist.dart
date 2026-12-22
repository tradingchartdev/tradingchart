import '../json.dart';

/// A line of a [Watchlist].
sealed class WatchEntry {
  const WatchEntry();
}

final class WatchSymbol extends WatchEntry {
  const WatchSymbol(this.id);

  /// The symbol's id in its source.
  final String id;

  @override
  bool operator ==(Object other) => other is WatchSymbol && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'WatchSymbol($id)';
}

/// A heading; it holds the symbols up to the next one.
final class WatchSection extends WatchEntry {
  const WatchSection(this.name, this.color);

  final String name;

  /// ARGB.
  final int color;

  @override
  bool operator ==(Object other) =>
      other is WatchSection && other.name == name && other.color == color;

  @override
  int get hashCode => Object.hash(name, color);

  @override
  String toString() => 'WatchSection($name)';
}

/// A named list of symbols and sections. Immutable; changes give a new one.
final class Watchlist {
  const Watchlist(this.name, [this.entries = const []]);

  /// Throws [FormatException] for wrong types, a symbol that is there twice
  /// and more than [maxEntries].
  factory Watchlist.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('a watchlist must be a JSON object');
    }
    final name = readField<String>(json, 'name');
    final raw = readField<List<Object?>>(json, 'entries');
    final entries = [
      for (final e in raw)
        switch (e) {
          final String id when id.isNotEmpty => WatchSymbol(id),
          final Map<String, Object?> s =>
            WatchSection(readField<String>(s, 'section'), readInt(s, 'color')),
          _ => throw FormatException('not a watchlist entry: $e'),
        }
    ];
    final symbols = entries.whereType<WatchSymbol>();
    if (symbols.toSet().length != symbols.length) {
      throw const FormatException('a symbol is in the watchlist twice');
    }
    if (entries.length > maxEntries) {
      throw const FormatException('more than $maxEntries entries');
    }
    return Watchlist(name, entries);
  }

  static const maxEntries = 1000;

  final String name;
  final List<WatchEntry> entries;

  /// Ids of its symbols.
  Set<String> get ids => {
        for (final e in entries)
          if (e is WatchSymbol) e.id
      };

  Watchlist renamed(String name) => Watchlist(name, entries);

  /// With [e] at index [at], or at the end. A symbol it already has changes
  /// nothing. Throws [ArgumentError] when it is full.
  Watchlist added(WatchEntry e, {int? at}) {
    if (e is WatchSymbol && entries.contains(e)) return this;
    if (entries.length >= maxEntries) {
      throw ArgumentError('a watchlist holds at most $maxEntries entries');
    }
    return Watchlist(name, [...entries]..insert(at ?? entries.length, e));
  }

  Watchlist removedAt(int i) => Watchlist(name, [...entries]..removeAt(i));

  /// Moves entry [from] to index [to], counted without it.
  Watchlist moved(int from, int to) {
    final next = [...entries];
    final e = next.removeAt(from);
    return Watchlist(name, next..insert(to, e));
  }

  Map<String, Object?> toJson() => {
        'name': name,
        'entries': <Object?>[
          for (final e in entries)
            switch (e) {
              WatchSymbol(:final id) => id,
              WatchSection(:final name, :final color) => {
                  'section': name,
                  'color': color
                },
            }
        ],
      };

  @override
  bool operator ==(Object other) =>
      other is Watchlist && other.name == name && _same(other.entries);

  bool _same(List<WatchEntry> o) {
    if (identical(o, entries)) return true;
    if (o.length != entries.length) return false;
    for (var i = 0; i < o.length; i++) {
      if (o[i] != entries[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(name, Object.hashAll(entries));
}
