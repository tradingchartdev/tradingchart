import 'package:tradingchart_indicators/tradingchart_indicators.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'prefs.dart';

/// Whether setting [key] of [i] is a colour.
bool isColorKey(Indicator i, String key) =>
    key.toLowerCase().endsWith('color') ||
    i is Volume && (key == 'up' || key == 'down');

/// The setting [part] of the line that colour [key] is for: `macdWidth`
/// and `macdDash` for `macdColor`. [key] itself when it is for no line.
String lineKey(String key, String part) => key.replaceFirstMapped(
    RegExp(r'([cC])olor$'),
    (m) => m[1] == 'c' ? part : part[0].toUpperCase() + part.substring(1));

String typeOf(Indicator i) => '${i.toJson()['type']}';

/// The colours in the JSON of [i], with the widths and types of their lines.
Map<String, Object?> styleOf(Indicator i) {
  final json = i.toJson();
  final keys = {
    for (final key in json.keys)
      if (isColorKey(i, key)) ...[
        key,
        lineKey(key, 'width'),
        lineKey(key, 'dash')
      ]
  };
  return {
    for (final MapEntry(:key, :value) in json.entries)
      if (keys.contains(key)) key: value
  };
}

/// [plain], as it is when added, with the look the user gave the last one.
Indicator withLastStyle(
    Indicator plain, ChartUiPrefs prefs, IndicatorRegistry? registry) {
  final style = prefs.indicatorStyles[typeOf(plain)];
  if (style == null) return plain;
  final next = _build(registry ?? IndicatorRegistry(catalogFactories),
      {...plain.toJson(), ...style});
  // The list of indicators knows [plain] by its id.
  return next?.id == plain.id ? next! : plain;
}

/// [i] with the look it had when it was new. Null: not known, for an app's
/// own indicator that needs all its settings.
Indicator? withoutStyle(Indicator i, IndicatorRegistry registry) {
  final type = typeOf(i), style = styleOf(i);
  final plain =
      indicatorCatalog.where((e) => e.id == type).firstOrNull?.create();
  return _build(registry, {
    for (final MapEntry(:key, :value) in i.toJson().entries)
      if (!style.containsKey(key)) key: value,
    if (plain != null) ...styleOf(plain),
  });
}

Indicator? _build(IndicatorRegistry registry, Map<String, Object?> json) {
  try {
    return registry.fromJson(json);
  } on FormatException {
    return null;
    // An app's factory may cast: `json['period'] as int`.
    // ignore: avoid_catching_errors
  } on TypeError {
    return null;
  }
}
