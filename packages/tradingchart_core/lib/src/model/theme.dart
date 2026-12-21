import '../json.dart';

/// Colours (ARGB ints) and text size of a chart. Immutable.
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
      };

  /// Throws [FormatException] for missing keys, bad colours or text size.
  factory ChartTheme.fromJson(Map<String, Object?> j) {
    int color(String key) {
      final v = readInt(j, key);
      if (v < 0 || v > 0xFFFFFFFF) {
        throw FormatException('"$key" is not an ARGB colour: $v');
      }
      return v;
    }

    final size = readNum(j, 'textSize');
    if (size < 6 || size > 40) {
      throw FormatException('"textSize" must be 6..40, got $size');
    }
    return ChartTheme(
      background: color('background'),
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
