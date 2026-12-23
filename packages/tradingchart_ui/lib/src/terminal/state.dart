import 'dart:convert';

import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../prefs.dart';
import '../time_zones.dart';
import 'layout.dart';
import 'replay.dart';
import 'watch_view.dart';

/// What one chart of a terminal shows. Immutable.
final class ChartSetup {
  const ChartSetup(
      {this.symbol,
      this.timeframe,
      this.template,
      this.compare = const Comparison()});

  /// Throws [FormatException] for wrong types. What is broken in [compare] is
  /// left out, and [onError] hears of it.
  factory ChartSetup.fromJson(Object? json,
      {void Function(Object error, StackTrace stack)? onError}) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('chart must be a JSON object');
    }
    T? read<T>(String key) =>
        json[key] == null ? null : readField<T>(json, key);
    final timeframe = read<String>('timeframe');
    var compare = const Comparison();
    try {
      if (json['compare'] case final saved?) {
        compare = Comparison.fromJson(saved, onError: onError);
      }
    } on FormatException catch (e, s) {
      onError?.call(e, s);
    }
    return ChartSetup(
        compare: compare,
        symbol: read<String>('symbol'),
        timeframe: timeframe == null ? null : Timeframe.parse(timeframe),
        template: read<Map<String, Object?>>('template'));
  }

  /// Id of the open symbol.
  final String? symbol;
  final Timeframe? timeframe;

  /// The chart's look and indicators, as [ChartTemplate] JSON.
  final Map<String, Object?>? template;

  /// The symbols compared with this one.
  final Comparison compare;

  ChartSetup copyWith(
          {String? symbol,
          Timeframe? timeframe,
          Map<String, Object?>? template,
          Comparison? compare}) =>
      ChartSetup(
          symbol: symbol ?? this.symbol,
          timeframe: timeframe ?? this.timeframe,
          template: template ?? this.template,
          compare: compare ?? this.compare);

  Map<String, Object?> toJson() => {
        'symbol': symbol,
        'timeframe': timeframe?.text,
        'template': template,
        if (compare.series.isNotEmpty) 'compare': compare.toJson(),
      };
}

/// What the charts of a layout have in common. Immutable.
final class SyncSwitches {
  const SyncSwitches(
      {this.symbol = false,
      this.interval = false,
      this.crosshair = true,
      this.time = false,
      this.range = false});

  /// Missing keys take the defaults. Throws [FormatException] for wrong types.
  factory SyncSwitches.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('sync must be a JSON object');
    }
    const d = SyncSwitches();
    bool read(String key, bool missing) =>
        json[key] == null ? missing : readField<bool>(json, key);
    return SyncSwitches(
        symbol: read('symbol', d.symbol),
        interval: read('interval', d.interval),
        crosshair: read('crosshair', d.crosshair),
        time: read('time', d.time),
        range: read('range', d.range));
  }

  final bool symbol;
  final bool interval;

  /// The moment under the pointer is marked in all charts.
  final bool crosshair;

  /// All charts end at the same time.
  final bool time;

  /// All charts start and end at the same time.
  final bool range;

  SyncSwitches copyWith(
          {bool? symbol,
          bool? interval,
          bool? crosshair,
          bool? time,
          bool? range}) =>
      SyncSwitches(
          symbol: symbol ?? this.symbol,
          interval: interval ?? this.interval,
          crosshair: crosshair ?? this.crosshair,
          time: time ?? this.time,
          range: range ?? this.range);

  Map<String, Object?> toJson() => {
        'symbol': symbol,
        'interval': interval,
        'crosshair': crosshair,
        'time': time,
        'range': range,
      };
}

/// A named layout that is not open. Immutable.
final class SavedLayout {
  const SavedLayout(
      {required this.id, required this.name, this.setup = const {}});

  /// Throws [FormatException] for wrong types.
  factory SavedLayout.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('layout must be a JSON object');
    }
    return SavedLayout(
        id: readField<String>(json, 'id'),
        name: readField<String>(json, 'name'),
        setup: readField<Map<String, Object?>>(json, 'setup'));
  }

  /// Part of the keys of its drawings; never used again.
  final String id;
  final String name;

  /// Its part of a [TerminalState]'s JSON. It is read when it opens.
  final Map<String, Object?> setup;

  /// The chart that was active; null when it cannot be read.
  ChartSetup? get chart {
    try {
      final all = readField<List<Object?>>(setup, 'charts');
      return ChartSetup.fromJson(all[readOptInt(setup, 'active') ?? 0]);
    } on FormatException {
      return null;
    } on RangeError {
      return null;
    }
  }

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'setup': setup};
}

