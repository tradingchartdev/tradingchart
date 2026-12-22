import '../json.dart';

/// Colours (ARGB ints), text size and line styles of a chart. Immutable.
final class ChartTheme {
  const ChartTheme({
    required this.background,
    required this.grid,
    required this.text,
    this.textSize = 11,
    required this.upColor,
    required this.downColor,
    required this.upWickColor,
    required this.downWickColor,
    required this.volumeUpColor,
    required this.volumeDownColor,
    required this.crosshairColor,
    required this.labelBackground,
    required this.labelText,
    this.lineColor = 0xFF4C8DF6,
    this.lineWidth = 2,
    this.areaTopColor = 0x664C8DF6,
    this.areaBottomColor = 0x004C8DF6,
    this.baselineLevel = 0.5,
    this.baselineUpLineColor = 0xFF1DB98A,
    this.baselineDownLineColor = 0xFFE5484D,
    this.baselineUpFillColor = 0x331DB98A,
    this.baselineDownFillColor = 0x33E5484D,
    this.hlcUpFillColor = 0x331DB98A,
    this.hlcDownFillColor = 0x33E5484D,
  });

  static const dark = ChartTheme(
    background: 0xFF0F1117,
    grid: 0xFF1C1F26,
    text: 0xFF9BA1AD,
    upColor: 0xFF1DB98A,
    downColor: 0xFFE5484D,
    upWickColor: 0xFF1DB98A,
    downWickColor: 0xFFE5484D,
    volumeUpColor: 0x661DB98A,
    volumeDownColor: 0x66E5484D,
    crosshairColor: 0xFF6B7280,
    labelBackground: 0xFF2A2F3A,
    labelText: 0xFFFFFFFF,
  );

  static const light = ChartTheme(
    background: 0xFFFFFFFF,
    grid: 0xFFEEF0F3,
    text: 0xFF2B2F36,
    upColor: 0xFF0E9F6E,
    downColor: 0xFFD92D3A,
    upWickColor: 0xFF0E9F6E,
    downWickColor: 0xFFD92D3A,
    volumeUpColor: 0x550E9F6E,
    volumeDownColor: 0x55D92D3A,
    crosshairColor: 0xFF9CA3AF,
    labelBackground: 0xFF2B2F36,
    labelText: 0xFFFFFFFF,
    lineColor: 0xFF2563EB,
    areaTopColor: 0x552563EB,
    areaBottomColor: 0x002563EB,
    baselineUpLineColor: 0xFF0E9F6E,
    baselineDownLineColor: 0xFFD92D3A,
    baselineUpFillColor: 0x330E9F6E,
    baselineDownFillColor: 0x33D92D3A,
    hlcUpFillColor: 0x330E9F6E,
    hlcDownFillColor: 0x33D92D3A,
  );

  final int background;
  final int grid;
  final int text;
  final double textSize;
  final int upColor;
  final int downColor;
  final int upWickColor;
  final int downWickColor;
  final int volumeUpColor;
  final int volumeDownColor;
  final int crosshairColor;
  final int labelBackground;
  final int labelText;

  /// Line, line with markers, step line, area, the HLC area close line and
  /// the High-Low bodies.
  final int lineColor;
  final double lineWidth;

  /// Area fill, a gradient from the top to the bottom of the pane.
  final int areaTopColor;
  final int areaBottomColor;

  /// Baseline chart: where the base sits, as a share of the pane height
  /// from the bottom (0..1), and its colours above and below.
  final double baselineLevel;
  final int baselineUpLineColor;
  final int baselineDownLineColor;
  final int baselineUpFillColor;
  final int baselineDownFillColor;

  /// HLC area fills: high to close, and close to low.
  final int hlcUpFillColor;
  final int hlcDownFillColor;

  ChartTheme copyWith({
    int? background,
    int? grid,
    int? text,
    double? textSize,
    int? upColor,
    int? downColor,
    int? upWickColor,
    int? downWickColor,
    int? volumeUpColor,
    int? volumeDownColor,
    int? crosshairColor,
    int? labelBackground,
    int? labelText,
    int? lineColor,
    double? lineWidth,
    int? areaTopColor,
    int? areaBottomColor,
    double? baselineLevel,
    int? baselineUpLineColor,
    int? baselineDownLineColor,
    int? baselineUpFillColor,
    int? baselineDownFillColor,
    int? hlcUpFillColor,
    int? hlcDownFillColor,
  }) =>
      ChartTheme(
        background: background ?? this.background,
        grid: grid ?? this.grid,
        text: text ?? this.text,
        textSize: textSize ?? this.textSize,
        upColor: upColor ?? this.upColor,
        downColor: downColor ?? this.downColor,
        upWickColor: upWickColor ?? this.upWickColor,
        downWickColor: downWickColor ?? this.downWickColor,
        volumeUpColor: volumeUpColor ?? this.volumeUpColor,
        volumeDownColor: volumeDownColor ?? this.volumeDownColor,
        crosshairColor: crosshairColor ?? this.crosshairColor,
        labelBackground: labelBackground ?? this.labelBackground,
        labelText: labelText ?? this.labelText,
        lineColor: lineColor ?? this.lineColor,
        lineWidth: lineWidth ?? this.lineWidth,
        areaTopColor: areaTopColor ?? this.areaTopColor,
        areaBottomColor: areaBottomColor ?? this.areaBottomColor,
        baselineLevel: baselineLevel ?? this.baselineLevel,
        baselineUpLineColor: baselineUpLineColor ?? this.baselineUpLineColor,
        baselineDownLineColor:
            baselineDownLineColor ?? this.baselineDownLineColor,
        baselineUpFillColor: baselineUpFillColor ?? this.baselineUpFillColor,
        baselineDownFillColor:
            baselineDownFillColor ?? this.baselineDownFillColor,
        hlcUpFillColor: hlcUpFillColor ?? this.hlcUpFillColor,
        hlcDownFillColor: hlcDownFillColor ?? this.hlcDownFillColor,
      );

