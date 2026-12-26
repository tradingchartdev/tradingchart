import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'chart_types.dart';
import 'drawing_toolbar.dart';
import 'icons.dart';
import 'indicator_picker.dart';
import 'object_tree.dart';
import 'panel.dart';
import 'prefs.dart';
import 'tools.dart';
import 'ui_select.dart';
import 'ui_theme.dart';
import 'wheel.dart';

/// A timeframe to pick; [label] is shown as it is.
typedef ChartTimeframe = ({String label, Duration interval});

/// The symbol on the left; timeframe, chart type, indicators and the other
/// tools on the right. What does not fit is in a menu behind three dots.
class ChartTopBar extends StatefulWidget {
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
    this.indicatorTabs = const [],
    this.indicatorPages = const [],
    this.indicatorBadges = const {},
    this.registry,
    this.actions = const [],
    this.onFits,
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

  /// A button to compare symbols, after [title].
  /// Null: none.
  final VoidCallback? onCompare;

  /// A button for a bar replay, after the indicators.
  /// Null: none.
  final VoidCallback? onReplay;

  /// A button for settings, such as [showChartSettings]. Null: none.
  final VoidCallback? onSettings;

  /// The user wants the other look, light or dark. Default: the controller
  /// gets [ChartTheme.light] or [ChartTheme.dark].
  final VoidCallback? onThemeSwitch;

  /// Which one is on. Default: told from the background.
  final bool? dark;

  /// Default: [builtInIndicators].
  final List<IndicatorEntry>? indicators;

  /// More tabs of the indicator picker, after "Indicators".
  final List<IndicatorTab> indicatorTabs;

  /// Tabs that the app fills itself, before [indicatorTabs].
  final List<IndicatorPage> indicatorPages;

  /// A short mark after a name in the indicator picker, such as NEW or BETA,
  /// by [IndicatorEntry] id.
  final Map<String, String> indicatorBadges;

  /// Builds the app's own indicators with the look the user chose last.
  final IndicatorRegistry? registry;

  /// The app's own buttons. They are always in the bar.
  final List<Widget> actions;

  /// Whether it fits, whenever that changes. Up to three tools may be in its
  /// menu "More".
  final ValueChanged<bool>? onFits;

  @override
  State<ChartTopBar> createState() => _ChartTopBarState();
}

/// Something the bar or its menu offers. [onTap] gets the context of what was
/// pressed: menus open there.
typedef _Tool = ({
  String label,
  UiIconData icon,
  void Function(BuildContext context)? onTap
});

class _ChartTopBarState<T extends ChartTopBar> extends State<T> {
  static const _scales = {
    ScaleMode.linear: 'Linear',
    ScaleMode.log: 'Logarithmic',
    ScaleMode.percent: 'Percent',
    ScaleMode.indexed: 'Indexed',
  };

  TradingChartController get _c => widget.controller;
  bool get _dark => widget.dark ?? isDarkLook(_c.theme);

  /// Widths of what is always there, by place.
  final _widths = <int, double>{};

  void _priceScale(BuildContext context) {
    final s = _c.panes.main.scale;
    void set(PriceScaleSettings next) => _c.setScale(PaneLayout.mainId, next);
    showUiMenu(context, items: [
      for (final MapEntry(key: mode, value: name) in _scales.entries)
        UiMenuItem(name,
            checked: s.mode == mode, onTap: () => set(s.copyWith(mode: mode))),
      UiMenuItem('Inverted',
          checked: s.inverted,
          onTap: () => set(s.copyWith(inverted: !s.inverted))),
      UiMenuItem('Automatic',
          checked: s.auto, onTap: s.auto ? () {} : () => set(s.automatic)),
      UiMenuItem('Locked',
          checked: s.locked,
          onTap: () => _c.lockScale(PaneLayout.mainId, !s.locked)),
    ]);
  }

  void _chartType(BuildContext context) =>
      showUiMenu(context, title: 'Chart type', items: [
        for (final MapEntry(key: t, value: (name, icon)) in chartTypes.entries)
          UiMenuItem(name,
              icon: icon,
              checked: t == _c.chartType,
              onTap: () => _c.chartType = t),
      ]);