/// What the user set up in a terminal, except the drawings. Immutable.
final class TerminalState {
  TerminalState({
    this.watchlists = const [Watchlist('Watchlist')],
    int openList = 0,
    List<ChartSetup> charts = const [ChartSetup()],
    ChartLayout? layout,
    int active = 0,
    this.maximized = false,
    this.sync = const SyncSwitches(),
    this.recent = const [],
    List<Timeframe>? favoriteTimeframes,
    this.customTimeframes = const [],
    this.prefs = const ChartUiPrefs(),
    this.replaySpeed = 1000,
    this.otherLook,
    this.dark,
    this.timeZone = 'Default',
    this.watchlistView = const WatchlistView(),
    this.flags = const {},
    this.layoutId = '',
    this.layoutName = 'My chart',
    this.layouts = const [],
    this.lastLayout = 0,
    this.drawn = const {},
    this.drawerHeight,
  })  : assert(watchlists.isNotEmpty),
        layout = layout ?? ChartLayout.single,
        active = active < 0 || active >= (layout?.count ?? 1) ? 0 : active,
        charts = _filled(charts, layout?.count ?? 1, active),
        openList = openList.clamp(0, watchlists.length - 1),
        favoriteTimeframes = favoriteTimeframes ??
            [
              Timeframe.minutes(1),
              Timeframe.minutes(15),
              Timeframe.minutes(60),
              Timeframe(BarUnit.day, 1),
            ];

  /// Missing keys take the defaults. Throws [FormatException] for another
  /// version and for wrong types. What is broken of compared symbols, looks,
  /// time zone and replay speed is left out, and [onError] hears of it.
  factory TerminalState.fromJson(Object? json,
      {void Function(Object error, StackTrace stack)? onError}) {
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
    final charts = [
      if (read<List<Object?>>('charts') case final all?)
        for (final c in all.take(ChartLayout.maxCharts))
          ChartSetup.fromJson(c, onError: onError)
      else
        ChartSetup.fromJson(json, onError: onError) // version 0.4: one chart
    ];
    var layout = ChartLayout.single;
    try {
      if (json['layout'] case final saved?) {
        layout = ChartLayout.fromJson(saved);
      }
    } on FormatException {
      // Such as one of a later version: the charts are kept.
    }

    /// A broken value costs only itself.
    T? own<T extends Object>(String key, [List<T>? allowed]) {
      try {
        final v = read<T>(key);
        return v == null || (allowed?.contains(v) ?? true)
            ? v
            : throw FormatException('"$key": $v');
      } on FormatException catch (e, s) {
        onError?.call(e, s);
        return null;
      }
    }

    ChartTheme? otherLook;
    try {
      if (read<Map<String, Object?>>('otherLook') case final look?) {
        otherLook = ChartTheme.fromJson(look);
      }
    } on FormatException catch (e, s) {
      onError?.call(e, s);
    }

    /// As [own], for objects.
    T? part<T>(String key, T Function(Object json) read) {
      try {
        final v = json[key];
        return v == null ? null : read(v);
      } on FormatException catch (e, s) {
        onError?.call(e, s);
        return null;
      }
    }

    SavedLayout? saved(Object? json) {
      try {
        return SavedLayout.fromJson(json);
      } on FormatException catch (e, s) {
        onError?.call(e, s);
        return null;
      }
    }

    return TerminalState(
      watchlistView: part('watchlistView', WatchlistView.fromJson) ??
          const WatchlistView(),
      flags: part(
              'flags',
              (json) => switch (json) {
                    final Map<String, Object?> all => {
                        for (final id in all.keys) id: readInt(all, id)
                      },
                    _ => throw const FormatException('flags must be an object'),
                  }) ??
          const {},
      layoutId: own('layoutId') ?? '',
      layoutName: own('layoutName') ?? 'My chart',
      layouts: [
        for (final e in own<List<Object?>>('layouts') ?? const [])
          if (saved(e) case final l?) l
      ],
      lastLayout: own('lastLayout') ?? 0,
      drawn: {
        for (final id in own<List<Object?>>('drawn') ?? const [])
          if (id is String) id
      },
      drawerHeight: own<num>('drawerHeight')?.toDouble(),
      replaySpeed: own('replaySpeed', Replay.speeds) ?? 1000,
      otherLook: otherLook,
      dark: own('dark'),
      timeZone: own('timeZone', chartTimeZones) ?? 'Default',
      watchlists: lists.isEmpty ? const [Watchlist('Watchlist')] : lists,
      openList: readOptInt(json, 'openList') ?? 0,
      charts: charts,
      layout: layout,
      active: readOptInt(json, 'active') ?? 0,
      maximized: read<bool>('maximized') ?? false,
      sync: json['sync'] == null
          ? const SyncSwitches()
          : SyncSwitches.fromJson(json['sync']),
      recent: texts('recent') ?? const [],
      favoriteTimeframes:
          texts('favoriteTimeframes')?.map(Timeframe.parse).toList(),
      customTimeframes:
          texts('customTimeframes')?.map(Timeframe.parse).toList() ?? const [],
      prefs: json['prefs'] == null
          ? const ChartUiPrefs()
          : ChartUiPrefs.fromJson(json['prefs']),
    );
  }

