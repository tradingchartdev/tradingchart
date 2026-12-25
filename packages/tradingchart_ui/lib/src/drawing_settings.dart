import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'color_picker.dart';
import 'fields.dart';
import 'icons.dart';
import 'live_drawing.dart';
import 'panel.dart';
import 'style_bar.dart';
import 'style_parts.dart';
import 'tools.dart';
import 'ui_theme.dart';
import 'visible_on.dart';

/// Pages of the drawing settings. A drawing shows those that fit its tool.
enum DrawingSettingsTab {
  style('Style'),
  text('Text'),
  levels('Levels'),
  options('Options'),
  coordinates('Coordinates'),
  visibility('Visibility');

  const DrawingSettingsTab(this.label);

  final String label;
}

/// Opens the settings of drawing [id], on [tab] if it has that page. Changes
/// show at once; OK keeps them as one undo step, any other way out takes them
/// back. [timeZoneOffset] is the chart's.
Future<void> showDrawingSettings(
  BuildContext context, {
  required TradingChartController controller,
  required String id,
  DrawingSettingsTab? tab,
  Duration timeZoneOffset = Duration.zero,
}) async {
  if (controller.drawings.value.byId(id) == null) return;
  final epoch = controller.drawingsEpoch;
  controller.beginDrag();
  final ok = await showUiPanel<bool>(
    context,
    width: 360,
    builder: (_) => LiveDrawing(
      controller: controller,
      id: id,
      builder: (_, d) => _Settings(
          controller: controller, drawing: d, tab: tab, offset: timeZoneOffset),
    ),
  );
  if (controller.drawingsEpoch != epoch) return;
  ok ?? false ? controller.endDrag() : controller.cancelDrag();
}

class _Settings extends StatefulWidget {
  const _Settings(
      {required this.controller,
      required this.drawing,
      required this.tab,
      required this.offset});

  final TradingChartController controller;
  final Drawing drawing;
  final DrawingSettingsTab? tab;
  final Duration offset;

  @override
  State<_Settings> createState() => _SettingsState();
}

class _SettingsState extends State<_Settings> {
  Drawing get _d => widget.drawing;
  late final DrawingTool? _tool = widget.controller.drawingTools[_d.tool];

  /// Worked out once: it draws the tool several times.
  late final Set<StylePart> _parts = switch (_tool) {
    final tool? => stylePartsOf(tool, _d, widget.controller.bars),
    null => const {},
  };

  /// The tool's own settings, with their defaults.
  late final Map<String, Object?> _defaults = _tool?.defaultProps ?? const {};
  late final List<String> _options = [
    for (final MapEntry(:key, :value) in _defaults.entries)
      if (key != 'text' && (value is bool || value is num || _isIcon(key))) key
  ];

  bool _isIcon(String key) => _d.tool == iconTool.type && key == 'name';

  late final List<DrawingSettingsTab> _tabs = [
    if (_parts.isNotEmpty) DrawingSettingsTab.style,
    if (_defaults['text'] is String) DrawingSettingsTab.text,
    if (_defaults['levels'] is List) DrawingSettingsTab.levels,
    if (_options.isNotEmpty) DrawingSettingsTab.options,
    // A freehand stroke has hundreds of points.
    if (_tool?.placement == ToolPlacement.clicks)
      DrawingSettingsTab.coordinates,
    DrawingSettingsTab.visibility,
  ];
  late DrawingSettingsTab _tab =
      _tabs.contains(widget.tab) ? widget.tab! : _tabs.first;

  void _change(Drawing next) => widget.controller
    ..beginDrag() // does nothing unless the app ended ours
    ..dragDrawing(next);

  void _style(DrawingStyle s) => _change(_d.copyWith(style: s));

  void _prop(String key, Object? value) =>
      _change(_d.copyWith(props: {..._d.props, key: value}));

  @override
  Widget build(BuildContext context) => UiPanelBody(
        title: toolName(_d.tool),
        header: UiTabs(
            labels: [for (final t in _tabs) t.label],
            index: _tabs.indexOf(_tab),
            onChanged: (i) => setState(() => _tab = _tabs[i])),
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
        child: Column(
            key: ValueKey(_tab),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: switch (_tab) {
              DrawingSettingsTab.style => _stylePage(),
              DrawingSettingsTab.text => [
                  UiTextField(
                      label: 'Text',
                      initial: textProp(_d, 'text', ''),
                      lines: 4,
                      autofocus: true,
                      selectAll: true,
                      onChanged: (s) => _prop('text', s)),
                ],
              DrawingSettingsTab.levels => _levelsPage(),
              DrawingSettingsTab.options => _optionsPage(),
              DrawingSettingsTab.coordinates => _coordinatesPage(),
              DrawingSettingsTab.visibility => _visibilityPage(),
            }),
      );

  Widget _colorButton(String label, int color, ValueChanged<int> onChanged) =>
      UiColorButton(
          label: label,
          color: color,
          wrap: (panel) => LiveDrawing(
              controller: widget.controller,
              id: _d.id,
              builder: (_, __) => panel),
          onChanged: onChanged);

