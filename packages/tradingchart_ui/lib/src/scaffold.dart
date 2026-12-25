import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'chart_area.dart';
import 'context_menu.dart';
import 'drawing_toolbar.dart';
import 'indicator_picker.dart';
import 'object_tree.dart';
import 'prefs.dart';
import 'style_bar.dart';
import 'tools.dart';
import 'top_bar.dart';
import 'ui_float.dart';
import 'ui_select.dart';
import 'ui_theme.dart';
import 'wheel.dart';

/// A whole trading screen: a top bar, the chart, the drawing tools on the
/// right and room for the app's instrument list on the left. On phones, and
/// where the top bar does not fit, one bar at the bottom has it all. Colours follow the controller's theme.
class TradingChartScaffold extends StatefulWidget {
  const TradingChartScaffold({
    super.key,
    required this.controller,
    this.title = '',
    this.timeframes = const [],
    this.timeframe,
    this.onTimeframe,
    this.timeframeBuilder,
    this.symbolBuilder,
    this.onTitle,
    this.onCompare,
    this.onReplay,
    this.onSettings,
    this.onThemeSwitch,
    this.dark,
    this.leftBuilder,
    this.leftWidth = 260,
    this.overlay,
    this.drawingMenu,
    this.indicatorMenu,
    this.onIndicatorEdit,
    this.bodyBuilder,
    this.families = toolFamilies,
    this.indicators,
    this.indicatorTabs = const [],
    this.indicatorPages = const [],
    this.indicatorBadges = const {},
    this.registry,
    this.prefs = const ChartUiPrefs(),
    this.onPrefsChanged,
    this.translate,
    this.fontFamily,
    this.actions = const [],
    this.homeButton,
    this.timeZoneOffset = Duration.zero,
    this.onNeedHistory,
    this.priceFormatter,
    this.timeFormatter,
    this.onDrawingsChanged,
    this.onDrawingPlaced,
    this.clock = DateTime.now,
  });

  /// The chart the buttons and tools are about. Its
  /// [TradingChartController.onDrawingPlaced] is taken: use [onDrawingPlaced]
  /// here.
  final TradingChartController controller;

  /// The symbol. With [leftBuilder] it is the button for the left panel.
  final String title;

  /// Empty: no timeframe button.
  final List<ChartTimeframe> timeframes;
  final Duration? timeframe;

  /// Load the bars of this timeframe and rebuild with it as [timeframe].
  final ValueChanged<Duration>? onTimeframe;

  /// Your own timeframe buttons, in place of [timeframes].
  final WidgetBuilder? timeframeBuilder;

  /// Your own symbol button in the bottom bar, in place of [title]. `open`
  /// shows the list of [leftBuilder].
  final Widget Function(BuildContext context, VoidCallback open)? symbolBuilder;

  /// Makes [title] a button to find a symbol. The left panel then gets a
  /// button of its own.
  final VoidCallback? onTitle;

  /// The user wants to compare symbols. Null: no button for it.
  final VoidCallback? onCompare;

  /// The user wants a bar replay, or to end it. Null: no button for it.
  final VoidCallback? onReplay;

  /// Opens settings, such as [showChartSettings], from the menu and by a right
  /// click on the chart. Null: no menu item.
  final VoidCallback? onSettings;

  /// The user wants the other look, light or dark. Default: the controller
  /// gets [ChartTheme.light] or [ChartTheme.dark].
  final VoidCallback? onThemeSwitch;

  /// Which one is on. Default: told from the background.
  final bool? dark;

  /// The app's instrument list. `close` hides it on phones, where it lies
  /// over the chart; on wide screens it does nothing. Null: no left panel.
  final Widget Function(BuildContext context, VoidCallback close)? leftBuilder;
  final double leftWidth;

  /// Lies over the chart, such as a message while there are no bars. Where it
  /// is empty the chart gets the touches.
  final Widget? overlay;

  /// The app's own items at the top of a drawing's menu. The chart's right
  /// click and long press use it; give it to your [ChartArea]s with
  /// [bodyBuilder].
  final DrawingMenuBuilder? drawingMenu;

  /// The same for the menu of an indicator.
  final IndicatorMenuBuilder? indicatorMenu;

