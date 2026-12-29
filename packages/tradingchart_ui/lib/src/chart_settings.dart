import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'chart_types.dart';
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
  final before = controller.theme, size = controller.brickSize;
  final ok = await showUiPanel<bool>(context,
      width: 340,
      builder: (_) => _Settings(
          controller: controller,
          defaults: defaults,
          timeZone: timeZone,
          onTimeZone: onTimeZone));
  // The screen may be gone, and the controller with it.
  if (ok ?? false || !context.mounted) return;
  controller
    ..theme = before
    ..brickSize = size;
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
    widget.controller.brickSize = null;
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
          select: () => (_t, widget.controller.brickSizeInUse),
          builder: (context, look) => Column(
              key: ValueKey((_tab, _resets)),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                ...switch (_tab) {
                  0 => _symbol(context, _t),
                  1 => _canvas(_t),
                  2 => _scales(context, _t),
                  _ => _legend(_t),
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

  /// Each chart type has a style of its own.
  ChartType get _type => widget.controller.chartType;

  void _style(SeriesStyle Function(SeriesStyle s) change) =>
      _set(_t.withStyle(_type, change(_t.styleOf(_type))));

  List<Widget> _symbol(BuildContext context, ChartTheme theme) {
    final t = theme.forType(_type), s = theme.styleOf(_type);

    /// A part with its colours for up and down, and a switch when [on] is given.
    Widget pair(String name, int up, int down,
        SeriesStyle Function(SeriesStyle s, int? up, int? down) change,
        {bool? on, SeriesStyle Function(SeriesStyle s, bool v)? turn}) {
      final colors = [
        UiColorButton(
            label: 'Up ${name.toLowerCase()}',
            color: up,
            onChanged: (c) => _style((s) => change(s, c, null))),
        const SizedBox(width: 4),
        UiColorButton(
            label: 'Down ${name.toLowerCase()}',
            color: down,
            onChanged: (c) => _style((s) => change(s, null, c))),
      ];
      return Row(children: [
        Expanded(
            child: on == null
                ? Text(uiTr(context, name))
                : UiToggle(
                    label: name,
                    value: on,
                    onChanged: (v) => _style((s) => turn!(s, v)))),
        const SizedBox(width: 12),
        ...colors,
      ]);
    }

    SeriesStyle upDown(SeriesStyle s, int? up, int? down) =>
        s.copyWith(upColor: up, downColor: down);
    SeriesStyle wicks(SeriesStyle s, int? up, int? down) =>
        s.copyWith(upWickColor: up, downWickColor: down);
    final byPrevious = UiToggle(
        label: 'Colour by previous close',
        value: s.byPreviousClose,
        onChanged: (v) => _style((s) => s.copyWith(byPreviousClose: v)));
    final line = _color(
        'Line', t.lineColor, (c) => _style((s) => s.copyWith(lineColor: c)));
    final width = UiField('Line width',
        child: UiWidthPicker(
            value: t.lineWidth,
            onChanged: (v) => _style((s) => s.copyWith(lineWidth: v))));

    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(uiTr(context, chartTypes[_type]!.$1),
            style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      ...switch (_type) {
        ChartType.candles ||
        ChartType.heikinAshi ||
        ChartType.renko ||
        ChartType.range =>
          [
            if (_type.isBricks) ..._bricks() else byPrevious,
            pair('Body', t.upColor, t.downColor, upDown,
                on: s.body, turn: (s, v) => s.copyWith(body: v)),
            pair(
                'Borders',
                s.upBorderColor ?? t.upColor,
                s.downBorderColor ?? t.downColor,
                // A colour is chosen to be seen.
                (s, up, down) => s.copyWith(
                    borders: true, upBorderColor: up, downBorderColor: down),
                on: s.borders,
                turn: (s, v) => s.copyWith(borders: v)),
            pair('Wick', t.upWickColor, t.downWickColor, wicks,
                on: s.wick, turn: (s, v) => s.copyWith(wick: v)),
          ],
        ChartType.hollowCandles => [
            pair('Body', t.upColor, t.downColor, upDown),
            pair('Wick', t.upWickColor, t.downWickColor, wicks),
          ],
        ChartType.bars => [
            byPrevious,
            UiToggle(
                label: 'HLC bars',
                value: s.hlc,
                onChanged: (v) => _style((s) => s.copyWith(hlc: v))),
            UiToggle(
                label: 'Thin bars',
                value: s.thin,
                onChanged: (v) => _style((s) => s.copyWith(thin: v))),
            pair('Colour', t.upColor, t.downColor, upDown),
          ],
        ChartType.columns => [
            pair('Colour', t.upColor, t.downColor, upDown),
          ],
        ChartType.baseline => [
            // The theme can have lines here unlike its bars.
            pair('Colour', t.baselineUpLineColor, t.baselineDownLineColor,
                upDown),
            width,
          ],
        ChartType.hlcArea => [
            pair('Colour', t.upColor, t.downColor, upDown),
            line,
            width,
          ],
        ChartType.highLow => [line],
        ChartType.line ||
        ChartType.lineWithMarkers ||
        ChartType.stepLine ||
        ChartType.area =>
          [line, width],
      },
    ];
  }

  List<Widget> _bricks() {
    final c = widget.controller, pip = c.pip ?? 1;
    final size = c.brickSizeInUse ?? pip;
    return [
      UiToggle(
          label: 'Automatic size',
          value: c.brickSize == null,
          onChanged: (v) => setState(() => c.brickSize = v ? null : size)),
      UiNumberField(
          label: c.pip == null ? 'Size' : 'Size in pips',
          value: double.parse((size / pip).toStringAsPrecision(6)),
          min: 1e-9,
          onChanged: (v) => setState(() => c.brickSize = v * pip)),
    ];
  }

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
        UiToggle(
            label: 'Events',
            value: t.showEvents,
            onChanged: (v) => _set(_t.copyWith(showEvents: v))),
        UiToggle(
            label: 'Ask line and spread',
            value: t.showSpread,
            onChanged: (v) => _set(_t.copyWith(showSpread: v))),
        UiField('Ask line',
            child: UiColorButton(
                label: 'Ask line',
                color: t.askColor,
                onChanged: (c) => _set(_t.copyWith(askColor: c)),
                width: t.askWidth,
                onWidth: (v) => _set(_t.copyWith(askWidth: v)),
                dash: t.askDash,
                onDash: (v) => _set(_t.copyWith(askDash: v)))),
        UiField('Bid line',
            child: UiColorButton(
                label: 'Bid line',
                color: t.bidColor ??
                    t.forType(widget.controller.chartType).upColor,
                onChanged: (c) => _set(_t.copyWith(bidColor: c)),
                width: t.bidWidth,
                onWidth: (v) => _set(_t.copyWith(bidWidth: v)),
                dash: t.bidDash,
                onDash: (v) => _set(_t.copyWith(bidDash: v)))),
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
                            UiMenuItem(timeZoneName(z, DateTime.now()),
                                translated: _isOffset(z),
                                checked: z == zone,
                                onTap: () => _setZone(z)),
                        ]),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(_isOffset(zone)
                            ? timeZoneName(zone, DateTime.now())
                            : uiTr(context, zone)))),
              )),
      ];

  /// Not a word to translate.
  static bool _isOffset(String zone) =>
      zone.startsWith('UTC') || zone.contains('/');

  List<Widget> _legend(ChartTheme t) => [
        UiToggle(
            label: 'Symbol',
            value: t.showTitle,
            onChanged: (v) => _set(_t.copyWith(showTitle: v))),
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