  /// Those that leave the bar last come first.
  List<_Tool> get _byImportance {
    void Function(BuildContext)? plain(VoidCallback? f) =>
        f == null ? null : (_) => f();
    return [
      (
        label: 'Indicators',
        icon: UiIcons.indicators,
        onTap: (context) => showIndicatorPicker(context,
            controller: _c,
            prefs: widget.prefs,
            entries: widget.indicators,
            tabs: widget.indicatorTabs,
            pages: widget.indicatorPages,
            badges: widget.indicatorBadges,
            registry: widget.registry)
      ),
      (
        label: 'Chart type',
        icon: chartTypes[_c.chartType]!.$2,
        onTap: _chartType
      ),
      (
        label: 'Undo',
        icon: UiIcons.undo,
        onTap: plain(_c.canUndo ? _c.undo : null)
      ),
      if (widget.onCompare case final f?)
        (label: 'Compare', icon: UiIcons.compare, onTap: plain(f)),
      if (widget.onReplay case final f?)
        (label: 'Replay', icon: UiIcons.replay, onTap: plain(f)),
      (
        label: 'Redo',
        icon: UiIcons.redo,
        onTap: plain(_c.canRedo ? _c.redo : null)
      ),
      if (widget.onSettings case final f?)
        (label: 'Settings', icon: UiIcons.gear, onTap: plain(f)),
      (
        label: _dark ? 'Light' : 'Dark',
        icon: UiIcons.sun,
        onTap: plain(widget.onThemeSwitch ??
            () => _c.theme = _dark ? ChartTheme.light : ChartTheme.dark)
      ),
      (label: 'Price scale', icon: UiIcons.scale, onTap: _priceScale),
    ];
  }

  /// Their order on the screen; [widget.actions] come after the fifth.
  static const _places = [
    'Chart type', 'Indicators', 'Replay', 'Undo', 'Redo', //
    'Price scale', 'Light', 'Dark', 'Settings',
  ];

  static const _symbolStyle =
      TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

  static Widget _pad(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10), child: child);

  Widget _button(_Tool t, {bool showLabel = false}) => Builder(
      builder: (context) => UiButton(
          label: t.label,
          icon: t.icon,
          showLabel: showLabel,
          onTap: switch (t.onTap) {
            null => null,
            final open => () => open(context),
          }));

  static UiMenuItem _menuItem(BuildContext context, _Tool t) =>
      UiMenuItem(t.label,
          icon: t.icon,
          onTap: switch (t.onTap) {
            null => null,
            final open => () => open(context),
          });

  /// A part whose width only the layout knows.
  Widget _measured(int place, List<Widget> children) => _Measured(
      onWidth: (w) {
        if (mounted && _widths[place] != w) setState(() => _widths[place] = w);
      },
      child: Row(mainAxisSize: MainAxisSize.min, children: children));

  /// Those that have their name beside the icon when there is room, the first
  /// ones before the others.
  static const _named = ['Indicators', 'Compare'];

  /// What the name of [tool] adds to its icon.
  double _labelWidth(BuildContext context, String tool, double side) {
    final painter = TextPainter(
        text: TextSpan(
            text: uiTr(context, tool),
            style: DefaultTextStyle.of(context).style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context))
      ..layout();
    final w = painter.width.ceilToDouble();
    painter.dispose();
    return w + 46 - side;
  }

  bool? _fits;
  void _tellFits(bool fits) {
    if (fits == _fits) return;
    _fits = fits;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFits?.call(fits);
    });
  }

  Widget _bar(BuildContext context, double width) {
    final side = uiIsPhone(context) ? 44.0 : 34.0;
    final tools = _byImportance;
    final room = width - _widths.values.fold(0.0, (a, b) => a + b);
    final all = room >= tools.length * side;
    final shown = {
      for (final t in all
          ? tools
          : tools.take(((room - side) / side).floor().clamp(0, tools.length)))
        t.label: t
    };
    if (_widths.isNotEmpty) _tellFits(shown.length >= tools.length - 3);
    final named = <String>{};
    var left = room - tools.length * side;
    for (final name in _named.where((n) => all && shown.containsKey(n))) {
      if ((left -= _labelWidth(context, name, side)) < 0) break;
      named.add(name);
    }
    List<Widget> buttons(Iterable<String> names) => [
          for (final name in names)
            if (shown[name] case final t?)
              _button(t, showLabel: named.contains(name)),
        ];
    return Row(children: [
      Expanded(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: width - (all ? 0 : side)),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    _measured(0, _symbol(context)),
                    ...buttons(const ['Compare']),
                  ]),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    _measured(1, _timeframe(context)),
                    ...buttons(_places.take(5)),
                    _measured(2, widget.actions),
                    ...buttons(_places.skip(5)),
                  ]),
                ]),
          ),
        ),
      ),
      if (!all)
        _button((
          label: 'More',
          icon: UiIcons.more,
          onTap: (context) => showUiMenu(context, title: 'More', items: [
                for (final t in tools)
                  if (!shown.containsKey(t.label)) _menuItem(context, t),
                // Not in the bar: the drawing toolbar has it too.
                UiMenuItem('Object tree',
                    icon: UiIcons.tree,
                    onTap: () => showObjectTree(context, controller: _c)),
              ])
        )),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
          color: c.background,
          border: Border(bottom: BorderSide(color: c.border))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: UiSelect(
          listenable: _c,
          select: () => (_c.chartType, _c.canUndo, _c.canRedo, _dark),
          builder: (_, __) => LayoutBuilder(
              builder: (context, box) => _bar(context, box.maxWidth)),
        ),
      ),
    );
  }

  List<Widget> _symbol(BuildContext context) {
    final c = UiColors.of(context);
    final title = widget.title, onTitle = widget.onTitle;
    final symbol = Text(title, maxLines: 1, style: _symbolStyle);
    return [
      if (widget.onInstruments case final open?)
        UiButton(
            label: 'Instruments',
            onTap: open,
            child: _pad(Row(mainAxisSize: MainAxisSize.min, children: [
              UiIcon(UiIcons.list, size: 18, color: c.text),
              if (title.isNotEmpty && onTitle == null) ...[
                const SizedBox(width: 8),
                symbol
              ],
            ]))),
      if (onTitle != null)
        UiButton(
            label: 'Symbol search',
            onTap: onTitle,
            child: _pad(title.isEmpty
                ? UiIcon(UiIcons.search, size: 18, color: c.text)
                : symbol))
      else if (title.isNotEmpty && widget.onInstruments == null)
        _pad(symbol),
    ];
  }

  void _timeframes(BuildContext context) =>
      showUiMenu(context, width: 140, items: [
        for (final t in widget.timeframes)
          UiMenuItem(t.label,
              translated: true,
              checked: t.interval == widget.timeframe,
              onTap: () => widget.onTimeframe?.call(t.interval)),
      ]);

  List<Widget> _timeframe(BuildContext context) {
    final current =
        widget.timeframes.where((t) => t.interval == widget.timeframe);
    return [
      if (widget.timeframeBuilder case final build?)
        Builder(builder: build)
      else if (widget.timeframes.isNotEmpty)
        Builder(
            builder: (context) => UiButton(
                label: 'Timeframe',
                onTap: () => _timeframes(context),
                child: _pad(current.isEmpty
                    ? Text(uiTr(context, 'Timeframe'))
                    : Text(current.first.label)))),
    ];
  }
}

