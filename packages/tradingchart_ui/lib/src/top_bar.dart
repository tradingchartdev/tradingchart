import 'package:flutter/widgets.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'icons.dart';
import 'indicator_picker.dart';
import 'object_tree.dart';
import 'panel.dart';
import 'prefs.dart';
import 'ui_select.dart';
import 'ui_theme.dart';

/// A timeframe to pick; [label] is shown as it is.
typedef ChartTimeframe = ({String label, Duration interval});

/// Symbol, timeframe, chart type, indicators, undo and redo, and a menu.
class ChartTopBar extends StatelessWidget {
  const ChartTopBar({
    super.key,
    required this.controller,
    required this.prefs,
    this.title = '',
    this.timeframes = const [],
    this.timeframe,
    this.onTimeframe,
    this.timeframeBuilder,
    this.onTitle,
    this.onInstruments,
    this.onCompare,
    this.onReplay,
    this.onSettings,
    this.onThemeSwitch,
    this.dark,
    this.indicators,
    this.actions = const [],
  });

  final TradingChartController controller;
  final ValueNotifier<ChartUiPrefs> prefs;

  /// The symbol.
  final String title;

  /// Empty: no timeframe button.
  final List<ChartTimeframe> timeframes;
  final Duration? timeframe;
  final ValueChanged<Duration>? onTimeframe;

  /// The app's own timeframe buttons, in place of [timeframes].
  final WidgetBuilder? timeframeBuilder;

  /// Makes [title] a button to find a symbol.
  final VoidCallback? onTitle;

  /// A button for the instrument list: [title] itself, unless [onTitle] uses
  /// it. Null: none.
  final VoidCallback? onInstruments;

  /// A button to compare symbols, after [title]; on phones in the menu.
  /// Null: none.
  final VoidCallback? onCompare;

  /// A button for a bar replay, after the indicators; on phones in the menu.
  /// Null: none.
  final VoidCallback? onReplay;

  /// Settings in the menu, such as [showChartSettings]. Null: none.
  final VoidCallback? onSettings;

  /// The user wants the other look, light or dark. Default: the controller
  /// gets [ChartTheme.light] or [ChartTheme.dark].
  final VoidCallback? onThemeSwitch;

  /// Which one is on. Default: told from the background.
  final bool? dark;

  /// Default: [builtInIndicators].
  final List<IndicatorEntry>? indicators;

  /// The app's own buttons, before the menu.
  final List<Widget> actions;

  static const _types = <ChartType, (String, UiIconData)>{
    ChartType.bars: ('Bars', UiIcons.bars),
    ChartType.candles: ('Candles', UiIcons.candles),
    ChartType.hollowCandles: ('Hollow candles', UiIcons.candles),
    ChartType.line: ('Line', UiIcons.line),
    ChartType.lineWithMarkers: ('Line with markers', UiIcons.markers),
    ChartType.stepLine: ('Step line', UiIcons.steps),
    ChartType.area: ('Area', UiIcons.area),
    ChartType.hlcArea: ('HLC area', UiIcons.area),
    ChartType.baseline: ('Baseline', UiIcons.baseline),
    ChartType.columns: ('Columns', UiIcons.columns),
    ChartType.highLow: ('High-low', UiIcons.highLow),
    ChartType.heikinAshi: ('Heikin Ashi', UiIcons.candles),
  };

  static const _scales = {
    ScaleMode.linear: 'Linear',
    ScaleMode.log: 'Logarithmic',
    ScaleMode.percent: 'Percent',
    ScaleMode.indexed: 'Indexed',
  };

  void _priceScale(BuildContext context) {
    final s = controller.panes.main.scale;
    void set(PriceScaleSettings next) =>
        controller.setScale(PaneLayout.mainId, next);
    showUiMenu(context, items: [
      for (final MapEntry(key: mode, value: name) in _scales.entries)
        UiMenuItem(name,
            checked: s.mode == mode, onTap: () => set(s.copyWith(mode: mode))),
      UiMenuItem('Inverted',
          checked: s.inverted,
          onTap: () => set(s.copyWith(inverted: !s.inverted))),
      UiMenuItem('Automatic',
          checked: s.auto, onTap: s.auto ? () {} : () => set(s.automatic)),
    ]);
  }

