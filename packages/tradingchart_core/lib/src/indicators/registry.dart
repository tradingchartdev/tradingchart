import '../json.dart';
import 'indicator.dart';
import 'moving_averages.dart';
import 'volume.dart';

typedef IndicatorFactory = Indicator Function(Map<String, Object?> json);

/// Rebuilds indicators from JSON by their `type`. Users add their own types.
final class IndicatorRegistry {
  IndicatorRegistry([Map<String, IndicatorFactory> extra = const {}])
      : _factories = {
          'sma': Sma.fromJson,
          'ema': Ema.fromJson,
          'volume': Volume.fromJson,
          ...extra,
        };

  final Map<String, IndicatorFactory> _factories;

  void register(String type, IndicatorFactory factory) =>
      _factories[type] = factory;

  /// Throws [FormatException] for unknown types and bad values.
  ///
  /// A type can have variants, such as `mine:a` and `mine:b`: the factory of
  /// `mine` makes them. Apps keep a last look and templates for each. Ids then
  /// start with the whole type and `_`.
  Indicator fromJson(Map<String, Object?> json) {
    final type = readField<String>(json, 'type');
    final factory = _factories[type] ??
        _factories[type.split(':').first] ??
        (throw FormatException('unknown indicator type "$type"'));
    try {
      return factory(json);
    } on ArgumentError catch (e) {
      throw FormatException('bad "$type" indicator: ${e.message}');
    }
  }
}
