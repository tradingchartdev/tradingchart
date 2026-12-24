import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../basics.dart';
import '../icons.dart';
import '../panel.dart';
import '../ui_theme.dart';

typedef LogoBuilder = Widget Function(SymbolInfo symbol);

/// A small picture for [SymbolInfo.exchange]; null: none.
typedef ExchangeLogoBuilder = Widget? Function(SymbolInfo symbol);

/// Lets the user find a symbol. Completes with it, or with null. With
/// [onToggle] a tap calls it instead and the search stays open; [isAdded]
/// then tells which ones have a check mark. [initial]: what was typed so far.
/// [notice]: a line over the list, asked for again after every tap.
Future<SymbolInfo?> showSymbolSearch(BuildContext context,
        {required SymbolSource source,
        String title = 'Symbol search',
        String initial = '',
        List<SymbolInfo> recent = const [],
        LogoBuilder? logoBuilder,
        ExchangeLogoBuilder? exchangeLogoBuilder,
        bool Function(String id)? isAdded,
        ValueChanged<SymbolInfo>? onToggle,
        String? Function()? notice,
        void Function(Object error, StackTrace stack)? onError}) =>
    showUiPanel<SymbolInfo>(context,
        width: 560,
        fullOnPhone: true,
        builder: (_) => SymbolSearch(
            source: source,
            title: title,
            initial: initial,
            recent: recent,
            logoBuilder: logoBuilder,
            exchangeLogoBuilder: exchangeLogoBuilder,
            isAdded: isAdded,
            onToggle: onToggle,
            notice: notice,
            onError: onError));

/// Scrolls no further than needed to show the whole row [index] of a list with
/// rows of height [extent].
void scrollToRow(ScrollController scroll, int index, double extent) {
  if (!scroll.hasClients) return;
  final p = scroll.position, top = index * extent;
  final double near =
      p.pixels.clamp(math.min(top, top + extent - p.viewportDimension), top);
  p.jumpTo(near.clamp(p.minScrollExtent, p.maxScrollExtent));
}

/// The inside of [showSymbolSearch].
class SymbolSearch extends StatefulWidget {
  const SymbolSearch(
      {super.key,
      required this.source,
      this.title = 'Symbol search',
      this.initial = '',
      this.recent = const [],
      this.logoBuilder,
      this.exchangeLogoBuilder,
      this.isAdded,
      this.onToggle,
      this.notice,
      this.onError});

  final SymbolSource source;
  final String title;
  final String initial;
  final List<SymbolInfo> recent;
  final LogoBuilder? logoBuilder;
  final ExchangeLogoBuilder? exchangeLogoBuilder;
  final bool Function(String id)? isAdded;
  final ValueChanged<SymbolInfo>? onToggle;

  /// English; null: nothing to say.
  final String? Function()? notice;

  /// Hears of failed searches; the user sees a button to try again.
  final void Function(Object error, StackTrace stack)? onError;

  @override
  State<SymbolSearch> createState() => _SymbolSearchState();
}

class _SymbolSearchState extends State<SymbolSearch> {
  static const _wait = Duration(milliseconds: 200);

  late String _query = widget.initial;
  late final _tabs = ['All', ...widget.source.categories];
  int _tab = 0;

  /// Null until the first answer.
  List<SymbolInfo>? _found;
  bool _failed = false;

  /// Counts the questions; only the last one's answer counts.
  int _run = 0;
  Timer? _timer;
  bool _pending = false;

  /// Enter was pressed before the answer was there.
  bool _enter = false;
  int _marked = 0;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _typed(String text) {
    _query = text;
    _pending = true;
    _enter = false;
    _timer?.cancel();
    _timer = Timer(_wait, () => _open ? _ask() : null);
  }

