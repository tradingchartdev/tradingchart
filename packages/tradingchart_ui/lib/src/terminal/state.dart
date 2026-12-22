import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../prefs.dart';

/// What the user set up in a terminal, except the drawings. Immutable.
final class TerminalState {
  TerminalState({
    this.watchlists = const [Watchlist('Watchlist')],
    int openList = 0,
    this.symbol,
    this.timeframe,
    this.recent = const [],
    List<Timeframe>? favoriteTimeframes,
    this.customTimeframes = const [],
    this.folded = const {},
    this.prefs = const ChartUiPrefs(),
    this.template,
  })  : assert(watchlists.isNotEmpty),
        openList = openList.clamp(0, watchlists.length - 1),
        favoriteTimeframes = favoriteTimeframes ??
            [
              Timeframe.minutes(1),
              Timeframe.minutes(15),
              Timeframe.minutes(60),
              Timeframe(BarUnit.day, 1),
            ];

  /// Missing keys take the defaults. Throws [FormatException] for another
  /// version and for wrong types.
  factory TerminalState.fromJson(Object? json) {
    if (json is! Map<String, Object?> || json['version'] != version) {
      throw const FormatException('not version $version of a terminal state');
    }
    T? read<T>(String key) =>
        json[key] == null ? null : readField<T>(json, key);
    List<String>? texts(String key) => read<List<Object?>>(key)
        ?.map((e) => e is String ? e : throw FormatException('"$key": $e'))
        .toList();
    final lists = [
      for (final e in read<List<Object?>>('watchlists') ?? const [])
        Watchlist.fromJson(e)
    ];
    final timeframe = read<String>('timeframe');
    return TerminalState(
      watchlists: lists.isEmpty ? const [Watchlist('Watchlist')] : lists,
      openList: readOptInt(json, 'openList') ?? 0,
      symbol: read<String>('symbol'),
      timeframe: timeframe == null ? null : Timeframe.parse(timeframe),
      recent: texts('recent') ?? const [],
      favoriteTimeframes:
          texts('favoriteTimeframes')?.map(Timeframe.parse).toList(),
      customTimeframes:
          texts('customTimeframes')?.map(Timeframe.parse).toList() ?? const [],
      folded: {...?texts('folded')},
      prefs: json['prefs'] == null
          ? const ChartUiPrefs()
          : ChartUiPrefs.fromJson(json['prefs']),
      template: read<Map<String, Object?>>('template'),
    );
  }

  static const version = 1;
  static const maxRecent = 20;

  /// At least one.
  final List<Watchlist> watchlists;

  /// Index in [watchlists].
  final int openList;
  Watchlist get list => watchlists[openList];

  /// Id of the open symbol.
  final String? symbol;
  final Timeframe? timeframe;

  /// Ids of symbols opened before, newest first.
  final List<String> recent;
  final List<Timeframe> favoriteTimeframes;
  final List<Timeframe> customTimeframes;

  /// Names of folded sections.
  final Set<String> folded;
  final ChartUiPrefs prefs;

  /// The chart's look and indicators, as [ChartTemplate] JSON.
  final Map<String, Object?>? template;

  TerminalState copyWith({
    List<Watchlist>? watchlists,
    int? openList,
    String? symbol,
    Timeframe? timeframe,
    List<String>? recent,
    List<Timeframe>? favoriteTimeframes,
    List<Timeframe>? customTimeframes,
    Set<String>? folded,
    ChartUiPrefs? prefs,
    Map<String, Object?>? template,
  }) =>
      TerminalState(
        watchlists: watchlists ?? this.watchlists,
        openList: openList ?? this.openList,
        symbol: symbol ?? this.symbol,
        timeframe: timeframe ?? this.timeframe,
        recent: recent ?? this.recent,
        favoriteTimeframes: favoriteTimeframes ?? this.favoriteTimeframes,
        customTimeframes: customTimeframes ?? this.customTimeframes,
        folded: folded ?? this.folded,
        prefs: prefs ?? this.prefs,
        template: template ?? this.template,
      );

  /// With [id] as the open symbol.
  TerminalState opened(String id) => copyWith(
      symbol: id,
      recent: [id, ...recent.where((r) => r != id)].take(maxRecent).toList());

  /// With [list] in place of the open one.
  TerminalState withList(Watchlist list) => copyWith(watchlists: [
        for (final (i, l) in watchlists.indexed) i == openList ? list : l
      ]);

  Map<String, Object?> toJson() => {
        'version': version,
        'watchlists': watchlists,
        'openList': openList,
        'symbol': symbol,
        'timeframe': timeframe?.text,
        'recent': recent,
        'favoriteTimeframes': [for (final t in favoriteTimeframes) t.text],
        'customTimeframes': [for (final t in customTimeframes) t.text],
        'folded': folded.toList(),
        'prefs': prefs,
        'template': template,
      };
}
