import 'package:flutter/widgets.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'color_picker.dart';
import 'fields.dart';
import 'panel.dart';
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

  bool _set(String key, Object value) {
    final refused = _change(key, value);
    setState(() => _refused = refused);
    return refused == null;
  }

  /// Null when it worked, else why not. It returns from each branch: with one
  /// variable for the message dart2js of Dart 3.14 makes code that throws.
  String? _change(String key, Object value) {
    final before = _id;
    try {
      final next =
          widget.registry.fromJson({..._indicator.toJson(), key: value});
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

  bool _isColor(String key) =>
      key.toLowerCase().endsWith('color') || _indicator is Volume;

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

  /// The setting [part] of the line that colour [key] is for: `macdWidth`
  /// and `macdDash` for `macdColor`.
  static String _lineKey(String key, String part) => key.replaceFirstMapped(
      RegExp(r'([cC])olor$'),
      (m) => m[1] == 'c' ? part : part[0].toUpperCase() + part.substring(1));

  /// The colour [key] as a button, for a line also with its width and type.
  Widget _look(String key, String label, Map<String, Object?> values) =>
      UiColorButton(
          label: label,
          color: values[key]! as int,
          wrap: (panel) =>
              UiCloseWhen(listenable: _c, gone: _gone, child: panel),
          onChanged: (v) => _set(key, v),
          width: switch (values[_lineKey(key, 'width')]) {
            final num w => w.toDouble(),
            _ => null,
          },
          onWidth: (v) => _set(_lineKey(key, 'width'), v),
          dash: LineDash.values
              .where((d) => d.name == values[_lineKey(key, 'dash')])
              .firstOrNull,
          onDash: (v) => _set(_lineKey(key, 'dash'), v.name));

  Widget _field(String key, Object? value, Map<String, Object?> values) {
    final line = values[_lineKey(key, 'width')] is num && _isColor(key);
    final name = _name(key, line: line);
    return switch (value) {
      int() when _isColor(key) =>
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

  @override
  Widget build(BuildContext context) {
    final values = _values();
    // They are in the popup of their colour, or next to the level.
    final elsewhere = {
      for (final key in values.keys)
        if (_lineKey(key, 'width') != key) ...[
          _lineKey(key, 'width'),
          _lineKey(key, 'dash')
        ],
      for (final level in _levels)
        if (values[level] is num) '${level}Color'
    };
    return UiCloseWhen(
      listenable: _c,
      gone: _gone,
      child: UiPanelBody(
        title: _indicator.title,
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
