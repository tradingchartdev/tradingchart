import 'package:flutter/widgets.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'drawing_toolbar.dart';
import 'indicator_settings.dart';
import 'indicator_style.dart';
import 'panel.dart';
import 'prefs.dart';
import 'ui_select.dart';
import 'ui_theme.dart';

/// What the picker offers by default: the whole [indicatorCatalog]. Add the
/// app's own after them.
final List<IndicatorEntry> builtInIndicators = indicatorCatalog;

/// More indicators, in a tab of their own.
typedef IndicatorTab = ({String name, List<IndicatorEntry> entries});

/// A tab that the app fills itself, such as with indicators from its server.
/// [builder] gets what is typed in the search, and the room of the list: its
/// child scrolls by itself.
typedef IndicatorPage = ({
  String name,
  Widget Function(
      BuildContext context, TradingChartController chart, String search) builder
});

/// Opens the [IndicatorPicker]. [registry] is for the app's own indicators, as
/// in [showIndicatorSettings].
Future<void> showIndicatorPicker(BuildContext context,
        {required TradingChartController controller,
        required ValueNotifier<ChartUiPrefs> prefs,
        List<IndicatorEntry>? entries,
        List<IndicatorTab> tabs = const [],
        List<IndicatorPage> pages = const [],
        Map<String, String> badges = const {},
        IndicatorRegistry? registry}) =>
    showUiPanel<void>(context,
        width: 580,
        fullOnPhone: true,
        builder: (_) => IndicatorPicker(
            controller: controller,
            prefs: prefs,
            entries: entries,
            tabs: tabs,
            pages: pages,
            badges: badges,
            registry: registry));

/// Search, categories and favourites; a tap adds the indicator. For use in a
/// panel.
class IndicatorPicker extends StatefulWidget {
  const IndicatorPicker(
      {super.key,
      required this.controller,
      required this.prefs,
      this.entries,
      this.tabs = const [],
      this.pages = const [],
      this.badges = const {},
      this.registry});

  final TradingChartController controller;
  final ValueNotifier<ChartUiPrefs> prefs;

  /// Default: [builtInIndicators].
  final List<IndicatorEntry>? entries;

  /// More tabs, after "Indicators" with [entries]. They show their entries
  /// without categories; the search and the favourites go over all tabs.
  final List<IndicatorTab> tabs;

  /// Tabs of the app's own, before [tabs]. While one is open the search is for
  /// it.
  final List<IndicatorPage> pages;

  /// A short mark after a name, such as NEW or BETA, by entry id.
  final Map<String, String> badges;

  /// Builds an indicator with the look the user chose last.
  final IndicatorRegistry? registry;

  @override
  State<IndicatorPicker> createState() => _IndicatorPickerState();
}

class _IndicatorPickerState extends State<IndicatorPicker> {
  static const _all = 'All', _favourites = 'Favourites';

  late final _entries = widget.entries ?? builtInIndicators;
  late final _categories = [
    _all,
    _favourites,
    ...{for (final e in _entries) e.category}
  ];

  /// Of all tabs.
  late final _every = [
    ..._entries,
    for (final t in widget.tabs) ...t.entries,
  ];

  /// The chart id each entry gets when added.
  late final _ids = {for (final e in _every) e.id: e.create().id};
  String _query = '';
  int _category = 0;

  /// 0: [_entries]; then [IndicatorPicker.pages], then its tabs.
  int _tab = 0;

  /// The open one of [IndicatorPicker.pages].
  IndicatorPage? get _page =>
      _tab > 0 && _tab <= widget.pages.length ? widget.pages[_tab - 1] : null;

  List<IndicatorEntry> _found(List<String> favourites) {
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      return [
        for (final e in _every)
          if (e.name.toLowerCase().contains(q) ||
              e.id.toLowerCase().contains(q) ||
              uiTr(context, e.name).toLowerCase().contains(q))
            e
      ];
    }
    if (_tab > 0) return widget.tabs[_tab - 1 - widget.pages.length].entries;
    final category = _categories[_category];
    return switch (_category) {
      0 => _entries,
      1 => [
          for (final e in _every)
            if (favourites.contains(e.id)) e
        ],
      _ => [
          for (final e in _entries)
            if (e.category == category) e
        ],
    };
  }

  void _pick(int i) => setState(() => _category = i);

  @override
  Widget build(BuildContext context) {
    final phone = uiIsPhone(context);
    final page = _page;
    final list = page != null
        ? page.builder(context, widget.controller, _query.trim())
        : UiSelect(
            listenable: Listenable.merge([widget.controller, widget.prefs]),
            select: () => (
              widget.controller.panes,
              widget.prefs.value.favoriteIndicators
            ),
            builder: (context, state) {
              final (_, favourites) = state;
              final found = _found(favourites);
              if (found.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(uiTr(context, 'Nothing found'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: UiColors.of(context).faint)),
                );
              }
              return ListView(
                key: const ValueKey('indicators'),
                padding: EdgeInsets.zero,
                children: [
                  for (final e in found) _row(e, favourites.contains(e.id)),
                ],
              );
            },
          );
    return UiPanelBody(
      title: 'Indicators',
      scrolls: false,
      header: UiTextField(
          label: 'Search',
          hint: 'Search',
          autofocus: !phone, // no keyboard over the list
          onChanged: (s) => setState(() => _query = s)),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: _withTabs(
            phone,
            phone
                ? Column(children: [
                    if (_tab == 0)
                      UiTabs(
                          labels: _categories,
                          index: _category,
                          onChanged: _pick),
                    Expanded(child: list),
                  ])
                : SizedBox(
                    height: 360,
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_tab == 0)
                            SizedBox(
                              width: 150,
                              child:
                                  ListView(padding: EdgeInsets.zero, children: [
                                for (final (i, name) in _categories.indexed)
                                  ColoredBox(
                                    color: i == _category
                                        ? UiColors.of(context).hover
                                        : const Color(0x00000000),
                                    child: UiRow(
                                        label: name, onTap: () => _pick(i)),
                                  ),
                              ]),
                            ),
                          Expanded(child: list),
                        ]),
                  )),
      ),
    );
  }

  /// [body] under the row of tabs, if there are more than one.
  Widget _withTabs(bool phone, Widget body) =>
      widget.tabs.isEmpty && widget.pages.isEmpty
          ? body
          : Column(
              mainAxisSize: phone ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                  UiTabs(labels: [
                    'Indicators',
                    for (final p in widget.pages) p.name,
                    for (final t in widget.tabs) t.name,
                  ], index: _tab, onChanged: (i) => setState(() => _tab = i)),
                  Container(
                      height: 1,
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      color: UiColors.of(context).border),
                  phone ? Expanded(child: body) : body,
                ]);

  Widget _row(IndicatorEntry e, bool favourite) {
    final on = widget.controller.indexOfIndicator(_ids[e.id]!) >= 0;
    return UiRow(
      label: e.name,
      badge: widget.badges[e.id],
      checked: on,
      trailing: [
        StarButton(
            on: favourite,
            onTap: () => widget.prefs.value = widget.prefs.value.copyWith(
                favoriteIndicators:
                    toggled(widget.prefs.value.favoriteIndicators, e.id))),
      ],
      onTap: () {
        if (on) return;
        widget.controller.addIndicator(
            withLastStyle(e.create(), widget.prefs.value, widget.registry));
      },
    );
  }
}