/// The bar under the chart where the [ChartTopBar] does not fit: a menu in the
/// left corner, then undo and redo, and on the right the drawing tools, chart
/// type, timeframe and symbol. Turning one of the last three picks the next; a
/// tap shows all.
class ChartBottomBar extends ChartTopBar {
  const ChartBottomBar({
    super.key,
    required super.controller,
    required super.prefs,
    super.title,
    super.timeframes,
    super.timeframe,
    super.onTimeframe,
    super.timeframeBuilder,
    super.onTitle,
    super.onInstruments,
    super.onCompare,
    super.onReplay,
    super.onSettings,
    super.onThemeSwitch,
    super.dark,
    super.indicators,
    super.indicatorTabs,
    super.indicatorPages,
    super.indicatorBadges,
    super.registry,
    super.actions,
    this.families = toolFamilies,
    this.symbolBuilder,
  });

  final List<ToolFamily> families;

  /// The app's own symbol button, in place of [title].
  final WidgetBuilder? symbolBuilder;

  @override
  State<ChartTopBar> createState() => _ChartBottomBarState();
}

class _ChartBottomBarState extends _ChartTopBarState<ChartBottomBar> {
  /// Those that leave the bar first come last.
  static const _optional = [
    'Undo', 'Redo', 'Indicators', 'Compare', 'Replay', //
    'Settings', 'Light', 'Dark', 'Price scale',
  ];

  void _more(BuildContext context, Iterable<_Tool> tools) =>
      showUiPanel<void>(context,
          anchor: uiRectOf(context),
          width: 220,
          builder: (_) => AtBottom(
                child: UiMenu(
                    title: 'More',
                    items: [
                      for (final t in tools)
                        _ChartTopBarState._menuItem(context, t),
                      if (widget.onTitle case final f?
                          when widget.onInstruments != null)
                        UiMenuItem('Symbol search',
                            icon: UiIcons.search, onTap: f),
                      UiMenuItem('Object tree',
                          icon: UiIcons.tree,
                          onTap: () => showObjectTree(context, controller: _c)),
                    ],
                    more: widget.actions),
              ));

