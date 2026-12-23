import 'package:tradingchart_widget/tradingchart_widget.dart';

/// The numbers of a watchlist.
enum WatchColumn { last, change, percent, volume, extended }

/// What puts the symbols of a watchlist under headings.
enum WatchGrouping {
  /// Nothing: one list.
  none,

  /// The user's own sections.
  sections,

  /// [SymbolInfo.category].
  type,

  /// [SymbolInfo.groups] of [WatchlistView.groupKey].
  group,
}

/// How the watchlists look. Immutable.
final class WatchlistView {
  const WatchlistView(
      {this.columns = const {
        WatchColumn.last,
        WatchColumn.change,
        WatchColumn.percent
      },
      this.grouping = WatchGrouping.sections,
      this.groupKey = '',
      this.logo = true,
      this.names = false});

  /// Missing keys take the defaults, unknown columns are left out. Throws
  /// [FormatException] for wrong types.
  factory WatchlistView.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('a watchlist view must be a JSON object');
    }
    const d = WatchlistView();
    T read<T>(String key, T missing) =>
        json[key] == null ? missing : readField<T>(json, key);
    final columns = read<List<Object?>?>('columns', null);
    return WatchlistView(
        columns: columns == null
            ? d.columns
            : {
                for (final c in WatchColumn.values)
                  if (columns.contains(c.name)) c
              },
        grouping: WatchGrouping.values
                .asNameMap()[read('grouping', d.grouping.name)] ??
            d.grouping,
        groupKey: read('groupKey', d.groupKey),
        logo: read('logo', d.logo),
        names: read('names', d.names));
  }

  /// Those that are shown where there is room.
  final Set<WatchColumn> columns;
  final WatchGrouping grouping;

  /// For [WatchGrouping.group], such as "Sector".
  final String groupKey;
  final bool logo;

  /// [SymbolInfo.description] in place of [SymbolInfo.name].
  final bool names;

  WatchlistView copyWith(
          {Set<WatchColumn>? columns,
          WatchGrouping? grouping,
          String? groupKey,
          bool? logo,
          bool? names}) =>
      WatchlistView(
          columns: columns ?? this.columns,
          grouping: grouping ?? this.grouping,
          groupKey: groupKey ?? this.groupKey,
          logo: logo ?? this.logo,
          names: names ?? this.names);

  Map<String, Object?> toJson() => {
        'columns': [for (final c in columns) c.name],
        'grouping': grouping.name,
        if (groupKey.isNotEmpty) 'groupKey': groupKey,
        'logo': logo,
        'names': names,
      };

  @override
  bool operator ==(Object other) =>
      other is WatchlistView &&
      other.columns.length == columns.length &&
      other.columns.containsAll(columns) &&
      other.grouping == grouping &&
      other.groupKey == groupKey &&
      other.logo == logo &&
      other.names == names;

  @override
  int get hashCode => Object.hash(
      Object.hashAllUnordered(columns), grouping, groupKey, logo, names);
}
