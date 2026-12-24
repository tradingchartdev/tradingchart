import '../bar_series.dart';
import '../json.dart';

/// How the bars of one chart type look, see `ChartTheme.styles`. A colour or
/// width that is null is the one of the theme.
final class SeriesStyle {
  const SeriesStyle({
    this.upColor,
    this.downColor,
    this.upWickColor,
    this.downWickColor,
    this.upBorderColor,
    this.downBorderColor,
    this.lineColor,
    this.lineWidth,
    this.body = true,
    this.borders = false,
    this.wick = true,
    this.byPreviousClose = false,
    this.hlc = false,
    this.thin = true,
  });

  final int? upColor;
  final int? downColor;
  final int? upWickColor;
  final int? downWickColor;

  /// Null: as the body.
  final int? upBorderColor;
  final int? downBorderColor;
  final int? lineColor;
  final double? lineWidth;

  /// The parts of candles.
  final bool body;
  final bool borders;
  final bool wick;

  /// A bar rises when it closes above the bar before, not above its open.
  final bool byPreviousClose;

  /// Bars without the tick of the open.
  final bool hlc;

  /// Bars stay 1 px thick when there is room for more.
  final bool thin;

  /// Whether bar [i] has the colour of a rising one.
  bool rises(BarData bars, int i) =>
      bars.close(i) >=
      (byPreviousClose && i > 0 ? bars.close(i - 1) : bars.open(i));

  SeriesStyle copyWith({
    int? upColor,
    int? downColor,
    int? upWickColor,
    int? downWickColor,
    int? upBorderColor,
    int? downBorderColor,
    int? lineColor,
    double? lineWidth,
    bool? body,
    bool? borders,
    bool? wick,
    bool? byPreviousClose,
    bool? hlc,
    bool? thin,
  }) =>
      SeriesStyle(
        upColor: upColor ?? this.upColor,
        downColor: downColor ?? this.downColor,
        upWickColor: upWickColor ?? this.upWickColor,
        downWickColor: downWickColor ?? this.downWickColor,
        upBorderColor: upBorderColor ?? this.upBorderColor,
        downBorderColor: downBorderColor ?? this.downBorderColor,
        lineColor: lineColor ?? this.lineColor,
        lineWidth: lineWidth ?? this.lineWidth,
        body: body ?? this.body,
        borders: borders ?? this.borders,
        wick: wick ?? this.wick,
        byPreviousClose: byPreviousClose ?? this.byPreviousClose,
        hlc: hlc ?? this.hlc,
        thin: thin ?? this.thin,
      );

  /// Only what is not the default.
  Map<String, Object?> toJson() => {
        if (upColor != null) 'upColor': upColor,
        if (downColor != null) 'downColor': downColor,
        if (upWickColor != null) 'upWickColor': upWickColor,
        if (downWickColor != null) 'downWickColor': downWickColor,
        if (upBorderColor != null) 'upBorderColor': upBorderColor,
        if (downBorderColor != null) 'downBorderColor': downBorderColor,
        if (lineColor != null) 'lineColor': lineColor,
        if (lineWidth != null) 'lineWidth': lineWidth,
        if (!body) 'body': body,
        if (borders) 'borders': borders,
        if (!wick) 'wick': wick,
        if (byPreviousClose) 'byPreviousClose': byPreviousClose,
        if (hlc) 'hlc': hlc,
        if (!thin) 'thin': thin,
      };

  /// Throws [FormatException] for bad colours or widths.
  factory SeriesStyle.fromJson(Map<String, Object?> j) {
    int? color(String key) {
      final v = readOptInt(j, key);
      if (v != null && (v < 0 || v > 0xFFFFFFFF)) {
        throw FormatException('"$key" is not an ARGB colour: $v');
      }
      return v;
    }

    bool flag(String key, bool fallback) =>
        j[key] == null ? fallback : readField<bool>(j, key);

    final width = readOptNum(j, 'lineWidth');
    if (width != null && !(width >= 0.5 && width <= 10)) {
      throw FormatException('"lineWidth" must be 0.5..10, got $width');
    }
    return SeriesStyle(
      upColor: color('upColor'),
      downColor: color('downColor'),
      upWickColor: color('upWickColor'),
      downWickColor: color('downWickColor'),
      upBorderColor: color('upBorderColor'),
      downBorderColor: color('downBorderColor'),
      lineColor: color('lineColor'),
      lineWidth: width,
      body: flag('body', true),
      borders: flag('borders', false),
      wick: flag('wick', true),
      byPreviousClose: flag('byPreviousClose', false),
      hlc: flag('hlc', false),
      thin: flag('thin', true),
    );
  }

  (Object?, Object?) get _fields => (
        (
          upColor,
          downColor,
          upWickColor,
          downWickColor,
          upBorderColor,
          downBorderColor,
          lineColor,
          lineWidth
        ),
        (body, borders, wick, byPreviousClose, hlc, thin)
      );

  @override
  bool operator ==(Object other) =>
      other is SeriesStyle && other._fields == _fields;

  @override
  int get hashCode => _fields.hashCode;
}
