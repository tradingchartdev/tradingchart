import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../basics.dart';
import '../icons.dart';
import '../panel.dart';
import '../ui_theme.dart';
import '../wheel.dart';
import 'retry.dart';
import 'state.dart';
import 'symbol_search.dart';
import 'watch_menu.dart';
import 'watch_view.dart';

enum _Column {
  flag('Flag', 12),
  symbol('Symbol', 0),
  last('Last', 68),
  change('Change', 68),
  percent('%', 56),
  volume('Volume', 60),
  extended('Ext. %', 56);

  const _Column(this.label, this.width);
  final String label;
  final double width;

  static _Column of(WatchColumn c) => values.byName(c.name);

  /// Those that go first when the list gets narrow.
  static const _spare = [change, extended, volume, percent, last];
}

/// Colours of new sections, one after the other.
const _sectionColors = [
  0xFF2962FF,
  0xFFFF9800,
  0xFF26A69A,
  0xFFE91E63,
  0xFF9C27B0,
  0xFF00BCD4,
];

/// The user's watchlists with live prices. While it is hidden, which it
/// learns from [TickerMode], it asks for no prices.
class WatchlistPanel extends StatefulWidget {
  const WatchlistPanel(
      {super.key,
      required this.source,
      required this.state,
      required this.onChange,
      required this.onOpen,
      required this.onAdd,
      this.onSearch,
      this.logoBuilder,
      required this.onError});

  final SymbolSource source;
  final TerminalState state;

  /// The user changed something: apply it to the newest state.
  final void Function(TerminalState Function(TerminalState now) change)
      onChange;
  final ValueChanged<SymbolInfo> onOpen;

  /// The user wants to add symbols to the open list.
  final VoidCallback onAdd;

  /// A button to find a symbol for the chart, while the bar is at the bottom.
  /// Null: none.
  final VoidCallback? onSearch;
  final LogoBuilder? logoBuilder;
  final void Function(Object error, StackTrace stack) onError;

  @override
  State<WatchlistPanel> createState() => _WatchlistPanelState();
}

class _WatchlistPanelState extends State<WatchlistPanel> {
  /// Null: the source does not know it.
  final _known = <String, SymbolInfo?>{};
  RetryStream<List<SymbolInfo>>? _lookup;
  Set<String> _asked = const {};

  final _quotes = <String, ValueNotifier<SymbolQuote?>>{};
  RetryStream<Map<String, SymbolQuote>>? _stream;
  Set<String> _streamed = const {};

  _Column? _sort;
  bool _down = false;
  Timer? _sortTimer;
  bool _resort = false;

  /// The open list as it is grouped.
  List<WatchEntry> _entries = const [];

  /// Folded groups that are not the user's own sections.
  final _folded = <String>{};

  final _scroll = ScrollController();
  final _focus = FocusNode(debugLabel: 'watchlist');

  /// Index of the row the arrow keys are at.
  int _marked = 0;

  /// The rows as they are on the screen; newer prices may sort otherwise.
  List<WatchEntry> _rows = const [];

  // Where the last press went down, and how far it moved since.
  Offset _pressedAt = Offset.zero;
  double _pressMoved = 0;
  bool _syncing = false;