  /// As [TradingChart.onIndicatorEdit].
  final VoidCallback? Function(Indicator indicator)? onIndicatorEdit;

  /// In place of the chart, such as several [ChartArea]s. What is meant for
  /// the chart alone ([overlay], [onNeedHistory], [clock] and so on) goes to
  /// them. [controller] is then the one the user works with.
  final WidgetBuilder? bodyBuilder;

  /// The drawing toolbar's tools. Add a family for the app's own:
  /// `[...toolFamilies, mine]`.
  final List<ToolFamily> families;

  /// What the indicator picker offers. Default: [builtInIndicators].
  final List<IndicatorEntry>? indicators;

  /// More tabs of the indicator picker, after "Indicators".
  final List<IndicatorTab> indicatorTabs;

  /// Tabs of the indicators that the app fills itself.
  final List<IndicatorPage> indicatorPages;

  /// A short mark after a name in the indicator picker, such as NEW or BETA,
  /// by [IndicatorEntry] id.
  final Map<String, String> indicatorBadges;

  /// For the settings of the app's own indicators:
  /// `IndicatorRegistry({...catalogFactories, 'mine': Mine.fromJson})`.
  final IndicatorRegistry? registry;

  /// Read once, at the start.
  final ChartUiPrefs prefs;

  /// Save them here.
  final ValueChanged<ChartUiPrefs>? onPrefsChanged;

  /// Turns the English labels into the app's language; see
  /// [UiTheme.translate].
  final String Function(String english)? translate;

  /// The font of the screen and its charts; see [UiTheme.fontFamily] and
  /// [TradingChart.fontFamily].
  final String? fontFamily;

  /// The app's own buttons in the top bar; in the menu of the bottom bar.
  final List<Widget> actions;

  /// A button for your app's own page, such as its logo: always in sight at the
  /// end of the drawing toolbar; last in the menu of the bottom bar.
  final Widget? homeButton;

  // As in TradingChart.
  final Duration timeZoneOffset;
  final Future<void> Function(int oldestTime)? onNeedHistory;
  final PriceFormatter? priceFormatter;
  final TimeFormatter? timeFormatter;
  final void Function(DrawingSet drawings)? onDrawingsChanged;

  /// The user has placed a drawing.
  final void Function(Drawing d)? onDrawingPlaced;
  final DateTime Function() clock;

  @override
  State<TradingChartScaffold> createState() => _TradingChartScaffoldState();
}

class _TradingChartScaffoldState extends State<TradingChartScaffold> {
  late final ValueNotifier<ChartUiPrefs> _prefs = ValueNotifier(widget.prefs)
    ..addListener(() => widget.onPrefsChanged?.call(_prefs.value));
  late final ValueNotifier<List<int>> _ownColors =
      ValueNotifier(widget.prefs.ownColors)
        ..addListener(() =>
            _prefs.value = _prefs.value.copyWith(ownColors: _ownColors.value));

  /// They keep the chart and the list when the layout changes.
  final _chart = GlobalKey();
  final _left = GlobalKey();
  final _panels = UiPanels();

  /// The left panel while the bar is at the bottom.
  bool _over = false;

  /// Whether the top bar fits; it finds out while it is laid out.
  bool _fits = true;

  /// Phones, also on their side.
  bool _small(BuildContext context) =>
      uiIsPhone(context) ||
      uiIsTouch && MediaQuery.sizeOf(context).height < 500;
  bool _bottom(BuildContext context) => _small(context) || !_fits;

  TradingChartController get _c => widget.controller;

  /// The screens that keep the browser's own right click menu away.
  static int _screens = 0;

  @override
  void initState() {
    super.initState();
    if (kIsWeb && _screens++ == 0) BrowserContextMenu.disableContextMenu();
  }