  /// False while the panel fades away: a second pop would close the page
  /// below.
  bool get _open => mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  Future<void> _ask() async {
    _timer?.cancel();
    _pending = true;
    final run = ++_run;
    List<SymbolInfo>? found;
    try {
      found = await widget.source
          .search(_query, category: _tab == 0 ? null : _tabs[_tab]);
    } catch (e, stack) {
      if (_open && run == _run) widget.onError?.call(e, stack);
    }
    if (!_open || run != _run) return;
    _pending = _timer?.isActive ?? false;
    setState(() {
      _failed = found == null;
      _found = found ?? const [];
      _marked = 0;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_enter && !_pending) _submit();
  }

  /// The rows: symbols, and texts above them.
  List<Object> get _rows {
    final found = _found ?? const <SymbolInfo>[];
    if (_query.trim().isNotEmpty || _tab != 0 || widget.recent.isEmpty) {
      return found;
    }
    final recent = {for (final s in widget.recent) s.id};
    return [
      'Recent',
      ...widget.recent,
      if (found.isNotEmpty) 'Symbols',
      for (final s in found)
        if (!recent.contains(s.id)) s,
    ];
  }

  void _submit() {
    if (_pending) {
      _enter = true;
      if (_timer?.isActive ?? false) _ask();
      return;
    }
    _enter = false;
    final symbols = _rows.whereType<SymbolInfo>().toList();
    if (_marked < symbols.length) _choose(symbols[_marked]);
  }

  void _choose(SymbolInfo s) {
    if (widget.onToggle case final toggle?) {
      setState(() => toggle(s));
    } else {
      Navigator.pop(context, s);
    }
  }

  void _move(int by, double extent) {
    final rows = _rows;
    final symbols = rows.whereType<SymbolInfo>().toList();
    if (symbols.isEmpty) return;
    setState(() => _marked = (_marked + by).clamp(0, symbols.length - 1));
    scrollToRow(_scroll, rows.indexOf(symbols[_marked]), extent);
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final phone = uiIsPhone(context);
    final rows = _rows;
    final symbols = rows.whereType<SymbolInfo>().toList();
    // With exchanges a row has two lines.
    final two = symbols.any((s) => s.exchange.isNotEmpty);
    final extent = MediaQuery.textScalerOf(context)
        .scale((phone ? 52 : 40) + (two ? 10 : 0));
    final marked = _marked < symbols.length ? symbols[_marked] : null;
    final list = _failed
        ? _Message(
            'Search failed',
            action: UiButton(
                label: 'Retry', showLabel: true, primary: true, onTap: _ask),
          )
        : rows.isEmpty
            ? (_found == null
                ? const SizedBox.expand()
                : const _Message('Nothing found'))
            : ListView.builder(
                controller: _scroll,
                padding: EdgeInsets.zero,
                itemExtent: extent,
                itemCount: rows.length,
                itemBuilder: (context, i) => switch (rows[i]) {
                      final SymbolInfo s => SymbolRow(
                          key: ValueKey('symbol ${s.id}'),
                          symbol: s,
                          // On phones there are no arrow keys.
                          marked: !phone && identical(s, marked),
                          checked: widget.isAdded?.call(s.id),
                          logoBuilder: widget.logoBuilder,
                          exchangeLogoBuilder: widget.exchangeLogoBuilder,
                          onTap: () => _choose(s)),
                      final heading => Container(
                          alignment: Alignment.bottomLeft,
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                          child: Text(uiTr(context, '$heading'),
                              style: TextStyle(fontSize: 12, color: c.faint)),
                        ),
                    });
    final tabs = _tabs.length < 2
        ? null
        : UiTabs(
            labels: _tabs,
            index: _tab,
            onChanged: (i) => setState(() {
                  _tab = i;
                  _ask();
                }));
    final room = MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    return UiPanelBody(
      title: widget.title,
      scrolls: false,
      header: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              _move(1, extent),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
              _move(-1, extent),
        },
        child: UiTextField(
            label: 'Search',
            hint: 'Search',
            initial: widget.initial,
            autofocus: true,
            typing: true,
            onChanged: _typed,
            // A screen keyboard's Done only puts it away: it could take back the
            // symbol that was just tapped.
            onSubmitted:
                uiIsTouch && widget.onToggle != null ? null : (_) => _submit()),
      ),
      child: SizedBox(
        height: phone ? null : 420,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Results matter more when a keyboard leaves little room.
          if (tabs != null && room >= 280) tabs,
          if (widget.notice?.call() case final notice?)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Text(uiTr(context, notice),
                    style: TextStyle(color: Color(c.theme.downColor))),
              ),
            ),
          Expanded(child: list),
        ]),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          Text(uiTr(context, text),
              textAlign: TextAlign.center,
              style: TextStyle(color: UiColors.of(context).faint)),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ]),
      );
}

