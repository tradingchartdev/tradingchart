import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'context_menu.dart';
import 'drawing_settings.dart';
import 'drawing_toolbar.dart';
import 'indicator_picker.dart';
import 'indicator_settings.dart';
import 'object_tree.dart';
import 'prefs.dart';
import 'style_bar.dart';
import 'tools.dart';
import 'top_bar.dart';
import 'ui_float.dart';
import 'ui_select.dart';
import 'ui_theme.dart';

/// A whole trading screen: a top bar, the chart, the drawing tools on the
/// right (at the bottom on phones) and room for the app's instrument list on
/// the left. Colours follow the controller's theme.
class TradingChartScaffold extends StatefulWidget {
  const TradingChartScaffold({
    super.key,
    required this.controller,
    this.title = '',
    this.timeframes = const [],
    this.timeframe,
    this.onTimeframe,
    this.timeframeBuilder,
    this.onTitle,
    this.leftBuilder,
    this.leftWidth = 260,
    this.overlay,
    this.families = toolFamilies,
    this.indicators,
    this.registry,
    this.prefs = const ChartUiPrefs(),
    this.onPrefsChanged,
    this.translate,
    this.actions = const [],
    this.timeZoneOffset = Duration.zero,
    this.onNeedHistory,
    this.priceFormatter,
    this.timeFormatter,
    this.onDrawingsChanged,
    this.onDrawingPlaced,
    this.clock = DateTime.now,
  });

  /// The scaffold takes its [TradingChartController.onDrawingPlaced]: use
  /// [onDrawingPlaced] here.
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

  /// Makes [title] a button to find a symbol. The left panel then gets a
  /// button of its own.
  final VoidCallback? onTitle;

  /// The app's instrument list. `close` hides it on phones, where it lies
  /// over the chart; on wide screens it does nothing. Null: no left panel.
  final Widget Function(BuildContext context, VoidCallback close)? leftBuilder;
  final double leftWidth;

  /// Lies over the chart, such as a message while there are no bars. Where it
  /// is empty the chart gets the touches.
  final Widget? overlay;

  /// The drawing toolbar's tools. Add a family for the app's own:
  /// `[...toolFamilies, mine]`.
  final List<ToolFamily> families;

  /// What the indicator picker offers. Default: [builtInIndicators].
  final List<IndicatorEntry>? indicators;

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

  /// The app's own buttons in the top bar.
  final List<Widget> actions;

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

  /// They keep the chart and the list when the layout changes.
  final _chart = GlobalKey();
  final _left = GlobalKey();
  final _panels = UiPanels();

  /// The left panel on phones.
  bool _over = false;

  TradingChartController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.onDrawingPlaced = _placed;
  }

  @override
  void didUpdateWidget(TradingChartScaffold old) {
    super.didUpdateWidget(old);
    if (old.controller != _c) {
      if (old.controller.onDrawingPlaced == _placed) {
        old.controller.onDrawingPlaced = null;
      }
      _c.onDrawingPlaced = _placed;
      _panels.closeAll();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!uiIsPhone(context)) _over = false;
  }

  @override
  void dispose() {
    if (_c.onDrawingPlaced == _placed) _c.onDrawingPlaced = null;
    _panels.closeAll();
    _prefs.dispose();
    super.dispose();
  }

  void _placed(Drawing d) {
    widget.onDrawingPlaced?.call(d);
    final context = _chart.currentContext;
    if (context == null ||
        _c.drawingTools[d.tool]?.defaultProps['text'] == null) {
      return;
    }
    showDrawingSettings(context,
        controller: _c,
        id: d.id,
        tab: DrawingSettingsTab.text,
        timeZoneOffset: widget.timeZoneOffset);
  }

  void _close() {
    if (_over) setState(() => _over = false);
  }

  void _toggleLeft(BuildContext context) {
    if (uiIsPhone(context)) {
      setState(() => _over = !_over);
    } else {
      _prefs.value = _prefs.value.copyWith(leftOpen: !_prefs.value.leftOpen);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_over,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _close();
        },
        child: UiSelect(
          listenable: _c,
          select: () => _c.theme,
          builder: (_, theme) => UiTheme(
              chart: theme,
              translate: widget.translate,
              panels: _panels,
              child: Builder(builder: _screen)),
        ),
      );

  Widget _screen(BuildContext context) {
    final phone = uiIsPhone(context);
    final tools = DrawingToolbar(
        controller: _c,
        prefs: _prefs,
        families: widget.families,
        axis: phone ? Axis.horizontal : Axis.vertical,
        onObjectTree: () => showObjectTree(context, controller: _c));
    return ColoredBox(
      color: UiColors.of(context).background,
      child: SafeArea(
        maintainBottomViewPadding: true, // a keyboard must not move the chart
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ChartTopBar(
            controller: _c,
            prefs: _prefs,
            title: widget.title,
            timeframes: widget.timeframes,
            timeframe: widget.timeframe,
            onTimeframe: widget.onTimeframe,
            timeframeBuilder: widget.timeframeBuilder,
            onTitle: widget.onTitle,
            onInstruments:
                widget.leftBuilder == null ? null : () => _toggleLeft(context),
            indicators: widget.indicators,
            actions: widget.actions,
          ),
          Expanded(
            child: phone
                ? _phoneBody(context)
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        if (widget.leftBuilder != null) _wideLeft(context),
                        Expanded(child: _chartArea(context)),
                        tools,
                      ]),
          ),
          if (phone) tools,
        ]),
      ),
    );
  }

  Widget _chartArea(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: TradingChart(
            key: _chart,
            controller: _c,
            autofocus: true,
            timeZoneOffset: widget.timeZoneOffset,
            onNeedHistory: widget.onNeedHistory,
            priceFormatter: widget.priceFormatter,
            timeFormatter: widget.timeFormatter,
            onDrawingsChanged: widget.onDrawingsChanged,
            clock: widget.clock,
            onIndicatorSettings: (id) => showIndicatorSettings(context,
                controller: _c, id: id, registry: widget.registry),
            onContextMenu: (at, id) => showChartMenu(context,
                controller: _c,
                at: at,
                drawingId: id,
                timeZoneOffset: widget.timeZoneOffset),
          ),
        ),
        if (widget.overlay case final overlay?) Positioned.fill(child: overlay),
        Positioned.fill(
          child: UiFloat(
            // One of them is empty: placing clears the selection.
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              PlacingBar(controller: _c),
              DrawingStyleBar(
                  controller: _c, timeZoneOffset: widget.timeZoneOffset),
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
        select: () => _prefs.value.leftOpen,
        // Closed, the list keeps its state.
        builder: (context, open) => Offstage(
          offstage: !open,
          child: TickerMode(
            enabled: open,
            child: Container(
                width: widget.leftWidth,
                decoration: BoxDecoration(
                    border: Border(
                        right: BorderSide(color: UiColors.of(context).border))),
                child: _list()),
          ),
        ),
      );

  /// The chart's menus use [context], which outlives the phone layout.
  Widget _phoneBody(BuildContext context) => LayoutBuilder(
        builder: (_, box) {
          final width = math.min(300.0, box.maxWidth * 0.85);
          final c = UiColors.of(context);
          return ClipRect(
            child: Stack(children: [
              Positioned.fill(child: _chartArea(context)),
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
                          child: ColoredBox(color: c.panel, child: _list())),
                    ),
                  ),
                ),
            ]),
          );
        },
      );
}
