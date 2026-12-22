import '../indicators/indicator.dart';
import '../indicators/registry.dart';
import '../indicators/volume.dart';
import '../json.dart';
import 'chart_type.dart';
import 'pane_layout.dart';
import 'theme.dart';

/// A chart's whole look: theme, indicators and panes. Saved and loaded as
/// JSON. Drawings are not part of it (they belong to a symbol).
final class ChartTemplate {
  ChartTemplate(
      {required this.theme,
      this.indicators = const [],
      PaneLayout? panes,
      this.chartType = ChartType.candles})
      : panes = panes ?? PaneLayout.forIndicators(indicators);

  static const version = 2;

  final ChartTheme theme;
  final List<Indicator> indicators;
  final PaneLayout panes;

  /// How the main pane draws the bars.
  final ChartType chartType;

  Map<String, Object?> toJson() => {
        'type': 'template',
        'version': version,
        'theme': theme.toJson(),
        'chartType': chartType.name,
        'indicators': [for (final i in indicators) i.toJson()],
        'panes': panes.toJson(),
      };

  /// Reads versions 1 and 2. Throws [FormatException] for anything that is
  /// not a valid template.
  factory ChartTemplate.fromJson(Object? json, IndicatorRegistry registry) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('template must be a JSON object');
    }
    if (json['type'] != 'template') {
      throw const FormatException('not a template');
    }
    final v = json['version'];
    if (v != 1 && v != version) {
      throw FormatException('unsupported template version $v');
    }
    final theme =
        ChartTheme.fromJson(readField<Map<String, Object?>>(json, 'theme'));
    final chartType = json['chartType'] == null
        ? ChartType.candles
        : readEnum(json, 'chartType', ChartType.values);
    final indicators = [
      for (final e in readField<List<Object?>>(json, 'indicators'))
        e is Map<String, Object?>
            ? registry.fromJson(e)
            : throw const FormatException('indicator must be a JSON object'),
    ];
    final ids = [for (final i in indicators) i.id];
    if (ids.toSet().length != ids.length) {
      throw const FormatException('duplicate indicator ids');
    }
    if (v == 1) {
      // v0.1 drew volume itself; since v0.2 it is an indicator.
      return ChartTemplate(theme: theme, chartType: chartType, indicators: [
        if (!ids.contains('volume')) Volume(),
        ...indicators,
      ]);
    }
    return ChartTemplate(
        theme: theme,
        chartType: chartType,
        indicators: indicators,
        panes: PaneLayout.fromJson(json['panes'], ids));
  }
}
