import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'color_picker.dart';
import 'fields.dart';
import 'panel.dart';
import 'time_zones.dart';
import 'ui_select.dart';
import 'ui_theme.dart';

/// Opens the settings of the chart's look: its [ChartTheme]. Changes show at
/// once; OK keeps them, any other way out takes them back. [defaults] is what
/// "Reset to default" brings.
///
/// [timeZone] is the chosen one of [chartTimeZones], and [onTimeZone] hears of
/// another: rebuild the chart with [timeZoneOf] it. Null: no time zone here.
Future<void> showChartSettings(BuildContext context,
    {required TradingChartController controller,
    ChartTheme defaults = ChartTheme.dark,
    String? timeZone,
    ValueChanged<String>? onTimeZone}) async {
  final before = controller.theme;
  final ok = await showUiPanel<bool>(context,
      width: 340,
      builder: (_) => _Settings(
          controller: controller,
          defaults: defaults,
          timeZone: timeZone,
          onTimeZone: onTimeZone));
  // The screen may be gone, and the controller with it.
  if (ok ?? false || !context.mounted) return;
  controller.theme = before;
  if (timeZone != null) onTimeZone?.call(timeZone);
}

class _Settings extends StatefulWidget {
  const _Settings(
      {required this.controller,
      required this.defaults,
      required this.timeZone,
      required this.onTimeZone});

  final TradingChartController controller;
  final ChartTheme defaults;
  final String? timeZone;
  final ValueChanged<String>? onTimeZone;

  @override
  State<_Settings> createState() => _SettingsState();
}

class _SettingsState extends State<_Settings> {
  static const _tabs = ['Symbol', 'Canvas', 'Scales', 'Legend'];

  int _tab = 0;
  late String? _zone = widget.timeZone;

  /// Fields show the new values after a reset, also a focused one.
  int _resets = 0;

  /// The pickers outlive a build: always the look of now.
  ChartTheme get _t => widget.controller.theme;
  void _set(ChartTheme next) => widget.controller.theme = next;

  void _setZone(String zone) {
    setState(() => _zone = zone);
    widget.onTimeZone?.call(zone);
  }

  void _reset() {
    setState(() => _resets++);
    _set(widget.defaults);
    if (_zone != null) _setZone(chartTimeZones.first);
  }