  List<Widget> _stylePage() {
    final s = _d.style;
    Widget color(String label, int color, ValueChanged<int> onChanged) =>
        UiField(label, child: _colorButton(label, color, onChanged));
    return [
      if (_parts.contains(StylePart.line))
        color('Line colour', s.lineColor,
            (v) => _style(_d.style.copyWith(lineColor: v))),
      if (_parts.contains(StylePart.fill))
        color('Fill colour', s.fillColor,
            (v) => _style(_d.style.copyWith(fillColor: v))),
      if (_parts.contains(StylePart.text))
        color('Text colour', s.textColor,
            (v) => _style(_d.style.copyWith(textColor: v))),
      if (_parts.contains(StylePart.textSize))
        UiNumberField(
            label: 'Text size',
            value: s.textSize,
            min: 6,
            max: 96,
            onChanged: (v) => _style(_d.style.copyWith(textSize: v))),
      if (_parts.contains(StylePart.stroke)) ...[
        const SizedBox(height: 8),
        StrokeFields(
            style: s, thick: isThick(widget.controller, _d), onChanged: _style),
      ],
      if (_parts.contains(StylePart.extend)) ...[
        UiToggle(
            label: 'Extend the start',
            value: s.extendStart,
            onChanged: (v) => _style(s.copyWith(extendStart: v))),
        UiToggle(
            label: 'Extend the end',
            value: s.extendEnd,
            onChanged: (v) => _style(s.copyWith(extendEnd: v))),
      ],
    ];
  }

  static const _maxLevels = 30;

  /// The rows [levelsProp] reads: `[value, colour, shown]`.
  List<(double, int, bool)> _levels() {
    final rows = _d.props['levels'];
    return [
      for (final r in (rows is List ? rows : _defaults['levels']! as List))
        if (r case [final num v, final int color, final bool shown]
            when v.isFinite)
          (v.toDouble(), color, shown)
    ].take(_maxLevels).toList();
  }

  void _setLevels(List<(double, int, bool)> rows) => _prop('levels', [
        for (final (v, color, shown) in rows) [v, color, shown]
      ]);

  /// The picker outlives this build: [change] gets the row as it is then.
  void _setLevel(
      int i, (double, int, bool) Function(double, int, bool) change) {
    final rows = _levels();
    final (v, color, shown) = rows[i];
    _setLevels(rows..[i] = change(v, color, shown));
  }

  List<Widget> _levelsPage() {
    final rows = _levels();
    return [
      for (final (i, (value, color, shown)) in rows.indexed)
        Row(children: [
          UiButton(
              label: '${shown ? 'Hide' : 'Show'} level ${i + 1}',
              icon: shown ? UiIcons.eye : UiIcons.eyeOff,
              onTap: () => _setLevel(i, (v, c, s) => (v, c, !s))),
          Expanded(
            child: UiValueField(
                label: 'Level ${i + 1}',
                text: numberText(value),
                keyboardType: numberKeyboard,
                apply: (s) {
                  final v = parseNumber(s);
                  if (v == null) return false;
                  _setLevel(i, (_, c, shown) => (v, c, shown));
                  return true;
                }),
          ),
          const SizedBox(width: 4),
          _colorButton('Colour of level ${i + 1}', color,
              (c) => _setLevel(i, (v, _, s) => (v, c, s))),
          UiButton(
              label: 'Delete level ${i + 1}',
              icon: UiIcons.close,
              onTap: () {
                // The rows move up: a focused field would keep its text.
                FocusManager.instance.primaryFocus?.unfocus();
                _setLevels(_levels()..removeAt(i));
              }),
        ]),
      Align(
        alignment: Alignment.centerLeft,
        child: UiButton(
            label: 'Add level',
            icon: UiIcons.plus,
            showLabel: true,
            onTap: rows.length >= _maxLevels
                ? null
                : () => _setLevels([
                      ...rows,
                      rows.isEmpty
                          ? (1, _d.style.lineColor, true)
                          : (rows.last.$1 + 1, rows.last.$2, true)
                    ])),
      ),
    ];
  }

  static const _optionNames = {
    'info': 'Always show price, pips and bars',
    'account': 'Account size',
    'risk': 'Risk (%)',
    'size': 'Size',
    'fullCircles': 'Full circles',
    'counterclockwise': 'Counterclockwise',
  };

  List<Widget> _optionsPage() => [
        for (final key in _options)
          switch (_defaults[key]) {
            final bool on => UiToggle(
                label: _optionNames[key] ?? key,
                value: boolProp(_d, key, on),
                onChanged: (v) => _prop(key, v)),
            final num n => UiNumberField(
                label: _optionNames[key] ?? key,
                value: numProp(_d, key, n.toDouble()),
                // Only our own options are known to be sizes and amounts.
                min: _optionNames.containsKey(key) ? 0 : null,
                onChanged: (v) => _prop(key, v)),
            _ => _icons(key),
          }
      ];

