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

/// Opens the [IndicatorPicker]. [registry] is for the app's own indicators, as
/// in [showIndicatorSettings].
Future<void> showIndicatorPicker(BuildContext context,
        {required TradingChartController controller,
        required ValueNotifier<ChartUiPrefs> prefs,
        List<IndicatorEntry>? entries,
        IndicatorRegistry? registry}) =>
    showUiPanel<void>(context,
        width: 520,
        fullOnPhone: true,
        builder: (_) => IndicatorPicker(
            controller: controller,
            prefs: prefs,
            entries: entries,
            registry: registry));

/// Search, categories and favourites; a tap adds the indicator. For use in a
/// panel.
class IndicatorPicker extends StatefulWidget {
  const IndicatorPicker(
      {super.key,
      required this.controller,
      required this.prefs,
      this.entries,
      this.registry});

  final TradingChartController controller;
  final ValueNotifier<ChartUiPrefs> prefs;

  /// Default: [builtInIndicators].
  final List<IndicatorEntry>? entries;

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

  /// The chart id each entry gets when added.
  late final _ids = {for (final e in _entries) e.id: e.create().id};
  String _query = '';
  int _category = 0;

  List<IndicatorEntry> _found(List<String> favourites) {
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      return [
        for (final e in _entries)
          if (e.name.toLowerCase().contains(q) ||
              e.id.toLowerCase().contains(q) ||
              uiTr(context, e.name).toLowerCase().contains(q))
            e
      ];
    }
    final category = _categories[_category];
    return [
      for (final e in _entries)
        if (_category == 0 ||
            (_category == 1
                ? favourites.contains(e.id)
                : e.category == category))
          e
    ];
  }

  void _pick(int i) => setState(() => _category = i);

  @override
  Widget build(BuildContext context) {
    final phone = uiIsPhone(context);
    final list = UiSelect(
      listenable: Listenable.merge([widget.controller, widget.prefs]),
      select: () =>
          (widget.controller.panes, widget.prefs.value.favoriteIndicators),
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
        child: phone
            ? Column(children: [
                UiTabs(labels: _categories, index: _category, onChanged: _pick),
                Expanded(child: list),
              ])
            : SizedBox(
                height: 360,
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 150,
                        child: ListView(padding: EdgeInsets.zero, children: [
                          for (final (i, name) in _categories.indexed)
                            ColoredBox(
                              color: i == _category
                                  ? UiColors.of(context).hover
                                  : const Color(0x00000000),
                              child: UiRow(label: name, onTap: () => _pick(i)),
                            ),
                        ]),
                      ),
                      Expanded(child: list),
                    ]),
              ),
      ),
    );
  }

  Widget _row(IndicatorEntry e, bool favourite) {
    final on = widget.controller.indexOfIndicator(_ids[e.id]!) >= 0;
    return UiRow(
      label: e.name,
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