  Map<String, Object?> toJson() => {
        'background': background,
        'grid': grid,
        'text': text,
        'textSize': textSize,
        'upColor': upColor,
        'downColor': downColor,
        'upWickColor': upWickColor,
        'downWickColor': downWickColor,
        'volumeUpColor': volumeUpColor,
        'volumeDownColor': volumeDownColor,
        'crosshairColor': crosshairColor,
        'labelBackground': labelBackground,
        'labelText': labelText,
        'lineColor': lineColor,
        'lineWidth': lineWidth,
        'areaTopColor': areaTopColor,
        'areaBottomColor': areaBottomColor,
        'baselineLevel': baselineLevel,
        'baselineUpLineColor': baselineUpLineColor,
        'baselineDownLineColor': baselineDownLineColor,
        'baselineUpFillColor': baselineUpFillColor,
        'baselineDownFillColor': baselineDownFillColor,
        'hlcUpFillColor': hlcUpFillColor,
        'hlcDownFillColor': hlcDownFillColor,
      };

  /// Throws [FormatException] for missing keys, bad colours or sizes. Keys
  /// added in v0.2 may be missing (v0.1 themes): they then come from [light]
  /// or [dark], whichever matches the background's brightness.
  factory ChartTheme.fromJson(Map<String, Object?> j) {
    int color(String key) {
      final v = readInt(j, key);
      if (v < 0 || v > 0xFFFFFFFF) {
        throw FormatException('"$key" is not an ARGB colour: $v');
      }
      return v;
    }

    final background = color('background');
    final base = _isLight(background) ? light : dark;
    int colorOr(String key, int fallback) =>
        j[key] == null ? fallback : color(key);
    double numOr(String key, double fallback, double lo, double hi) {
      if (j[key] == null) return fallback;
      final v = readNum(j, key);
      if (!(v >= lo && v <= hi)) {
        throw FormatException('"$key" must be $lo..$hi, got $v');
      }
      return v;
    }

    final size = readNum(j, 'textSize');
    if (size < 6 || size > 40) {
      throw FormatException('"textSize" must be 6..40, got $size');
    }
    return ChartTheme(
      background: background,
      grid: color('grid'),
      text: color('text'),
      textSize: size,
      upColor: color('upColor'),
      downColor: color('downColor'),
      upWickColor: color('upWickColor'),
      downWickColor: color('downWickColor'),
      volumeUpColor: color('volumeUpColor'),
      volumeDownColor: color('volumeDownColor'),
      crosshairColor: color('crosshairColor'),
      labelBackground: color('labelBackground'),
      labelText: color('labelText'),
      lineColor: colorOr('lineColor', base.lineColor),
      lineWidth: numOr('lineWidth', base.lineWidth, 0.5, 10),
      areaTopColor: colorOr('areaTopColor', base.areaTopColor),
      areaBottomColor: colorOr('areaBottomColor', base.areaBottomColor),
      baselineLevel: numOr('baselineLevel', base.baselineLevel, 0, 1),
      baselineUpLineColor:
          colorOr('baselineUpLineColor', base.baselineUpLineColor),
      baselineDownLineColor:
          colorOr('baselineDownLineColor', base.baselineDownLineColor),
      baselineUpFillColor:
          colorOr('baselineUpFillColor', base.baselineUpFillColor),
      baselineDownFillColor:
          colorOr('baselineDownFillColor', base.baselineDownFillColor),
      hlcUpFillColor: colorOr('hlcUpFillColor', base.hlcUpFillColor),
      hlcDownFillColor: colorOr('hlcDownFillColor', base.hlcDownFillColor),
    );
  }

  List<Object> get _fields => [
        background,
        grid,
        text,
        textSize,
        upColor,
        downColor,
        upWickColor,
        downWickColor,
        volumeUpColor,
        volumeDownColor,
        crosshairColor,
        labelBackground,
        labelText,
        lineColor,
        lineWidth,
        areaTopColor,
        areaBottomColor,
        baselineLevel,
        baselineUpLineColor,
        baselineDownLineColor,
        baselineUpFillColor,
        baselineDownFillColor,
        hlcUpFillColor,
        hlcDownFillColor,
      ];

  @override
  bool operator ==(Object other) {
    if (other is! ChartTheme) return false;
    final a = _fields, b = other._fields;
    for (var k = 0; k < a.length; k++) {
      if (a[k] != b[k]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_fields);
}

/// Perceived brightness of an ARGB colour's RGB is at least half.
bool _isLight(int argb) {
  final r = argb >> 16 & 0xFF, g = argb >> 8 & 0xFF, b = argb & 0xFF;
  return r * 299 + g * 587 + b * 114 >= 128000;
}