  @override
  Widget build(BuildContext context) => UiPanelBody(
        title: 'Settings',
        header: UiTabs(
            labels: _tabs,
            index: _tab,
            onChanged: (i) => setState(() => _tab = i)),
        actions: [
          UiButton(
              label: 'Cancel',
              showLabel: true,
              onTap: () => Navigator.pop(context)),
          UiButton(
              label: 'OK',
              showLabel: true,
              primary: true,
              onTap: () => Navigator.pop(context, true)),
        ],
        child: UiSelect(
          listenable: widget.controller,
          select: () => _t,
          builder: (context, t) => Column(
              key: ValueKey((_tab, _resets)),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                ...switch (_tab) {
                  0 => _symbol(t),
                  1 => _canvas(t),
                  2 => _scales(context, t),
                  _ => _legend(t),
                },
                const SizedBox(height: 8),
                // Not an action: with little room those are in the title.
                Align(
                  alignment: Alignment.centerLeft,
                  child: UiButton(
                      label: 'Reset to default',
                      showLabel: true,
                      onTap: _reset),
                ),
              ]),
        ),
      );

  Widget _color(String label, int color, ValueChanged<int> onChanged) =>
      UiField(label,
          child:
              UiColorButton(label: label, color: color, onChanged: onChanged));

  List<Widget> _symbol(ChartTheme t) => [
        _color('Up body', t.upColor, (c) => _set(_withUp(_t, c))),
        _color('Down body', t.downColor, (c) => _set(_withDown(_t, c))),
        _color(
            'Up wick', t.upWickColor, (c) => _set(_t.copyWith(upWickColor: c))),
        _color('Down wick', t.downWickColor,
            (c) => _set(_t.copyWith(downWickColor: c))),
        _color('Line', t.lineColor, (c) => _set(_withLine(_t, c))),
        UiField('Line width',
            child: UiWidthPicker(
                value: t.lineWidth,
                onChanged: (v) => _set(_t.copyWith(lineWidth: v)))),
      ];

  List<Widget> _canvas(ChartTheme t) => [
        // Nothing lies behind the chart.
        _color('Background', t.background,
            (c) => _set(_t.copyWith(background: c | 0xFF000000))),
        UiToggle(
            label: 'Grid lines',
            value: t.showGrid,
            onChanged: (v) => _set(_t.copyWith(showGrid: v))),
        _color('Grid colour', t.grid, (c) => _set(_t.copyWith(grid: c))),
        UiToggle(
            label: 'Period separator',
            value: t.showPeriods,
            onChanged: (v) => _set(_t.copyWith(showPeriods: v))),
        UiField('Separator line',
            child: UiColorButton(
                label: 'Separator line',
                color: t.periodColor,
                onChanged: (c) => _set(_t.copyWith(periodColor: c)),
                width: t.periodWidth,
                onWidth: (v) => _set(_t.copyWith(periodWidth: v)),
                dash: t.periodDash,
                onDash: (v) => _set(_t.copyWith(periodDash: v)))),
        _color('Crosshair', t.crosshairColor,
            (c) => _set(_t.copyWith(crosshairColor: c))),
        _color('Text colour', t.text, (c) => _set(_t.copyWith(text: c))),
        UiNumberField(
            label: 'Text size',
            value: t.textSize,
            min: 6,
            max: 40,
            onChanged: (v) => _set(_t.copyWith(textSize: v))),
      ];

  List<Widget> _scales(BuildContext context, ChartTheme t) => [
        UiToggle(
            label: 'Price line',
            value: t.showPriceLine,
            onChanged: (v) => _set(_t.copyWith(showPriceLine: v))),
        UiToggle(
            label: 'Countdown',
            value: t.showCountdown,
            onChanged: (v) => _set(_t.copyWith(showCountdown: v))),
        if (_zone case final zone?)
          UiField('Time zone',
              child: Builder(
                builder: (context) => UiButton(
                    label: 'Time zone',
                    onTap: () => showUiMenu(context, items: [
                          for (final z in chartTimeZones)
                            UiMenuItem(z,
                                translated: _isOffset(z),
                                checked: z == zone,
                                onTap: () => _setZone(z)),
                        ]),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                            _isOffset(zone) ? zone : uiTr(context, zone)))),
              )),
      ];

  static bool _isOffset(String zone) => zone.startsWith('UTC');

  List<Widget> _legend(ChartTheme t) => [
        UiToggle(
            label: 'Open, high, low, close',
            value: t.showOhlc,
            onChanged: (v) => _set(_t.copyWith(showOhlc: v))),
        UiToggle(
            label: 'Change',
            value: t.showChange,
            onChanged: (v) => _set(_t.copyWith(showChange: v))),
        UiToggle(
            label: 'Indicator values',
            value: t.showIndicatorValues,
            onChanged: (v) => _set(_t.copyWith(showIndicatorValues: v))),
      ];
}

// The fills of the area types follow their lines, each with its own opacity.

int _tint(int color, int keep) => (keep & 0xFF000000) | (color & 0x00FFFFFF);

ChartTheme _withLine(ChartTheme t, int c) => t.copyWith(
    lineColor: c,
    areaTopColor: _tint(c, t.areaTopColor),
    areaBottomColor: _tint(c, t.areaBottomColor));

ChartTheme _withUp(ChartTheme t, int c) => t.copyWith(
    upColor: c,
    baselineUpLineColor: c,
    baselineUpFillColor: _tint(c, t.baselineUpFillColor),
    hlcUpFillColor: _tint(c, t.hlcUpFillColor));

ChartTheme _withDown(ChartTheme t, int c) => t.copyWith(
    downColor: c,
    baselineDownLineColor: c,
    baselineDownFillColor: _tint(c, t.baselineDownFillColor),
    hlcDownFillColor: _tint(c, t.hlcDownFillColor));