  TerminalState get _state => widget.state;
  WatchlistView get _view => _state.watchlistView;
  bool get _ownSections => _view.grouping == WatchGrouping.sections;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _group();
    _syncSoon();
  }

  @override
  void didUpdateWidget(WatchlistPanel old) {
    super.didUpdateWidget(old);
    if (old.source != widget.source) {
      _lookup?.close();
      _stream?.close();
      _asked = _streamed = const {};
      _known.clear();
      _quotes.clear();
    }
    if (old.state.openList != _state.openList) {
      _marked = 0;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
    if (_sort case final sort?
        when sort.index > _Column.symbol.index &&
            !_view.columns.map(_Column.of).contains(sort)) {
      _sort = null;
    }
    _group();
    _syncSoon();
  }

  @override
  void dispose() {
    _lookup?.close();
    _stream?.close();
    _sortTimer?.cancel();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  // Sources.

  /// Not while building: a source may answer or fail at once.
  void _syncSoon() {
    if (_syncing) return;
    _syncing = true;
    scheduleMicrotask(() {
      _syncing = false;
      if (mounted) _sync();
    });
  }

  /// Asks for what the shown rows need and are not getting yet.
  void _sync() {
    // valuesOf needs Flutter 3.35; we support 3.29.
    // ignore: deprecated_member_use
    final shown = TickerMode.of(context);
    final missing = {
      if (shown)
        for (final id in _state.list.ids)
          if (!_known.containsKey(id)) id
    };
    if (!setEquals(missing, _asked)) {
      _lookup?.close();
      _asked = missing;
      if (missing.isNotEmpty) {
        _lookup = RetryStream(
            () => Stream.fromFuture(widget.source.lookup([...missing])),
            onData: (found) => _found(missing, found),
            onError: widget.onError);
      }
    }
    final wanted = {
      if (shown)
        for (final i in _shown())
          if (_entries[i] case WatchSymbol(:final id) when _known[id] != null)
            id
    };
    if (setEquals(wanted, _streamed)) return;
    _stream?.close();
    _streamed = wanted;
    if (wanted.isEmpty) return;
    _stream = RetryStream(() => widget.source.quotes(wanted),
        onData: _quoted, onError: widget.onError);
  }

  void _found(Set<String> asked, List<SymbolInfo> found) {
    _lookup?.close();
    _asked = const {};
    setState(() {
      for (final id in asked) {
        _known[id] = null;
      }
      for (final s in found) {
        _known[s.id] = s;
      }
      _group();
    });
    _sync();
  }

  ValueNotifier<SymbolQuote?> _quote(String id) =>
      _quotes.putIfAbsent(id, () => ValueNotifier(null));

  void _quoted(Map<String, SymbolQuote> quotes) {
    for (final MapEntry(key: id, value: q) in quotes.entries) {
      if (_streamed.contains(id)) _quote(id).value = q;
    }
    if (_sort == null || _sort!.index <= _Column.symbol.index) return;
    _sortTimer?.isActive ?? false ? _resort = true : _sortNow();
  }

  void _sortNow() {
    setState(() => _resort = false);
    _sortTimer = Timer(const Duration(seconds: 1), () {
      if (_resort) _sortNow();
    });
  }

  // Rows.

  void _group() {
    final own = _state.list.entries;
    if (_ownSections) {
      _entries = own;
      return;
    }
    final symbols = own.whereType<WatchSymbol>();
    if (_view.grouping == WatchGrouping.none) {
      _entries = [...symbols];
      return;
    }
    final other = uiTr(context, 'Other');
    final groups = <String, List<WatchSymbol>>{};
    for (final e in symbols) {
      final s = _known[e.id];
      final name = _view.grouping == WatchGrouping.type
          ? s?.category
          : s?.groups[_view.groupKey];
      groups
          .putIfAbsent(name == null || name.isEmpty ? other : name, () => [])
          .add(e);
    }
    final last = groups.remove(other);
    final names = groups.keys.toList()..sort();
    if (last != null) groups[other] = last;
    _entries = [
      for (final (i, name) in [...names, if (last != null) other].indexed) ...[
        WatchSection(name, _sectionColors[i % _sectionColors.length],
            folded: _folded.contains(name)),
        ...groups[name]!,
      ]
    ];
  }

  /// Indices of the entries to show, in their order on the screen.
  List<int> _shown() {
    final shown = <int>[];
    var part = <int>[];
    void close() {
      shown.addAll(_sorted(part));
      part = [];
    }

    var folded = false;
    for (final (i, e) in _entries.indexed) {
      switch (e) {
        case WatchSection():
          close();
          shown.add(i);
          folded = e.folded;
        case WatchSymbol():
          if (!folded) part.add(i);
      }
    }
    close();
    return shown;
  }

  List<int> _sorted(List<int> part) {
    final sort = _sort;
    if (sort == null) return part;
    String id(int i) => (_entries[i] as WatchSymbol).id;
    Comparable<Object>? value(int i) => switch (sort) {
          _Column.flag => switch (_state.flags[id(i)]) {
              final color? => flagColors.indexWhere((f) => f.$2 == color),
              null => null,
            },
          _Column.symbol => (_known[id(i)]?.name ?? id(i)).toLowerCase(),
          _Column.last => _quotes[id(i)]?.value?.price,
          _Column.change => _quotes[id(i)]?.value?.change,
          _Column.percent => _quotes[id(i)]?.value?.changePercent,
          _Column.volume => _quotes[id(i)]?.value?.volume,
          _Column.extended => _quotes[id(i)]?.value?.extendedPercent,
        } as Comparable<Object>?;
    final keyed = [for (final i in part) (i, value(i))];
    keyed.sort((a, b) {
      final (x, y) = (a.$2, b.$2);
      final order = switch ((x, y)) {
        (null, null) => 0,
        (null, _) => 1,
        (_, null) => -1,
        _ => _down ? y!.compareTo(x!) : x!.compareTo(y!),
      };
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
    return [for (final (i, _) in keyed) i];
  }

  void _sortBy(_Column column) => setState(() {
        if (_sort != column) {
          _sort = column;
          _down = false;
        } else if (!_down) {
          _down = true;
        } else {
          _sort = null;
        }
      });

  // Changes.

  void _change(Watchlist Function(Watchlist now) change) =>
      widget.onChange((s) => s.withList(change(s.list)));

  /// [to] counts the row before it is taken out.
  void _move(int from, int to) {
    final shown = _shown();
    final entries = [..._entries];
    final start = shown[from];
    var end = start + 1;
    // A folded section takes its symbols along.
    if (entries[start] case WatchSection(folded: true)) {
      while (end < entries.length && entries[end] is WatchSymbol) {
        end++;
      }
    }
    final target = to < shown.length ? shown[to] : entries.length;
    if (target >= start && target <= end) return;
    final block = entries.sublist(start, end);
    entries
      ..removeRange(start, end)
      ..insertAll(target > start ? target - block.length : target, block);
    _change((l) => Watchlist(l.name, entries));
  }

  /// Puts [by] in the place of [e], or takes it out. Finds it by itself: the
  /// list may have changed while a menu was open.
  void _replace(WatchEntry e, [WatchEntry? by]) =>
      _change((l) => Watchlist(l.name, [
            for (final old in l.entries)
              if (old != e) old else if (by != null) by
          ]));

  void _moveToList(WatchSymbol e, int to) => widget.onChange((s) {
        final from = s.openList, lists = [...s.watchlists];
        if (to >= lists.length || !_hasRoom(lists[to], e)) return s;
        lists[to] = lists[to].added(e);
        final at = lists[from].entries.indexOf(e);
        if (at >= 0) lists[from] = lists[from].removedAt(at);
        return s.copyWith(watchlists: lists);
      });

  static bool _hasRoom(Watchlist l, WatchEntry e) =>
      l.entries.length < Watchlist.maxEntries || l.entries.contains(e);

  void _tap(int row, WatchEntry e) {
    _marked = row;
    _focus.requestFocus();
    _activate(e);
  }

  void _activate(WatchEntry e) {
    switch (e) {
      case WatchSection(:final name) when !_ownSections:
        setState(() {
          if (!_folded.remove(name)) _folded.add(name);
          _group();
        });
        _sync();
      case WatchSection():
        _replace(e, WatchSection(e.name, e.color, folded: !e.folded));
      case WatchSymbol(:final id):
        if (_known[id] case final s?) widget.onOpen(s);
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (!node.hasPrimaryFocus || e is KeyUpEvent) return KeyEventResult.ignored;
    final by = switch (e.logicalKey) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter => 0,
      _ => null,
    };
    if (by == null) return KeyEventResult.ignored;
    if (by == 0) {
      if (e is KeyDownEvent && _marked < _rows.length) {
        _activate(_rows[_marked]);
      }
      return KeyEventResult.handled;
    }
    setState(
        () => _marked = (_marked + by).clamp(0, math.max(0, _rows.length - 1)));
    scrollToRow(_scroll, _marked, _extent(context));
    return KeyEventResult.handled;
  }

  // Menus.

  void _flag(String id, int? color) =>
      widget.onChange((s) => s.flagged(id, color));

  void _flagMenu(BuildContext context, String id) => showUiPanel<void>(context,
      anchor: _pressedAt & Size.zero,
      width: 300,
      builder: (_) => FlagPicker(
          current: _state.flags[id], onPicked: (color) => _flag(id, color)));

  void _viewMenu(BuildContext context) {
    final known = [
      for (final id in _state.list.ids)
        if (_known[id] case final s?) s
    ];
    bool has(double? Function(SymbolQuote q) number) =>
        _state.list.ids.any((id) => switch (_quotes[id]?.value) {
              final q? => number(q) != null,
              null => false,
            });
    showUiPanel<void>(context,
        anchor: uiRectOf(context),
        width: 240,
        builder: (_) => WatchlistViewMenu(
              view: _view,
              groupKeys: [
                if (_view.grouping == WatchGrouping.type ||
                    known.any((s) => s.category.isNotEmpty))
                  '',
                ...{
                  for (final s in known) ...s.groups.keys,
                  if (_view.grouping == WatchGrouping.group) _view.groupKey,
                },
              ],
              columns: [
                for (final c in WatchColumn.values)
                  if (_view.columns.contains(c) ||
                      switch (c) {
                        WatchColumn.volume => has((q) => q.volume),
                        WatchColumn.extended => has((q) => q.extendedPrice),
                        _ => true,
                      })
                    c
              ],
              onView: (v) =>
                  widget.onChange((s) => s.copyWith(watchlistView: v)),
            ));
  }

  void _entryMenu(BuildContext context, WatchEntry e) {
    if (e is WatchSection && !_ownSections) return;
    final items = [
      if (e is WatchSection)
        UiMenuItem('Rename',
            icon: UiIcons.pencil,
            onTap: () => _askSection(
                context,
                'Rename',
                e.name,
                (name) => _replace(
                    e, WatchSection(name, e.color, folded: e.folded)))),
      UiMenuItem('Remove', icon: UiIcons.trash, onTap: () => _replace(e)),
      if (e is WatchSymbol)
        for (final (i, l) in _state.watchlists.indexed)
          if (i != _state.openList)
            UiMenuItem('${uiTr(context, 'Move to')} ${l.name}',
                translated: true,
                onTap: _hasRoom(l, e) ? () => _moveToList(e, i) : null),
    ];
    showUiPanel<void>(context,
        anchor: _pressedAt & Size.zero,
        width: 300,
        builder: (_) => UiMenu(items: items, more: [
              if (e is WatchSymbol)
                FlagPicker(
                    current: _state.flags[e.id],
                    onPicked: (color) => _flag(e.id, color)),
            ]));
  }

  void _listMenu(BuildContext context) {
    final lists = _state.watchlists;
    showUiMenu(context, items: [
      for (final (i, l) in lists.indexed)
        UiMenuItem(l.name,
            translated: true,
            checked: i == _state.openList,
            onTap: () => widget.onChange((s) => s.copyWith(openList: i))),
      UiMenuItem('New list',
          icon: UiIcons.plus,
          onTap: () => _askName(
              context,
              'New list',
              '',
              (name) => widget.onChange((s) => s.copyWith(
                  watchlists: [...s.watchlists, Watchlist(name)],
                  openList: s.watchlists.length)))),
      UiMenuItem('Rename list',
          icon: UiIcons.pencil,
          onTap: () => _askName(context, 'Rename list', _state.list.name,
              (name) => _change((l) => l.renamed(name)))),
      UiMenuItem('Delete list',
          icon: UiIcons.trash,
          onTap: lists.length == 1 ? null : () => _askDelete(context)),
      UiMenuItem('Add section',
          icon: UiIcons.list,
          onTap: !_ownSections || _entries.length >= Watchlist.maxEntries
              ? null
              : () => _askSection(context, 'Add section', '', _addSection)),
    ]);
  }

  void _addSection(String name) {
    _change((l) {
      final n = l.entries.whereType<WatchSection>().length;
      return l
          .added(WatchSection(name, _sectionColors[n % _sectionColors.length]));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _askDelete(BuildContext context) {
    final at = _state.openList;
    void delete() => widget.onChange((s) => s.watchlists.length == 1
        ? s
        : s.copyWith(
            watchlists: [...s.watchlists]..removeAt(at),
            openList: math.max(0, at - 1)));

    if (_state.list.entries.isEmpty) return delete();
    showUiPanel<void>(context,
        builder: (context) => UiPanelBody(
              title: 'Delete list',
              actions: [
                UiButton(
                    label: 'Cancel',
                    showLabel: true,
                    onTap: () => Navigator.pop(context)),
                UiButton(
                    label: 'Delete',
                    showLabel: true,
                    primary: true,
                    onTap: () {
                      Navigator.pop(context);
                      delete();
                    }),
              ],
              child: Text(_state.list.name),
            ));
  }

  void _askSection(BuildContext context, String title, String initial,
          ValueChanged<String> onDone) =>
      _askName(context, title, initial, onDone, taken: {
        for (final s in _entries.whereType<WatchSection>())
          if (s.name != initial) s.name
      });

  void _askName(BuildContext context, String title, String initial,
          ValueChanged<String> onDone, {Set<String> taken = const {}}) =>
      showUiPanel<void>(context,
          builder: (_) => _NamePanel(
              title: title, initial: initial, taken: taken, onDone: onDone));

  // Layout.

  static double _extent(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(uiIsPhone(context) ? 44 : 32);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // Numbers grow with the letters, but leave room for the name. They
        // are scaled down a little; then columns go.
        final columns = {
          for (final c in WatchColumn.values)
            if (_view.columns.contains(c)) _Column.of(c)
        };
        final inner = math.max(0.0, box.maxWidth - 24);
        // 70 is enough for a name such as EURUSD.
        final room = math.min(inner * 0.65, inner - 70 - (_view.logo ? 26 : 0));
        double all() => columns.fold(0, (sum, c) => sum + c.width);
        for (final c in _Column._spare) {
          if (all() * 0.93 > room) columns.remove(c);
        }
        final scale = columns.isEmpty
            ? 1.0
            : math.min(MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.3),
                room / all());
        final numbers = {for (final c in columns) c: c.width * scale};
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context),
              if (_entries.isEmpty)
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(children: [
                      Text(uiTr(context, 'No symbols yet'),
                          style: TextStyle(color: UiColors.of(context).faint)),
                      const SizedBox(height: 12),
                      UiButton(
                          label: 'Add symbol',
                          showLabel: true,
                          primary: true,
                          onTap: widget.onAdd),
                    ]),
                  ),
                )
              else ...[
                _titles(context, numbers),
                Expanded(child: _list(context, numbers)),
              ],
            ]);
      });

  Widget _header(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 4, 6, 0),
        child: Row(children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Builder(
                builder: (context) => UiButton(
                  label: 'Watchlists',
                  onTap: () => _listMenu(context),
                  child: Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: Text(_state.list.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 6),
                        UiIcon(UiIcons.down,
                            size: 14, color: UiColors.of(context).text),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Elsewhere the symbol in the bar searches.
          if (widget.onSearch case final f? when AtBottom.of(context))
            UiButton(label: 'Symbol search', icon: UiIcons.search, onTap: f),
          UiButton(
              label: 'Add symbol', icon: UiIcons.plus, onTap: widget.onAdd),
          Builder(
              builder: (context) => UiButton(
                  label: 'Watchlist settings',
                  icon: UiIcons.more,
                  onTap: () => _viewMenu(context))),
        ]),
      );

  Widget _titles(BuildContext context, Map<_Column, double> numbers) {
    final c = UiColors.of(context);
    Widget title(_Column column) {
      final on = _sort == column;
      final text = uiTr(context, column.label);
      return Semantics(
        button: true,
        selected: on,
        label: text,
        onTap: () => _sortBy(column),
        excludeSemantics: true,
        child: UiPressable(
          onTap: () => _sortBy(column),
          builder: (_, active) => Container(
            height: uiIsPhone(context) ? 36 : 24,
            padding: EdgeInsets.only(left: column == _Column.symbol ? 0 : 4),
            alignment: column == _Column.symbol
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(text,
                    style: TextStyle(
                        fontSize: 12, color: on || active ? c.text : c.faint)),
                if (on)
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: UiIcon(_down ? UiIcons.down : UiIcons.up,
                        size: 11, color: c.text),
                  ),
              ]),
            ),
          ),
        ),
      );
    }

    return Stack(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          Expanded(child: title(_Column.symbol)),
          for (final MapEntry(key: column, value: width) in numbers.entries)
            SizedBox(width: width, child: title(column)),
        ]),
      ),
      if (_state.list.ids.any(_state.flags.containsKey))
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: _Column.flag.width,
          child: Semantics(
            button: true,
            selected: _sort == _Column.flag,
            label: uiTr(context, 'Sort by flag'),
            onTap: () => _sortBy(_Column.flag),
            excludeSemantics: true,
            child: UiPressable(
              onTap: () => _sortBy(_Column.flag),
              builder: (_, active) => Align(
                  alignment: Alignment.centerLeft,
                  child: FlagMark(
                      _sort == _Column.flag || active ? c.text : c.faint)),
            ),
          ),
        ),
    ]);
  }

  Widget _list(BuildContext context, Map<_Column, double> numbers) {
    final rows = _rows = [for (final i in _shown()) _entries[i]];
    final themed = UiTheme.carrier(context);
    final panel = UiColors.of(context).panel;
    final marked = math.min(_marked, rows.length - 1);
    return Focus(
      focusNode: _focus,
      onKeyEvent: _key,
      child: Listener(
        onPointerDown: (e) {
          _pressedAt = e.position;
          _pressMoved = 0;
        },
        onPointerMove: (e) => _pressMoved =
            math.max(_pressMoved, (e.position - _pressedAt).distance),
        // One stop for the Tab key, not one for each row.
        child: ExcludeFocus(
          child: ReorderableList(
            controller: _scroll,
            padding: EdgeInsets.zero,
            itemExtent: _extent(context),
            itemCount: rows.length,
            // onReorderItem needs Flutter 3.41; we support 3.29.
            // ignore: deprecated_member_use
            onReorder: _move,
            onReorderEnd: (_) {
              if (_pressMoved < kTouchSlop) _heldMenu(context);
            },
            proxyDecorator: (child, _, __) =>
                themed(ColoredBox(color: panel, child: child)),
            itemBuilder: (_, i) {
              final e = rows[i];
              return _DragRow(
                key: ValueKey(switch (e) {
                  WatchSymbol(:final id) => 'watch $id',
                  WatchSection(:final name) => 'section $name',
                }),
                index: i,
                enabled: _sort == null && _ownSections,
                onHeld: (touch) => _held = touch ? e : null,
                child: _row(context, e, i, numbers,
                    marked: _focus.hasPrimaryFocus && i == marked),
              );
            },
          ),
        ),
      ),
    );
  }

  /// The entry of the last press, if it was by touch.
  WatchEntry? _held;

  void _heldMenu(BuildContext context) {
    final e = _held;
    if (e != null && _entries.contains(e)) _entryMenu(context, e);
  }

  Widget _row(
      BuildContext context, WatchEntry e, int i, Map<_Column, double> numbers,
      {required bool marked}) {
    void menu() => _entryMenu(context, e);
    final open = e is WatchSymbol && e.id == _state.symbol;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: open,
        onLongPress: menu,
        child: UiPressable(
          onTap: () => _tap(i, e),
          // Otherwise a long press starts a drag, or opens the menu at its
          // end.
          onLongPress: _sort == null && _ownSections ? null : menu,
          onSecondaryTap: menu,
          builder: (context, active) {
            final c = UiColors.of(context);
            final row = Container(
              decoration: BoxDecoration(
                color: open
                    ? c.accent.withValues(alpha: 0.18)
                    : active || marked
                        ? c.hover
                        : null,
                border: marked ? Border.all(color: c.accent) : null,
              ),
              padding: EdgeInsets.symmetric(horizontal: marked ? 11 : 12),
              child: switch (e) {
                final WatchSection s => _section(context, s),
                WatchSymbol(:final id) => _symbol(context, id, numbers),
              },
            );
            return e is WatchSymbol
                ? _flagged(context, e.id, row, active: active)
                : row;
          },
        ),
      ),
    );
  }

  /// [row] with its flag. With a mouse the place of the flag is a button.
  Widget _flagged(BuildContext context, String id, Widget row,
      {required bool active}) {
    final color = _state.flags[id];
    final mark = Align(
        alignment: Alignment.centerLeft,
        child: color != null
            ? FlagMark(Color(color))
            : active && !uiIsTouch
                ? FlagMark(UiColors.of(context).border)
                : null);
    return Stack(fit: StackFit.passthrough, children: [
      row,
      Positioned(
        left: 0,
        top: 0,
        bottom: 0,
        width: _Column.flag.width,
        child: uiIsTouch
            ? IgnorePointer(child: mark)
            : GestureDetector(
                key: ValueKey('flag $id'),
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: () => _flagMenu(context, id),
                child: mark),
      ),
    ]);
  }

  Widget _section(BuildContext context, WatchSection s) {
    final color = Color(s.color);
    return LayoutBuilder(
        builder: (context, box) => Row(children: [
              UiIcon(s.folded ? UiIcons.right : UiIcons.down,
                  size: 14, color: color),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * 0.7),
                child: Text(s.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12, color: UiColors.of(context).text)),
              ),
              const SizedBox(width: 8),
              Expanded(
                  child: SizedBox(height: 1, child: ColoredBox(color: color))),
            ]));
  }

  Widget _symbol(
      BuildContext context, String id, Map<_Column, double> numbers) {
    final s = _known[id];
    final unknown = s == null && _known.containsKey(id);
    return Opacity(
      opacity: unknown ? 0.4 : 1,
      child: Row(children: [
        if (_view.logo) ...[
          SymbolLogo(s ?? SymbolInfo(id: id),
              builder: s == null ? null : widget.logoBuilder, size: 18),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
              s == null
                  ? id
                  : _view.names && s.description.isNotEmpty
                      ? s.description
                      : s.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w500)),
        ),
        if (s != null)
          _Prices(quote: _quote(id), precision: s.precision, widths: numbers),
      ]),
    );
  }
}