  /// At least one chart for every place: copies of the active one.
  static List<ChartSetup> _filled(
      List<ChartSetup> charts, int places, int active) {
    if (charts.length >= places && charts.isNotEmpty) return charts;
    final copy = active >= 0 && active < charts.length
        ? charts[active]
        : charts.firstOrNull ?? const ChartSetup();
    return [
      ...charts,
      for (var i = charts.length; i < places; i++) copy,
    ];
  }

  static const version = 1;
  static const maxRecent = 20;

  /// At least one.
  final List<Watchlist> watchlists;

  /// Index in [watchlists].
  final int openList;
  Watchlist get list => watchlists[openList];

  /// One for every place of the [layout], in its order. More of them are
  /// kept for a bigger layout.
  final List<ChartSetup> charts;
  final ChartLayout layout;

  /// Index in [charts] of the one the screen's buttons are about.
  final int active;

  /// The active chart fills the screen.
  final bool maximized;
  final SyncSwitches sync;

  /// The active chart, and what it shows.
  ChartSetup get chart => charts[active];
  String? get symbol => chart.symbol;
  Timeframe? get timeframe => chart.timeframe;
  Map<String, Object?>? get template => chart.template;

  /// Ids of symbols opened before, newest first.
  final List<String> recent;
  final List<Timeframe> favoriteTimeframes;
  final List<Timeframe> customTimeframes;

  final ChartUiPrefs prefs;

  /// Milliseconds for one bar of a replay, one of a fixed list.
  final int replaySpeed;

  /// The look that is not on, light or dark. That of the charts is in their
  /// templates. Null: the default.
  final ChartTheme? otherLook;

  /// Which of the two is on. Null: told from the background.
  final bool? dark;

  /// One of [chartTimeZones].
  final String timeZone;

  /// How the watchlists look.
  final WatchlistView watchlistView;

  /// ARGB colours the user gave to symbols, by id; the same in all lists.
  final Map<String, int> flags;

  /// The open layout: [charts], [layout], [active], [maximized], [sync] and
  /// [otherLook] are its own. Its id is empty for the first one.
  final String layoutId;
  final String layoutName;

  /// The others, last used first.
  // ponytail: all in one text that is written with every change; a key for
  // each when users keep hundreds.
  final List<SavedLayout> layouts;

  /// The highest number that was the id of a layout.
  final int lastLayout;

  /// Ids of symbols with drawings, in any layout.
  final Set<String> drawn;

  /// Of the app's own part under the watchlist, once the user dragged it.
  final double? drawerHeight;

  TerminalState copyWith({
    List<Watchlist>? watchlists,
    int? openList,
    List<ChartSetup>? charts,
    ChartLayout? layout,
    int? active,
    bool? maximized,
    SyncSwitches? sync,
    List<String>? recent,
    List<Timeframe>? favoriteTimeframes,
    List<Timeframe>? customTimeframes,
    ChartUiPrefs? prefs,
    int? replaySpeed,
    ChartTheme? otherLook,
    bool? dark,
    String? timeZone,
    WatchlistView? watchlistView,
    Map<String, int>? flags,
    String? layoutId,
    String? layoutName,
    List<SavedLayout>? layouts,
    int? lastLayout,
    Set<String>? drawn,
    double? drawerHeight,
  }) =>
      TerminalState(
        watchlists: watchlists ?? this.watchlists,
        openList: openList ?? this.openList,
        charts: charts ?? this.charts,
        layout: layout ?? this.layout,
        active: active ?? this.active,
        maximized: maximized ?? this.maximized,
        sync: sync ?? this.sync,
        recent: recent ?? this.recent,
        favoriteTimeframes: favoriteTimeframes ?? this.favoriteTimeframes,
        customTimeframes: customTimeframes ?? this.customTimeframes,
        prefs: prefs ?? this.prefs,
        replaySpeed: replaySpeed ?? this.replaySpeed,
        otherLook: otherLook ?? this.otherLook,
        dark: dark ?? this.dark,
        timeZone: timeZone ?? this.timeZone,
        watchlistView: watchlistView ?? this.watchlistView,
        flags: flags ?? this.flags,
        layoutId: layoutId ?? this.layoutId,
        layoutName: layoutName ?? this.layoutName,
        layouts: layouts ?? this.layouts,
        lastLayout: lastLayout ?? this.lastLayout,
        drawn: drawn ?? this.drawn,
        drawerHeight: drawerHeight ?? this.drawerHeight,
      );

