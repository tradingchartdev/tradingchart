import 'package:flutter/widgets.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'color_picker.dart';
import 'fields.dart';
import 'icons.dart';
import 'indicator_style.dart';
import 'panel.dart';
import 'prefs.dart';
import 'terminal/ask.dart';
import 'ui_theme.dart';

/// Opens the settings of indicator [id]: one field per value of its JSON.
/// Changes show at once. [registry] rebuilds it; for the app's own indicators
/// give `IndicatorRegistry({...catalogFactories, 'mine': Mine.fromJson})`.
Future<void> showIndicatorSettings(BuildContext context,
    {required TradingChartController controller,
    required String id,
    IndicatorRegistry? registry}) async {
  if (controller.indexOfIndicator(id) < 0) return;
  await showUiPanel<void>(context,
      width: 320,
      builder: (_) => _IndicatorSettings(
          controller: controller,
          id: id,
          registry: registry ?? IndicatorRegistry(catalogFactories)));
}

class _IndicatorSettings extends StatefulWidget {
  const _IndicatorSettings(
      {required this.controller, required this.id, required this.registry});

  final TradingChartController controller;
  final String id;
  final IndicatorRegistry registry;

  @override
  State<_IndicatorSettings> createState() => _IndicatorSettingsState();
}

class _IndicatorSettingsState extends State<_IndicatorSettings> {
  TradingChartController get _c => widget.controller;

  /// Settings can change the id.
  late String _id = widget.id;
  late Indicator _indicator = _c.indicatorAt(_c.indexOfIndicator(_id));
  String? _refused;

  bool _gone() => _c.indexOfIndicator(_id) < 0;

  ValueNotifier<ChartUiPrefs> get _prefs => UiTheme.prefsOf(context);

  bool _set(String key, Object value) => _use(
      {..._indicator.toJson(), key: value},
      look:
          styleOf(_indicator).containsKey(key) || isColorKey(_indicator, key));

  /// Takes the settings [json]. With [look] the next new one looks like this.
  bool _use(Map<String, Object?> json, {required bool look}) {
    final refused = _change(json);
    setState(() => _refused = refused);
    if (refused == null && look) _remember(styleOf(_indicator));
    return refused == null;
  }

  void _remember(Map<String, Object?>? style) {
    final type = typeOf(_indicator), styles = {..._prefs.value.indicatorStyles};
    style == null ? styles.remove(type) : styles[type] = style;
    _prefs.value = _prefs.value.copyWith(indicatorStyles: styles);
  }

  void _reset() {
    final plain = withoutStyle(_indicator, widget.registry);
    if (plain == null || !_use(plain.toJson(), look: false)) return;
    _remember(null);
  }