/// Starts a drag of the row: at once with a mouse, after a long press by
/// touch.
class _DragRow extends StatelessWidget {
  const _DragRow(
      {super.key,
      required this.index,
      required this.enabled,
      required this.onHeld,
      required this.child});

  final int index;
  final bool enabled;
  final ValueChanged<bool> onHeld;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: !enabled
            ? null
            : (e) {
                if (e.buttons != kPrimaryButton) return;
                onHeld(e.kind != PointerDeviceKind.mouse);
                SliverReorderableList.maybeOf(context)?.startItemDragReorder(
                    index: index,
                    event: e,
                    recognizer: (e.kind == PointerDeviceKind.mouse
                        ? ImmediateMultiDragGestureRecognizer()
                        : DelayedMultiDragGestureRecognizer())
                      ..gestureSettings =
                          MediaQuery.maybeGestureSettingsOf(context));
              },
        child: child,
      );
}

/// The numbers of a row. They follow [quote] by themselves; a changed price
/// flashes.
class _Prices extends StatefulWidget {
  const _Prices(
      {required this.quote, required this.precision, required this.widths});

  final ValueListenable<SymbolQuote?> quote;
  final int precision;

  /// The columns there is room for.
  final Map<_Column, double> widths;

  @override
  State<_Prices> createState() => _PricesState();
}