  /// With [id] as the open symbol of [charts] (indexes). Default: of the
  /// active one.
  TerminalState opened(String id, {Set<int>? charts}) => copyWith(
          charts: [
            for (final (i, c) in this.charts.indexed)
              (charts?.contains(i) ?? i == active) ? c.copyWith(symbol: id) : c
          ],
          recent:
              [id, ...recent.where((r) => r != id)].take(maxRecent).toList());

  /// With symbol [id] flagged in [color]; null: not any more.
  TerminalState flagged(String id, int? color) => copyWith(flags: {
        for (final MapEntry(:key, :value) in flags.entries)
          if (key != id) key: value,
        if (color != null) id: color,
      });

  /// With [setup] in place of chart [i].
  TerminalState withChart(int i, ChartSetup setup) => copyWith(
      charts: [for (final (k, c) in charts.indexed) k == i ? setup : c]);

  /// With another layout. New charts are copies of the active one; those that
  /// have no place any more are kept.
  TerminalState withLayout(ChartLayout layout) => copyWith(
      charts: _filled(charts, layout.count, active),
      layout: layout,
      active: active < layout.count ? active : 0,
      maximized: false);

  /// With [list] in place of the open one.
  TerminalState withList(Watchlist list) => copyWith(watchlists: [
        for (final (i, l) in watchlists.indexed) i == openList ? list : l
      ]);

  static const _ofLayout = [
    'charts', 'layout', 'active', 'maximized', 'sync', 'otherLook', //
  ];

  Map<String, Object?> _json() =>
      jsonDecode(jsonEncode(this)) as Map<String, Object?>;

  /// The open layout, to keep while another one is. [dark]: the look it has.
  SavedLayout saved({required bool dark}) {
    final json = _json();
    return SavedLayout(id: layoutId, name: layoutName, setup: {
      for (final key in _ofLayout)
        if (json[key] case final v?) key: v,
      'dark': dark,
    });
  }

  /// With [next] as the open layout and [keep] among the others. What is
  /// broken goes as in [TerminalState.fromJson].
  TerminalState opening(SavedLayout next,
          {SavedLayout? keep,
          void Function(Object error, StackTrace stack)? onError}) =>
      TerminalState.fromJson({
        for (final MapEntry(:key, :value) in _json().entries)
          if (!_ofLayout.contains(key)) key: value,
        for (final key in _ofLayout)
          if (next.setup[key] case final v?) key: v,
      }, onError: onError)
          .copyWith(layoutId: next.id, layoutName: next.name, layouts: [
        if (keep != null) keep,
        for (final l in layouts)
          if (l.id != next.id && l.id != keep?.id) l
      ]);

  Map<String, Object?> toJson() => {
        'version': version,
        'watchlists': watchlists,
        'openList': openList,
        'charts': charts,
        'layout': layout,
        'active': active,
        'maximized': maximized,
        'sync': sync,
        'recent': recent,
        'favoriteTimeframes': [for (final t in favoriteTimeframes) t.text],
        'customTimeframes': [for (final t in customTimeframes) t.text],
        'prefs': prefs,
        if (replaySpeed != 1000) 'replaySpeed': replaySpeed,
        if (otherLook != null) 'otherLook': otherLook!.toJson(),
        if (dark != null) 'dark': dark,
        if (timeZone != 'Default') 'timeZone': timeZone,
        if (watchlistView != const WatchlistView())
          'watchlistView': watchlistView,
        if (flags.isNotEmpty) 'flags': flags,
        if (layoutId.isNotEmpty) 'layoutId': layoutId,
        if (layoutName != 'My chart') 'layoutName': layoutName,
        if (layouts.isNotEmpty) 'layouts': layouts,
        if (lastLayout != 0) 'lastLayout': lastLayout,
        if (drawn.isNotEmpty) 'drawn': [...drawn],
        if (drawerHeight != null) 'drawerHeight': drawerHeight,
      };
}
