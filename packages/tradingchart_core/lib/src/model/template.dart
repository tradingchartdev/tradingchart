import '../indicators/indicator.dart';
import '../indicators/registry.dart';
import '../json.dart';
import 'theme.dart';

/// A chart's whole look: theme plus indicators. Saved and loaded as JSON.
final class ChartTemplate {
  const ChartTemplate({required this.theme, this.indicators = const []});

  static const version = 1;

  final ChartTheme theme;
  final List<Indicator> indicators;

  Map<String, Object?> toJson() => {
        'type': 'template',
        'version': version,
        'theme': theme.toJson(),
        'indicators': [for (final i in indicators) i.toJson()],
      };

  /// Throws [FormatException] for anything that is not a valid template.
  factory ChartTemplate.fromJson(Object? json, IndicatorRegistry registry) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('template must be a JSON object');
    }
    if (json['type'] != 'template') {
      throw const FormatException('not a template');
    }
    if (json['version'] != version) {
      throw FormatException('unsupported template version ${json['version']}');
    }
    final theme =
        ChartTheme.fromJson(readField<Map<String, Object?>>(json, 'theme'));
    final list = readField<List<Object?>>(json, 'indicators');
    return ChartTemplate(theme: theme, indicators: [
      for (final e in list)
        e is Map<String, Object?>
            ? registry.fromJson(e)
            : throw const FormatException('indicator must be a JSON object'),
    ]);
  }
}