  void _more(BuildContext context) {
    final dark = this.dark ?? isDarkLook(controller.theme);
    showUiMenu(context, items: [
      if (onCompare != null && uiIsPhone(context))
        UiMenuItem('Compare', icon: UiIcons.plus, onTap: onCompare),
      if (onReplay != null && uiIsPhone(context))
        UiMenuItem('Replay', icon: UiIcons.replay, onTap: onReplay),
      if (uiIsPhone(context))
        UiMenuItem('Redo',
            icon: UiIcons.redo,
            onTap: controller.canRedo ? controller.redo : null),
      UiMenuItem('Price scale',
          icon: UiIcons.scale, onTap: () => _priceScale(context)),
      UiMenuItem(dark ? 'Light' : 'Dark',
          icon: UiIcons.sun,
          onTap: onThemeSwitch ??
              () =>
                  controller.theme = dark ? ChartTheme.light : ChartTheme.dark),
      UiMenuItem('Object tree',
          icon: UiIcons.tree,
          onTap: () => showObjectTree(context, controller: controller)),
      if (onSettings != null)
        UiMenuItem('Settings', icon: UiIcons.gear, onTap: onSettings),
    ]);
  }

  /// Menus open under the button they belong to.
  Widget _menu(String label, void Function(BuildContext) open,
          {UiIconData? icon, Widget? child, bool showLabel = false}) =>
      Builder(
          builder: (context) => UiButton(
              label: label,
              icon: icon,
              showLabel: showLabel,
              onTap: () => open(context),
              child: child));

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final phone = uiIsPhone(context);
    final current = timeframes.where((t) => t.interval == timeframe);
    final symbol = Text(title,
        maxLines: 1,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600));
    Widget pad(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10), child: child);
    final left = [
      if (onInstruments case final open?)
        UiButton(
            label: 'Instruments',
            onTap: open,
            child: pad(Row(mainAxisSize: MainAxisSize.min, children: [
              UiIcon(UiIcons.list, size: 18, color: c.text),
              if (title.isNotEmpty && onTitle == null) ...[
                const SizedBox(width: 8),
                symbol
              ],
            ]))),
      if (onTitle case final find?)
        UiButton(
            label: 'Symbol search',
            onTap: find,
            child: pad(title.isEmpty
                ? UiIcon(UiIcons.search, size: 18, color: c.text)
                : symbol))
      else if (title.isNotEmpty && onInstruments == null)
        pad(symbol),
      if (onCompare != null && !phone)
        UiButton(label: 'Compare', icon: UiIcons.plus, onTap: onCompare),
      if (timeframeBuilder case final build?)
        Builder(builder: build)
      else if (timeframes.isNotEmpty)
        _menu(
            'Timeframe',
            (context) => showUiMenu(context, width: 140, items: [
                  for (final t in timeframes)
                    UiMenuItem(t.label,
                        translated: true,
                        checked: t.interval == timeframe,
                        onTap: () => onTimeframe?.call(t.interval)),
                ]),
            child: pad(current.isEmpty
                ? Text(uiTr(context, 'Timeframe'))
                : Text(current.first.label))),
      UiSelect(
        listenable: controller,
        select: () => controller.chartType,
        builder: (context, type) => _menu(
            'Chart type',
            (context) => showUiMenu(context, items: [
                  for (final MapEntry(key: t, value: (name, icon))
                      in _types.entries)
                    UiMenuItem(name,
                        icon: icon,
                        checked: t == type,
                        onTap: () => controller.chartType = t),
                ]),
            icon: _types[type]!.$2),
      ),
      UiButton(
          label: 'Indicators',
          icon: UiIcons.indicators,
          showLabel: !phone,
          onTap: () => showIndicatorPicker(context,
              controller: controller, prefs: prefs, entries: indicators)),
      if (onReplay != null && !phone)
        UiButton(label: 'Replay', icon: UiIcons.replay, onTap: onReplay),
      UiSelect(
        listenable: controller,
        select: () => (controller.canUndo, controller.canRedo),
        builder: (context, can) =>
            Row(mainAxisSize: MainAxisSize.min, children: [
          UiButton(
              label: 'Undo',
              icon: UiIcons.undo,
              onTap: can.$1 ? controller.undo : null),
          if (!phone)
            UiButton(
                label: 'Redo',
                icon: UiIcons.redo,
                onTap: can.$2 ? controller.redo : null),
        ]),
      ),
      ...actions,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
          color: c.background,
          border: Border(bottom: BorderSide(color: c.border))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: Row(children: [
          Expanded(
            child: SingleChildScrollView(
                scrollDirection: Axis.horizontal, child: Row(children: left)),
          ),
          _menu('More', _more, icon: UiIcons.more),
        ]),
      ),
    );
  }
}