class _PricesState extends State<_Prices> with SingleTickerProviderStateMixin {
  late final _flash = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 400), value: 1);
  late double? _price = widget.quote.value?.price;
  bool _up = true;

  @override
  void initState() {
    super.initState();
    widget.quote.addListener(_changed);
  }

  @override
  void didUpdateWidget(_Prices old) {
    super.didUpdateWidget(old);
    if (old.quote == widget.quote) return;
    old.quote.removeListener(_changed);
    widget.quote.addListener(_changed);
    _price = widget.quote.value?.price;
    _flash.value = 1;
  }

  @override
  void dispose() {
    widget.quote.removeListener(_changed);
    _flash.dispose();
    super.dispose();
  }

  void _changed() {
    final before = _price, now = widget.quote.value?.price;
    setState(() => _price = now);
    if (before == null || now == null || now == before) return;
    _up = now > before;
    _flash.forward(from: 0);
  }

  /// With a sign, but none for a change that rounds to nothing.
  static String _signed(double v, int digits) {
    final text = v.abs().toStringAsFixed(digits);
    return !text.contains(RegExp('[1-9]'))
        ? text
        : v < 0
            ? '-$text'
            : '+$text';
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final q = widget.quote.value;
    final up = Color(c.theme.upColor), down = Color(c.theme.downColor);
    Widget cell(_Column column, double? v, String Function(double v) format,
        Color? color) {
      final known = v != null && v.isFinite;
      return Container(
        width: widget.widths[column],
        padding: const EdgeInsets.only(left: 4),
        alignment: Alignment.centerRight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(known ? format(v) : '-',
              maxLines: 1,
              style: TextStyle(
                  color: known ? color : c.faint,
                  fontFeatures: const [FontFeature.tabularFigures()])),
        ),
      );
    }

    final change = q?.change;
    final color = change == null || change == 0
        ? c.text
        : change > 0
            ? up
            : down;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final column in widget.widths.keys)
        switch (column) {
          _Column.change =>
            cell(column, change, (v) => _signed(v, widget.precision), color),
          _Column.percent =>
            cell(column, q?.changePercent, (v) => '${_signed(v, 2)}%', color),
          _Column.volume => cell(column, q?.volume, formatCompact, c.text),
          _Column.extended => cell(
              column,
              q?.extendedPercent,
              (v) => '${_signed(v, 2)}%',
              switch (q?.extendedPercent) {
                null || 0 => c.text,
                final v => v > 0 ? up : down,
              }),
          _ => AnimatedBuilder(
              animation: _flash,
              builder: (_, __) => cell(
                  column,
                  q?.price,
                  (v) => v.toStringAsFixed(widget.precision),
                  Color.lerp(_up ? up : down, c.text, _flash.value)),
            ),
        },
    ]);
  }
}

