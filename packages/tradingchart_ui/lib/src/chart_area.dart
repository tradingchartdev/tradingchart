import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'compare_settings.dart';
import 'context_menu.dart';
import 'drawing_settings.dart';
import 'icons.dart';
import 'indicator_settings.dart';
import 'ui_select.dart';
import 'ui_theme.dart';

/// A chart with its menus and settings, for a [TradingChartScaffold] that
/// shows several. Needs a [UiTheme] above it.
class ChartArea extends StatefulWidget {
  const ChartArea({
    super.key,
    required this.controller,
    this.registry,
    this.overlay,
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
    this.indicatorMenu,
    this.clock = DateTime.now,
  });

  /// Its [TradingChartController.onDrawingPlaced] is taken: use
  /// [onDrawingPlaced] here.
  final TradingChartController controller;

  // As in TradingChartScaffold.
  final IndicatorRegistry? registry;
  final Widget? overlay;

  // As in TradingChart.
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
  final IndicatorMenuBuilder? indicatorMenu;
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
            onIndicatorMenu: (at, id) => showIndicatorMenu(context,
                controller: _c,
                id: id,
                at: at,
                registry: widget.registry,
                own: widget.indicatorMenu),
            onComparedSettings: (id) =>
                showCompareSettings(context, controller: _c, id: id),
            onSeriesSettings: widget.onSettings,
            onPaneDoubleTap: (id) =>
                _c.maximizePane(_c.maximizedPane == null ? id : null),
            onDrawingSettings: (id) => showDrawingSettings(context,
                controller: _c, id: id, timeZoneOffset: widget.timeZoneOffset),
            onComparedRetry: widget.onComparedRetry,
            onPickBar: widget.onPickBar,
            onContextMenu: (at, id) => showChartMenu(context,
                controller: _c,
                at: at,
                drawingId: id,
                paneId: _c.paneAt(
                    (this.context.findRenderObject()! as RenderBox)
                        .globalToLocal(at)),
                timeZoneOffset: widget.timeZoneOffset,
                drawingMenu: widget.drawingMenu,
                onSettings: widget.onSettings),
          ),
        ),
        if (widget.overlay case final overlay?) Positioned.fill(child: overlay),
        Positioned(
          top: 4,
          right: TradingChart.axisInsets.right + 4,
          child: UiSelect(
            listenable: _c,
            select: () => _c.maximizedPane != null,
            builder: (context, full) => full
                ? UiButton(
                    label: uiTr(context, 'Leave full screen'),
                    icon: UiIcons.restore,
                    onTap: () => _c.maximizePane(null))
                : const SizedBox(),
          ),
        ),
      ]);
}
