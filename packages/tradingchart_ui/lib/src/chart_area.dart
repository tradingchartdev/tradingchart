import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'compare_settings.dart';
import 'context_menu.dart';
import 'drawing_settings.dart';
import 'indicator_settings.dart';

/// A chart with its menus and settings, for a [TradingChartScaffold] that
/// shows several. Needs a [UiTheme] above it.
class ChartArea extends StatefulWidget {
  const ChartArea({
    super.key,
    required this.controller,
    this.registry,
    this.overlay,
    this.title,
    this.autofocus = true,
    this.timeZoneOffset = Duration.zero,
    this.onNeedHistory,
    this.priceFormatter,
    this.timeFormatter,
    this.onDrawingsChanged,
    this.onDrawingPlaced,
    this.onComparedRetry,
    this.onPickBar,
    this.onSettings,
    this.drawingMenu,
    this.chartMenu,
    this.indicatorMenu,
    this.onIndicatorEdit,
    this.clock = DateTime.now,
  });

  /// Its [TradingChartController.onDrawingPlaced] is taken: use
  /// [onDrawingPlaced] here.
  final TradingChartController controller;

  // As in TradingChartScaffold.
  final IndicatorRegistry? registry;
  final Widget? overlay;

  // As in TradingChart.
  final Widget? title;
  final bool autofocus;
  final Duration timeZoneOffset;
  final Future<void> Function(int oldestTime)? onNeedHistory;
  final PriceFormatter? priceFormatter;
  final TimeFormatter? timeFormatter;
  final void Function(DrawingSet drawings)? onDrawingsChanged;

  /// The user has placed a drawing.
  final void Function(Drawing d)? onDrawingPlaced;

  /// As in TradingChart.
  final void Function(String id)? onComparedRetry;
  final void Function(int time)? onPickBar;

  /// As in TradingChartScaffold.
  final VoidCallback? onSettings;
  final DrawingMenuBuilder? drawingMenu;
  final ChartMenuBuilder? chartMenu;
  final IndicatorMenuBuilder? indicatorMenu;
  final VoidCallback? Function(Indicator indicator)? onIndicatorEdit;
  final DateTime Function() clock;

  @override
  State<ChartArea> createState() => _ChartAreaState();
}

class _ChartAreaState extends State<ChartArea> {
  TradingChartController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.onDrawingPlaced = _placed;
  }

  @override
  void didUpdateWidget(ChartArea old) {
    super.didUpdateWidget(old);
    if (old.controller == _c) return;
    _leave(old.controller);
    _c.onDrawingPlaced = _placed;
  }

  @override
  void dispose() {
    _leave(_c);
    super.dispose();
  }

  void _leave(TradingChartController c) {
    if (c.onDrawingPlaced == _placed) c.onDrawingPlaced = null;
  }

  void _placed(Drawing d) {
    widget.onDrawingPlaced?.call(d);
    if (!mounted || _c.drawingTools[d.tool]?.defaultProps['text'] == null) {
      return;
    }
    showDrawingSettings(context,
        controller: _c,
        id: d.id,
        tab: DrawingSettingsTab.text,
        timeZoneOffset: widget.timeZoneOffset);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (_c.maximizedPane == null ||
        e is! KeyDownEvent ||
        e.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    _c.maximizePane(null);
    return KeyEventResult.handled;
  }

  // The chart has the first use of Escape.
  @override
  Widget build(BuildContext context) => Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _key,
      child: _chart(context));

  Widget _chart(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: TradingChart(
            controller: _c,
            title: widget.title,
            autofocus: widget.autofocus,
            fontFamily: DefaultTextStyle.of(context).style.fontFamily,
            timeZoneOffset: widget.timeZoneOffset,
            onNeedHistory: widget.onNeedHistory,
            priceFormatter: widget.priceFormatter,
            timeFormatter: widget.timeFormatter,
            onDrawingsChanged: widget.onDrawingsChanged,
            clock: widget.clock,
            onIndicatorSettings: (id) => showIndicatorSettings(context,
                controller: _c, id: id, registry: widget.registry),
            onIndicatorEdit: widget.onIndicatorEdit,
            onIndicatorMenu: (at, id) => showIndicatorMenu(context,
                controller: _c,
                id: id,
                at: at,
                registry: widget.registry,
                own: widget.indicatorMenu),
            onComparedSettings: (id) =>
                showCompareSettings(context, controller: _c, id: id),
            onSeriesSettings: widget.onSettings,
            onPaneDoubleTap: (id) {
              if (_c.maximizedPane != null) {
                _c.maximizePane(null);
              } else if (_c.panes.panes.length > 1) {
                _c.maximizePane(id);
              }
            },
            onFullScreen: (id) => _c.maximizePane(id, fullScreen: true),
            onDrawingSettings: (id) => showDrawingSettings(context,
                controller: _c, id: id, timeZoneOffset: widget.timeZoneOffset),
            onComparedRetry: widget.onComparedRetry,
            onPickBar: widget.onPickBar,
            onContextMenu: (at, id) {
              final local = (this.context.findRenderObject()! as RenderBox)
                  .globalToLocal(at);
              showChartMenu(context,
                  controller: _c,
                  at: at,
                  drawingId: id,
                  paneId: _c.paneAt(local),
                  price: _c.yToPrice(local.dy),
                  timeZoneOffset: widget.timeZoneOffset,
                  drawingMenu: widget.drawingMenu,
                  chartMenu: widget.chartMenu,
                  onSettings: widget.onSettings);
            },
          ),
        ),
        if (widget.overlay case final overlay?) Positioned.fill(child: overlay),
      ]);
}