/// Asks for a name that is not empty and not [taken].
class _NamePanel extends StatefulWidget {
  const _NamePanel(
      {required this.title,
      required this.initial,
      required this.taken,
      required this.onDone});

  final String title;
  final String initial;
  final Set<String> taken;
  final ValueChanged<String> onDone;

  @override
  State<_NamePanel> createState() => _NamePanelState();
}

class _NamePanelState extends State<_NamePanel> {
  late String _name = widget.initial;

  bool get _taken => widget.taken.contains(_name.trim());
  bool get _ok => _name.trim().isNotEmpty && !_taken;

  void _done() {
    if (!_ok) return;
    Navigator.pop(context);
    widget.onDone(_name.trim());
  }

  @override
  Widget build(BuildContext context) => UiPanelBody(
        title: widget.title,
        actions: [
          UiButton(
              label: 'Cancel',
              showLabel: true,
              onTap: () => Navigator.pop(context)),
          UiButton(
              label: 'OK',
              showLabel: true,
              primary: true,
              onTap: _ok ? _done : null),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            UiTextField(
                label: 'Name',
                hint: 'Name',
                initial: widget.initial,
                autofocus: true,
                selectAll: true,
                onChanged: (s) => setState(() => _name = s),
                onSubmitted: (_) => _done()),
            if (_taken)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(uiTr(context, 'This name is taken'),
                    style: TextStyle(
                        color: Color(UiColors.of(context).theme.downColor))),
              ),
          ],
        ),
      );
}