  void _templates(BuildContext button) {
    final prefs = _prefs, type = typeOf(_indicator);
    List<IndicatorTemplate> all() => prefs.value.indicatorTemplates;
    void keep(Iterable<IndicatorTemplate> next) =>
        prefs.value = prefs.value.copyWith(indicatorTemplates: [...next]);
    bool mine(IndicatorTemplate t) => t.settings['type'] == type;
    showUiPanel<void>(context, anchor: uiRectOf(button), width: 240,
        builder: (panel) {
      final c = UiColors.of(panel);
      return UiCloseWhen(
        listenable: _c,
        gone: _gone,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
              top: 4,
              bottom: 4 +
                  (uiIsPhone(panel) ? MediaQuery.paddingOf(panel).bottom : 0)),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                UiRow(
                    label: 'Save as template',
                    leading: UiIcon(UiIcons.plus, color: c.text),
                    onTap: () {
                      Navigator.pop(panel);
                      final settings = _indicator.toJson();
                      askName(
                          context,
                          'Save as template',
                          '',
                          (name) => keep(
                              [...all(), (name: name, settings: settings)]),
                          taken: {for (final t in all().where(mine)) t.name});
                    }),
                if (all().any(mine))
                  Container(
                      height: 1,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: c.border),
                for (final t in all().where(mine))
                  UiRow(
                      label: t.name,
                      translated: true,
                      onTap: () {
                        Navigator.pop(panel);
                        _use(t.settings, look: true);
                      },
                      trailing: [
                        UiButton(
                            label: 'Delete ${t.name}',
                            icon: UiIcons.trash,
                            onTap: () {
                              Navigator.pop(panel);
                              askDelete(context, 'Delete template', t.name,
                                  () => keep(all().where((o) => o != t)));
                            })
                      ]),
              ]),
        ),
      );
    });
  }

  /// Null when it worked, else why not. It returns from each branch: with one
  /// variable for the message dart2js of Dart 3.14 makes code that throws.
  String? _change(Map<String, Object?> json) {
    final before = _id;
    try {
      final next = widget.registry.fromJson(json);
      _id = next.id; // first: replacing fires the listeners
      _c.replaceIndicator(before, next);
      _indicator = next;
      return null;
    } on FormatException catch (e) {
      _id = before;
      return e.message;
    } on ArgumentError catch (e) {
      _id = before;
      return '${e.message}';
      // An app's factory may cast: `json['period'] as int`.
      // ignore: avoid_catching_errors
    } on TypeError {
      _id = before;
      return uiTr(context, 'This value does not fit');
    }
  }

  /// Volume leaves its colours out while they are the theme's.
  Map<String, Object?> _values() => {
        if (_indicator is Volume) ...{
          'up': _c.theme.volumeUpColor,
          'down': _c.theme.volumeDownColor,
        },
        ..._indicator.toJson(),
      }..remove('type');

  /// What text setting [key] can be: the indicator's own choices, or the price
  /// sources when [value] is one. Null: not a choice.
  Iterable<String>? _choices(String key, String value) =>
      _indicator.choices[key] ??
      (PriceSource.values.any((s) => s.name == value)
          ? PriceSource.values.map((s) => s.name)
          : null);

  /// Settings that are the value of a level: its line is in the same row.
  static const _levels = {'upper', 'lower'};

  /// `bandColor` as "Band colour", or "Band line" for a [line].
  static String _name(String key, {bool line = false}) {
    if (key == 'color') return line ? 'Line' : 'Colour';
    final words = key
        .replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}')
        .replaceFirst(RegExp(r'\bcolor$'), line ? 'line' : 'colour');
    return words.isEmpty
        ? key
        : (words[0].toUpperCase() + words.substring(1)).replaceFirstMapped(
            RegExp(r'^(Macd|Adx|Rsi|Atr)\b'), (m) => m[0]!.toUpperCase());
  }

  /// The colour [key] as a button, for a line also with its width and type.
  Widget _look(String key, String label, Map<String, Object?> values) =>
      UiColorButton(
          label: label,
          color: values[key]! as int,
          wrap: (panel) =>
              UiCloseWhen(listenable: _c, gone: _gone, child: panel),
          onChanged: (v) => _set(key, v),
          width: switch (values[lineKey(key, 'width')]) {
            final num w => w.toDouble(),
            _ => null,
          },
          onWidth: (v) => _set(lineKey(key, 'width'), v),
          dash: LineDash.values
              .where((d) => d.name == values[lineKey(key, 'dash')])
              .firstOrNull,
          onDash: (v) => _set(lineKey(key, 'dash'), v.name));

  Widget _field(String key, Object? value, Map<String, Object?> values) {
    final line =
        values[lineKey(key, 'width')] is num && isColorKey(_indicator, key);
    final name = _name(key, line: line);
    return switch (value) {
      int() when isColorKey(_indicator, key) =>
        UiField(name, child: _look(key, name, values)),
      final num v => UiField(name,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (_levels.contains(key) && values['${key}Color'] is int) ...[
              _look('${key}Color', _name('${key}Color', line: true), values),
              const SizedBox(width: 6)
            ],
            SizedBox(
              width: 110,
              child: UiValueField(
                  label: name,
                  text: numberText(v.toDouble()),
                  keyboardType: numberKeyboard,
                  apply: (s) {
                    // On the web 2.0 is an int too: the indicator decides.
                    final next = v is int
                        ? int.tryParse(s.trim()) ?? parseNumber(s)
                        : parseNumber(s);
                    return next != null && _set(key, next);
                  }),
            )
          ])),
      final bool v =>
        UiToggle(label: name, value: v, onChanged: (v) => _set(key, v)),
      final String v when _choices(key, v) != null =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(uiTr(context, name)),
          Wrap(children: [
            for (final s in _choices(key, v)!)
              UiButton(
                  label: s,
                  showLabel: true,
                  selected: s == v,
                  onTap: () => _set(key, s)),
          ]),
        ]),
      _ => const SizedBox.shrink(), // lists and maps: no field for them
    };
  }

  /// Of the pane the indicator has below the chart; the prices have their own.
  List<Widget> _scale() {
    final pane = _c.panes.paneOf(_id);
    if (pane == null || pane.id == PaneLayout.mainId) return const [];
    final s = pane.scale;
    Widget field(String name, double value,
            (double, double) Function(double) range) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: UiField(name,
              child: SizedBox(
                width: 110,
                child: UiValueField(
                    label: name,
                    text: numberText(value),
                    keyboardType: numberKeyboard,
                    apply: (text) {
                      final v = parseNumber(text);
                      if (v == null) return false;
                      final (min, max) = range(v);
                      if (!(min < max)) return false;
                      setState(() => _c.setScale(
                          pane.id, s.manual(min, max, locked: true)));
                      return true;
                    }),
              )),
        );
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: UiToggle(
            label: 'Lock scale',
            value: s.locked,
            onChanged: (v) => setState(() => _c.lockScale(pane.id, v))),
      ),
      if (s.locked) ...[
        field('Scale max', s.max!, (v) => (s.min!, v)),
        field('Scale min', s.min!, (v) => (v, s.max!)),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final values = _values();
    // They are in the popup of their colour, or next to the level.
    final elsewhere = {
      for (final key in values.keys)
        if (lineKey(key, 'width') != key) ...[
          lineKey(key, 'width'),
          lineKey(key, 'dash')
        ],
      for (final level in _levels)
        if (values[level] is num) '${level}Color'
    };
    return UiCloseWhen(
      listenable: _c,
      gone: _gone,
      child: UiPanelBody(
        title: _indicator.title,
        actions: [
          Builder(
              builder: (button) => UiButton(
                  label: 'Templates',
                  showLabel: true,
                  onTap: () => _templates(button))),
          UiButton(
              label: 'Reset style',
              showLabel: true,
              onTap: withoutStyle(_indicator, widget.registry) == null
                  ? null
                  : _reset),
        ],
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final MapEntry(:key, :value) in values.entries)
                if (!elsewhere.contains(key))
                  Padding(
                      key: ValueKey(key),
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: _field(key, value, values)),
              ..._scale(),
              if (_refused case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(message,
                      key: const ValueKey('refused'),
                      style: TextStyle(color: Color(_c.theme.downColor))),
                ),
            ]),
      ),
    );
  }
}