  Widget _drawing(BuildContext context) {
    final tool = _c.drawingTools[_c.activeTool ?? ''];
    return Builder(
        builder: (context) => UiButton(
            label: 'Drawing tools',
            icon: UiIcons.pencil,
            selected: tool != null,
            onTap: () => showDrawingTools(context,
                controller: _c, prefs: widget.prefs, families: widget.families),
            child: tool == null
                ? null
                : ToolIcon(tool, color: UiColors.of(context).accent)));
  }

  Widget _type(BuildContext context) {
    final types = [...chartTypes.entries];
    return Builder(
        builder: (context) => UiButton(
            label: 'Chart type',
            onTap: () => _chartType(context),
            child: UiWheel(
                count: types.length,
                index: types.indexWhere((t) => t.key == _c.chartType),
                width: 44,
                onPicked: (i) => _c.chartType = types[i].key,
                itemBuilder: (context, i) => UiIcon(types[i].value.$2,
                    size: 20, color: UiColors.of(context).text))));
  }

  @override
  List<Widget> _timeframe(BuildContext context) {
    final at =
        widget.timeframes.indexWhere((t) => t.interval == widget.timeframe);
    if (widget.timeframeBuilder != null || at < 0) {
      return super._timeframe(context);
    }
    return [
      Builder(
          builder: (context) => UiButton(
              label: 'Timeframe',
              onTap: () => _timeframes(context),
              child: UiWheel.labels(
                  labels: [for (final t in widget.timeframes) t.label],
                  index: at,
                  onPicked: (i) => widget.onTimeframe
                      ?.call(widget.timeframes[i].interval)))),
    ];
  }

  @override
  List<Widget> _symbol(BuildContext context) {
    if (widget.symbolBuilder case final build?) {
      return [Builder(builder: build)];
    }
    final title = widget.title;
    final open = widget.onInstruments ?? widget.onTitle;
    final text = ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 100),
        child: _ChartTopBarState._pad(FittedBox(
            child: Text(title,
                maxLines: 1, style: _ChartTopBarState._symbolStyle))));
    return [
      if (open != null)
        UiButton(
            label:
                widget.onInstruments != null ? 'Instruments' : 'Symbol search',
            icon: widget.onInstruments != null ? UiIcons.list : UiIcons.search,
            onTap: open,
            child: title.isEmpty ? null : text)
      else if (title.isNotEmpty)
        text,
    ];
  }

  @override
  Widget _bar(BuildContext context, double width) {
    final side = uiIsPhone(context) ? 44.0 : 34.0;
    final byLabel = {for (final t in _byImportance) t.label: t};
    final optional = [
      for (final name in _optional)
        if (byLabel[name] case final t?) t
    ];
    final fixed = _widths.values.fold(3 * side + 10.0, (a, b) => a + b);
    final n = ((width - fixed) / side).floor().clamp(0, optional.length);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: true, // with huge letters the symbol stays on the screen
      child: ConstrainedBox(
        constraints: BoxConstraints(
            minWidth: width, minHeight: UiWheel.heightOf(context)),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Builder(
              builder: (context) => UiButton(
                  label: 'More',
                  icon: UiIcons.more,
                  onTap: () => _more(context, optional.skip(n)))),
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (final t in optional.take(n)) _button(t),
            _drawing(context),
            _type(context),
            _measured(0, _timeframe(context)),
            _measured(1, _symbol(context)),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return AtBottom(
      child: DecoratedBox(
        decoration: BoxDecoration(
            color: c.background,
            border: Border(top: BorderSide(color: c.border))),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: UiSelect(
            listenable: _c,
            select: () =>
                (_c.chartType, _c.canUndo, _c.canRedo, _dark, _c.activeTool),
            builder: (_, __) => LayoutBuilder(
                builder: (context, box) => _bar(context, box.maxWidth)),
          ),
        ),
      ),
    );
  }
}

/// Tells how wide its child is, after the frame.
class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({required this.onWidth, required super.child});

  final ValueChanged<double> onWidth;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasured(onWidth);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasured box) =>
      box.onWidth = onWidth;
}

class _RenderMeasured extends RenderProxyBox {
  _RenderMeasured(this.onWidth);

  ValueChanged<double> onWidth;
  double? _told;

  @override
  void performLayout() {
    super.performLayout();
    if (size.width == _told) return;
    final width = _told = size.width;
    WidgetsBinding.instance.addPostFrameCallback((_) => onWidth(width));
  }
}