  Widget _icons(String key) => Wrap(children: [
        for (final name in iconNames)
          UiButton(
              label: name,
              selected: textProp(_d, key, '') == name,
              onTap: () => _prop(key, name),
              child: DrawingToolIcon(
                  tool: _iconNamed(name),
                  size: 24,
                  color: (textProp(_d, key, '') == name
                          ? UiColors.of(context).accent
                          : UiColors.of(context).text)
                      .toARGB32())),
      ]);

  void _anchor(int i, Anchor Function(Anchor) change) =>
      _change(_d.copyWith(anchors: [
        for (final (k, a) in _d.anchors.indexed) k == i ? change(a) : a
      ]));

  List<Widget> _coordinatesPage() {
    final fixed = _tool?.paneFixed ?? false;
    return [
      for (final (i, a) in _d.anchors.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(
              flex: 3,
              child: fixed
                  ? _share('Left ${i + 1} (%)', a.time,
                      (v) => _anchor(i, (a) => (time: v, price: a.price)))
                  : _labelled(
                      'Time ${i + 1}',
                      UiValueField(
                          label: 'Time ${i + 1}',
                          text: timeText(
                              a.time,
                              offsetOn(
                                  widget.controller, a.time, widget.offset)),
                          keyboardType: TextInputType.datetime,
                          apply: (s) {
                            final t = parseTimeOn(
                                widget.controller, s, widget.offset);
                            if (t == null) return false;
                            _anchor(i, (a) => (time: t, price: a.price));
                            return true;
                          })),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: fixed
                  ? _share('Top ${i + 1} (%)', a.price,
                      (v) => _anchor(i, (a) => (time: a.time, price: v)))
                  : _labelled(
                      'Price ${i + 1}',
                      UiValueField(
                          label: 'Price ${i + 1}',
                          text: numberText(a.price),
                          keyboardType: numberKeyboard,
                          apply: (s) {
                            final v = parseNumber(s);
                            if (v == null) return false;
                            _anchor(i, (a) => (time: a.time, price: v));
                            return true;
                          })),
            ),
          ]),
        ),
    ];
  }

  Widget _labelled(String label, Widget field) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(uiTr(context, label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: UiColors.of(context).faint)),
            const SizedBox(height: 2),
            field,
          ]);

  Widget _share(String label, double value, ValueChanged<double> onChanged) =>
      _labelled(
          label,
          UiValueField(
              label: label,
              text: numberText(value * 100),
              keyboardType: numberKeyboard,
              apply: (s) {
                final v = parseNumber(s);
                if (v == null || v < 0 || v > 100) return false;
                onChanged(v / 100);
                return true;
              }));

  void _show(List<TimeframeRange> on) =>
      _change(_d.copyWith(visibleOn: [...on]));

  List<Widget> _visibilityPage() {
    final on = _d.visibleOn;
    return [
      UiToggle(
          label: 'All timeframes',
          value: on.isEmpty,
          onChanged: (all) => _show(all
              ? const []
              : [
                  for (final MapEntry(key: u, value: (_, max))
                      in intervalUnits.entries)
                    TimeframeRange(u, 1, max)
                ])),
      if (on.isNotEmpty)
        for (final MapEntry(key: unit, value: (name, max))
            in intervalUnits.entries)
          _unitRow(unit, name, max, on.where((r) => r.unit == unit).toList()),
    ];
  }

  Widget _unitRow(
      TimeframeUnit unit, String name, int max, List<TimeframeRange> ranges) {
    final on = _d.visibleOn;
    final others = [...on.where((r) => r.unit != unit)];
    Widget number(String label, int value, TimeframeRange Function(int) next) =>
        Expanded(
          child: UiValueField(
              label: label,
              text: '$value',
              keyboardType: TextInputType.number,
              apply: (s) {
                final v = int.tryParse(s.trim());
                if (v == null || v < 1) return false;
                final r = next(v);
                if (r.from > r.to) return false;
                _show([...others, r]);
                return true;
              }),
        );
    return Column(children: [
      UiToggle(
          label: name,
          value: ranges.isNotEmpty,
          onChanged: (v) {
            if (v) return _show([...others, TimeframeRange(unit, 1, max)]);
            // An empty list means everywhere.
            if (others.isNotEmpty) _show(others);
          }),
      if (ranges.isNotEmpty)
        Row(children: [
          number('$name from', ranges.first.from,
              (v) => TimeframeRange(unit, v, ranges.first.to)),
          const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8), child: Text('-')),
          number('$name to', ranges.map((r) => r.to).reduce(math.max),
              (v) => TimeframeRange(unit, ranges.first.from, v)),
        ]),
    ]);
  }
}

/// The icon tool with one icon, large, for the icon list.
DrawingTool _iconNamed(String name) => FunctionTool(
    iconTool.type,
    1,
    (d, space) =>
        iconTool.build(d.copyWith(props: {'name': name, 'size': 90}), space));