  @override
  void didUpdateWidget(TradingChartScaffold old) {
    super.didUpdateWidget(old);
    // With several charts a press can make another one the controller and open
    // its menu, which must stay.
    if (old.controller != _c && widget.bodyBuilder == null) _panels.closeAll();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_bottom(context)) _over = false;
  }

  @override
  void dispose() {
    if (kIsWeb && --_screens == 0) BrowserContextMenu.enableContextMenu();
    _panels.closeAll();
    _ownColors.dispose();
    _prefs.dispose();
    super.dispose();
  }

  void _close() {
    if (_over) setState(() => _over = false);
  }

  void _toggleLeft(BuildContext context) {
    if (_bottom(context)) {
      setState(() => _over = !_over);
    } else {
      _prefs.value = _prefs.value.copyWith(leftOpen: !_prefs.value.leftOpen);
    }
  }

  @override
  Widget build(BuildContext context) => UiSelect(
        listenable: _c,
        select: () => (_c.theme, _full),
        builder: (_, now) => PopScope(
          canPop: !_over && !_full,
          onPopInvokedWithResult: (popped, _) {
            if (popped) return;
            _over ? _close() : _c.maximizePane(null);
          },
          child: UiTheme(
              chart: now.$1,
              translate: widget.translate,
              fontFamily: widget.fontFamily,
              panels: _panels,
              ownColors: _ownColors,
              prefs: _prefs,
              child: Builder(builder: _screen)),
        ),
      );

  /// One pane has the whole screen: no bars and panels.
  bool get _full => _c.fullScreen;

  Widget _screen(BuildContext context) {
    final bottom = _bottom(context);
    final onInstruments =
        widget.leftBuilder == null ? null : () => _toggleLeft(context);
    return ColoredBox(
      color: UiColors.of(context).background,
      child: SafeArea(
        maintainBottomViewPadding: true, // a keyboard must not move the chart
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!_small(context))
            // Out of sight it still finds out whether it fits.
            Offstage(
              offstage: bottom || _full,
              child: ChartTopBar(
                controller: _c,
                prefs: _prefs,
                title: widget.title,
                timeframes: widget.timeframes,
                timeframe: widget.timeframe,
                onTimeframe: widget.onTimeframe,
                timeframeBuilder: widget.timeframeBuilder,
                onTitle: widget.onTitle,
                onCompare: widget.onCompare,
                onReplay: widget.onReplay,
                onSettings: widget.onSettings,
                onThemeSwitch: widget.onThemeSwitch,
                dark: widget.dark,
                onInstruments: onInstruments,
                indicators: widget.indicators,
                indicatorTabs: widget.indicatorTabs,
                indicatorPages: widget.indicatorPages,
                indicatorBadges: widget.indicatorBadges,
                registry: widget.registry,
                actions: widget.actions,
                onFits: (fits) => setState(() {
                  _fits = fits;
                  if (fits) _over = false;
                }),
              ),
            ),
          Expanded(
            child: bottom
                ? _narrowBody(context)
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        if (widget.leftBuilder != null) _wideLeft(context),
                        Expanded(child: _body(context)),
                        if (!_full)
                          DrawingToolbar(
                              controller: _c,
                              prefs: _prefs,
                              families: widget.families,
                              footer: widget.homeButton,
                              onObjectTree: () =>
                                  showObjectTree(context, controller: _c)),
                      ]),
          ),
          if (bottom && !_full)
            ChartBottomBar(
              controller: _c,
              prefs: _prefs,
              title: widget.title,
              timeframes: widget.timeframes,
              timeframe: widget.timeframe,
              onTimeframe: widget.onTimeframe,
              timeframeBuilder: widget.timeframeBuilder,
              symbolBuilder: switch (widget.symbolBuilder) {
                null => null,
                final build => (context) =>
                    build(context, onInstruments ?? () {}),
              },
              onTitle: widget.onTitle,
              onCompare: widget.onCompare,
              onReplay: widget.onReplay,
              onSettings: widget.onSettings,
              onThemeSwitch: widget.onThemeSwitch,
              dark: widget.dark,
              onInstruments: onInstruments,
              indicators: widget.indicators,
              indicatorTabs: widget.indicatorTabs,
              indicatorPages: widget.indicatorPages,
              indicatorBadges: widget.indicatorBadges,
              registry: widget.registry,
              actions: [
                ...widget.actions,
                if (widget.homeButton case final own?) own,
              ],
              families: widget.families,
            ),
        ]),
      ),
    );
  }

  Widget _body(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: widget.bodyBuilder?.call(context) ??
              ChartArea(
                key: _chart,
                controller: _c,
                registry: widget.registry,
                overlay: widget.overlay,
                drawingMenu: widget.drawingMenu,
                indicatorMenu: widget.indicatorMenu,
                onIndicatorEdit: widget.onIndicatorEdit,
                timeZoneOffset: widget.timeZoneOffset,
                onNeedHistory: widget.onNeedHistory,
                priceFormatter: widget.priceFormatter,
                timeFormatter: widget.timeFormatter,
                onDrawingsChanged: widget.onDrawingsChanged,
                onDrawingPlaced: widget.onDrawingPlaced,
                onSettings: widget.onSettings,
                clock: widget.clock,
              ),
        ),
        Positioned.fill(
          child: UiFloat(
            // One of them is empty: placing clears the selection.
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              PlacingBar(controller: _c),
              DrawingStyleBar(
                  controller: _c,
                  timeZoneOffset: widget.timeZoneOffset,
                  drawingMenu: widget.drawingMenu),
            ]),
          ),
        ),
      ]);

  Widget _list() => KeyedSubtree(
      key: _left,
      child:
          Builder(builder: (context) => widget.leftBuilder!(context, _close)));

  Widget _wideLeft(BuildContext context) => UiSelect(
        listenable: _prefs,
        select: () => (_prefs.value.leftOpen, _prefs.value.leftWidth),
        // Closed, the list keeps its state.
        builder: (context, left) {
          final (open, dragged) = left;
          final width =
              dragged == null ? widget.leftWidth : _leftWidth(context, dragged);
          return Offstage(
            offstage: !open || _full,
            child: TickerMode(
              enabled: open && !_full,
              child: Container(
                  width: width,
                  decoration: BoxDecoration(
                      border: Border(
                          right:
                              BorderSide(color: UiColors.of(context).border))),
                  child: Stack(children: [
                    Positioned.fill(child: _list()),
                    Positioned(
                        right: 0,
                        top: 0,
                        bottom: 0,
                        width: uiIsTouch ? 10 : 5,
                        child: _leftEdge(context, width)),
                  ])),
            ),
          );
        },
      );

  static double _leftWidth(BuildContext context, double width) =>
      width.clamp(120, math.max(120, MediaQuery.sizeOf(context).width / 2));

  /// Where the width of the left panel was, and the pointer, when the drag of
  /// its edge began.
  double _widthFrom = 0, _edgeFrom = 0;

  Widget _leftEdge(BuildContext context, double width) {
    void set(double w) => _prefs.value = _prefs.value.copyWith(leftWidth: w);
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        key: const ValueKey('left edge'),
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onHorizontalDragDown: (d) {
          _widthFrom = width;
          _edgeFrom = d.globalPosition.dx;
        },
        onHorizontalDragUpdate: (d) => set(
            _leftWidth(context, _widthFrom + d.globalPosition.dx - _edgeFrom)),
        onDoubleTap: () => set(widget.leftWidth),
      ),
    );
  }

  /// The chart's menus use [context], which outlives this layout.
  Widget _narrowBody(BuildContext context) => LayoutBuilder(
        builder: (_, box) {
          final width = math.min(300.0, box.maxWidth * 0.85);
          final c = UiColors.of(context);
          return ClipRect(
            child: Stack(children: [
              Positioned.fill(child: _body(context)),
              if (_over)
                Positioned.fill(
                  child: Semantics(
                    button: true,
                    label: uiTr(context, 'Close'),
                    onTap: _close,
                    child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _close,
                        child: const ColoredBox(color: Color(0x66000000))),
                  ),
                ),
              if (widget.leftBuilder != null)
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 150),
                  left: _over ? 0 : -width,
                  top: 0,
                  bottom: 0,
                  width: width,
                  child: ExcludeFocus(
                    excluding: !_over,
                    child: ExcludeSemantics(
                      excluding: !_over,
                      child: TickerMode(
                          enabled: _over,
                          child: AtBottom(
                              child:
                                  ColoredBox(color: c.panel, child: _list()))),
                    ),
                  ),
                ),
            ]),
          );
        },
      );
}
