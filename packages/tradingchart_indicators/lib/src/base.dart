import 'package:tradingchart_core/tradingchart_core.dart';

/// An indicator described by one map of settings: its id, JSON and settings
/// screen all come from [inputs].
abstract class CatalogIndicator extends Indicator {
  /// Its name in JSON.
  String get type;

  /// Settings in display order. Enums as names; colours have keys that end
  /// in `color`; the width of a colour's line has the same key with `width`:
  /// `macdColor` and `macdWidth`.
  Map<String, Object> get inputs;

  /// The type and every setting except colours and line widths.
  @override
  late final String id = [
    type,
    for (final MapEntry(:key, :value) in inputs.entries)
      if (!RegExp(r'(color|width)$', caseSensitive: false).hasMatch(key))
        idText(value),
  ].join('_');

  @override
  Map<String, Object?> toJson() => {'type': type, ...inputs};
}

/// The same text on every platform: 2.0 is "2" on the web and here.
String idText(Object v) =>
    v is num && v == v.roundToDouble() ? '${v.toInt()}' : '$v';

int checkPeriod(int v, String name) => v >= 1 && v <= 5000
    ? v
    : throw ArgumentError.value(v, name, 'must be 1 to 5000');

double positive(double v, String name) => v.isFinite && v > 0
    ? v
    : throw ArgumentError.value(v, name, 'must be above 0');

double finite(double v, String name) =>
    v.isFinite ? v : throw ArgumentError.value(v, name, 'must be a number');

/// These read [key], or [or] when it is missing, so that settings added
/// later do not break saved charts. A wrong value throws [FormatException].
int intOf(Map<String, Object?> j, String key, int or) =>
    j.containsKey(key) ? readInt(j, key) : or;

double numOf(Map<String, Object?> j, String key, double or) =>
    j.containsKey(key) ? readNum(j, key) : or;

double widthOf(Map<String, Object?> j, String key, double or) =>
    positive(numOf(j, key, or), key);

E enumOf<E extends Enum>(
        Map<String, Object?> j, String key, List<E> values, E or) =>
    j.containsKey(key) ? readEnum(j, key, values) : or;

PriceSource sourceOf(Map<String, Object?> j,
        [PriceSource or = PriceSource.close]) =>
    enumOf(j, 'source', PriceSource.values, or);

/// Colours of levels, readable on dark and light charts.
const int levelColor = 0x80888888;

/// Dashed lines at [values].
List<Level> levelsAt(List<double> values) =>
    [for (final v in values) Level(v, color: levelColor)];