/// A symbol in a list of results.
class SymbolRow extends StatelessWidget {
  const SymbolRow(
      {super.key,
      required this.symbol,
      this.marked = false,
      this.checked,
      this.logoBuilder,
      this.exchangeLogoBuilder,
      required this.onTap});

  final SymbolInfo symbol;

  /// Chosen by Enter.
  final bool marked;

  /// Null: no check mark.
  final bool? checked;
  final LogoBuilder? logoBuilder;
  final ExchangeLogoBuilder? exchangeLogoBuilder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Semantics(
      button: true,
      checked: checked,
      label: [symbol.name, symbol.exchange, symbol.description]
          .where((s) => s.isNotEmpty)
          .join(' '),
      onTap: onTap,
      excludeSemantics: true,
      child: UiPressable(
        onTap: onTap,
        builder: (_, active) => Container(
          color: marked || active ? c.hover : null,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            SymbolLogo(symbol, builder: logoBuilder),
            const SizedBox(width: 10),
            if (symbol.exchange.isEmpty)
              ..._oneLine(context)
            else
              _twoLines(context),
            if (checked != null) ...[
              const SizedBox(width: 10),
              UiIcon(checked! ? UiIcons.check : UiIcons.plus,
                  color: checked! ? c.accent : c.faint),
            ],
          ]),
        ),
      ),
    );
  }

  List<Widget> _oneLine(BuildContext context) {
    final c = UiColors.of(context);
    return [
      Expanded(
        child: Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: symbol.name,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              TextSpan(
                  text: '   ${symbol.description}',
                  style: TextStyle(color: c.faint)),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
      ),
      if (symbol.category.isNotEmpty) ...[
        const SizedBox(width: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 110),
          child: Text(uiTr(context, symbol.category),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.faint)),
        ),
      ],
    ];
  }

  /// The name and its exchange, with the description and category below.
  Widget _twoLines(BuildContext context) {
    final small = TextStyle(fontSize: 12, color: UiColors.of(context).faint);
    const big = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
    Widget text(String s, TextStyle style) =>
        Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    Widget right(Widget child) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 140), child: child);
    final logo = exchangeLogoBuilder?.call(symbol);
    return Expanded(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Row(children: [
          Expanded(child: text(symbol.name, big)),
          const SizedBox(width: 10),
          right(text(symbol.exchange, big)),
          if (logo != null) ...[
            const SizedBox(width: 6),
            SizedBox.square(dimension: 16, child: ClipOval(child: logo)),
          ],
        ]),
        const SizedBox(height: 3),
        Row(children: [
          Expanded(child: text(symbol.description, small)),
          const SizedBox(width: 10),
          right(text(uiTr(context, symbol.category), small)),
        ]),
      ]),
    );
  }
}

/// The app's logo of a symbol, or its first letter in a circle.
class SymbolLogo extends StatelessWidget {
  const SymbolLogo(this.symbol, {super.key, this.builder, this.size = 24});

  final SymbolInfo symbol;
  final LogoBuilder? builder;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: ClipOval(
          child: builder?.call(symbol) ??
              ColoredBox(
                color: UiColors.of(context).border,
                child: Center(
                  child: Text(String.fromCharCode(symbol.name.runes.first),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: size / 2)),
                ),
              ),
        ),
      );
}
