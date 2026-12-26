import '../bricks.dart';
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
      this.chartType = ChartType.candles,
      this.brickSize})
      : panes = panes ?? PaneLayout.forIndicators(indicators);

  static const version = 2;

  final ChartTheme theme;
  final List<Indicator> indicators;
  final PaneLayout panes;

  /// How the main pane draws the bars.
  final ChartType chartType;

  /// The size of bricks that the user chose; null: [Bricks.usualSize].
  final double? brickSize;

  Map<String, Object?> toJson() => {
        'type': 'template',
        'version': version,
        'theme': theme.toJson(),
        'chartType': chartType.name,
        if (brickSize != null) 'brickSize': brickSize,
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
    final size = json['brickSize'];
    if (size != null && !(size is num && size > 0 && size.isFinite)) {
      throw const FormatException('brickSize must be above 0');
    }
    final brickSize = (size as num?)?.toDouble();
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
      return ChartTemplate(
          theme: theme,
          chartType: chartType,
          brickSize: brickSize,
          indicators: [
            if (!ids.contains('volume')) Volume(),
            ...indicators,
          ]);
    }
    return ChartTemplate(
        theme: theme,
        chartType: chartType,
        brickSize: brickSize,
        indicators: indicators,
        panes: PaneLayout.fromJson(_renamed(json['panes'], indicators), ids));
  }

  /// [panes] with the ids of today. Ids are made of settings, so one that got
  /// another setting after the chart was saved has a new id: it takes the
  /// place of an unknown one of its type, in order.
  static Object? _renamed(Object? panes, List<Indicator> indicators) {
    if (panes is! List<Object?>) return panes;
    final maps = panes.whereType<Map<String, Object?>>();
    final saved = {
      for (final p in maps)
        if (p['indicators'] case final List<Object?> ids)
          ...ids.whereType<String>()
    };
    final names = <String, String>{};
    final free = [
      for (final i in indicators)
        if (!saved.remove(i.id)) i
    ];
    for (final old in saved) {
      final k = free.indexWhere((i) {
        final type = i.toJson()['type'];
        return old == type || old.startsWith('${type}_');
      });
      if (k >= 0) names[old] = free.removeAt(k).id;
    }
    if (names.isEmpty) return panes;
    Object? rename(Object? ids) =>
        ids is List<Object?> ? [for (final i in ids) names[i] ?? i] : ids;
    return [
      for (final p in panes)
        p is Map<String, Object?>
            ? {
                ...p,
                'indicators': rename(p['indicators']),
                'hidden': rename(p['hidden']),
              }
            : p
    ];
  }
}
