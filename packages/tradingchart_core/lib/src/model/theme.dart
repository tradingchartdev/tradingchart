import '../drawings/drawing.dart';
import '../json.dart';
import 'chart_type.dart';
import 'series_style.dart';

/// Colours (ARGB ints), text size, line styles and switches of a chart.
/// Immutable.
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
    this.showGrid = true,
    this.showPriceLine = true,
    this.showCountdown = true,
    this.showSpread = true,
    this.showEvents = true,
    this.showTitle = true,
    this.showOhlc = true,
    this.showChange = false,
    this.showIndicatorValues = true,
    this.showPeriods = false,
    this.periodColor = _periodColor,
    this.periodWidth = 1,
    this.periodDash = LineDash.dashed,
    this.bidColor,
    this.bidWidth = 1,
    this.bidDash = LineDash.solid,
    this.askColor = _askColor,
    this.askWidth = 1,
    this.askDash = LineDash.dashed,
    this.styles = const {},
  });

  /// Shows on dark and light charts.
  static const _periodColor = 0x99888888;

  /// Unlike rising and falling bars.
  static const _askColor = 0xFFE8A33D;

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

  /// Grid lines. The borders of the axes stay.
  final bool showGrid;

  /// The line at the last price. Its label on the axis stays.
  final bool showPriceLine;

  /// Time left in the last bar, under the last price.
  final bool showCountdown;

  /// The line at the ask price and the spread in the legend, when the app
  /// tells the chart both prices.
  final bool showSpread;

  /// The marks of the app's events above the time axis.
  final bool showEvents;

  /// The title of the chart, such as its symbol, when the app gives one.
  final bool showTitle;

  /// Open, high, low and close in the legend.
  final bool showOhlc;

  /// Change from the bar before in the legend, in price and percent.
  final bool showChange;

  /// The indicators' values in their legends.
  final bool showIndicatorValues;

  /// A line where each period starts: a day, a week, a month or a year, by
  /// the length of the bars. See [periodStep].
  final bool showPeriods;
  final int periodColor;
  final double periodWidth;
  final LineDash periodDash;

  /// The line at the last price, which is the bid where there are two prices.
  /// The label on the axis has its colour. Null: the colour of the last bar.
  final int? bidColor;
  final double bidWidth;
  final LineDash bidDash;

  /// The line at the ask price ([showSpread]) and its label.
  final int askColor;
  final double askWidth;
  final LineDash askDash;

  /// What chart types have of their own. Those that are not here look as the
  /// colours above say.
  final Map<ChartType, SeriesStyle> styles;

  SeriesStyle styleOf(ChartType type) => styles[type] ?? const SeriesStyle();

  ChartTheme withStyle(ChartType type, SeriesStyle style) =>
      copyWith(styles: {...styles, type: style});

  /// This theme with the colours that bars of [type] have. Fills follow their
  /// lines, each with its own opacity.
  ChartTheme forType(ChartType type) {
    final s = styles[type];
    if (s == null) return this;
    int? tint(int? color, int keep) =>
        color == null ? null : (keep & 0xFF000000) | (color & 0x00FFFFFF);
    return copyWith(
      upColor: s.upColor,
      downColor: s.downColor,
      upWickColor: s.upWickColor,
      downWickColor: s.downWickColor,
      lineColor: s.lineColor,
      lineWidth: s.lineWidth,
      areaTopColor: tint(s.lineColor, areaTopColor),
      areaBottomColor: tint(s.lineColor, areaBottomColor),
      baselineUpLineColor: s.upColor,
      baselineDownLineColor: s.downColor,
      baselineUpFillColor: tint(s.upColor, baselineUpFillColor),
      baselineDownFillColor: tint(s.downColor, baselineDownFillColor),
      hlcUpFillColor: tint(s.upColor, hlcUpFillColor),
      hlcDownFillColor: tint(s.downColor, hlcDownFillColor),
    );
  }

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
    bool? showGrid,
    bool? showPriceLine,
    bool? showCountdown,
    bool? showSpread,
    bool? showEvents,
    bool? showTitle,
    bool? showOhlc,
    bool? showChange,
    bool? showIndicatorValues,
    bool? showPeriods,
    int? periodColor,
    double? periodWidth,
    LineDash? periodDash,
    int? bidColor,
    double? bidWidth,
    LineDash? bidDash,
    int? askColor,
    double? askWidth,
    LineDash? askDash,
    Map<ChartType, SeriesStyle>? styles,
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
        showGrid: showGrid ?? this.showGrid,
        showPriceLine: showPriceLine ?? this.showPriceLine,
        showCountdown: showCountdown ?? this.showCountdown,
        showSpread: showSpread ?? this.showSpread,
        showEvents: showEvents ?? this.showEvents,
        showTitle: showTitle ?? this.showTitle,
        showOhlc: showOhlc ?? this.showOhlc,
        showChange: showChange ?? this.showChange,
        showIndicatorValues: showIndicatorValues ?? this.showIndicatorValues,
        showPeriods: showPeriods ?? this.showPeriods,
        periodColor: periodColor ?? this.periodColor,
        periodWidth: periodWidth ?? this.periodWidth,
        periodDash: periodDash ?? this.periodDash,
        bidColor: bidColor ?? this.bidColor,
        bidWidth: bidWidth ?? this.bidWidth,
        bidDash: bidDash ?? this.bidDash,
        askColor: askColor ?? this.askColor,
        askWidth: askWidth ?? this.askWidth,
        askDash: askDash ?? this.askDash,
        styles: styles ?? this.styles,
      );

  /// Switches and the line of the periods are left out at their defaults.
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
        if (!showGrid) 'showGrid': showGrid,
        if (!showPriceLine) 'showPriceLine': showPriceLine,
        if (!showCountdown) 'showCountdown': showCountdown,
        if (!showSpread) 'showSpread': showSpread,
        if (!showEvents) 'showEvents': showEvents,
        if (!showTitle) 'showTitle': showTitle,
        if (!showOhlc) 'showOhlc': showOhlc,
        if (showChange) 'showChange': showChange,
        if (!showIndicatorValues) 'showIndicatorValues': showIndicatorValues,
        if (showPeriods) 'showPeriods': showPeriods,
        if (periodColor != _periodColor) 'periodColor': periodColor,
        if (periodWidth != 1) 'periodWidth': periodWidth,
        if (periodDash != LineDash.dashed) 'periodDash': periodDash.name,
        if (bidColor != null) 'bidColor': bidColor,
        if (bidWidth != 1) 'bidWidth': bidWidth,
        if (bidDash != LineDash.solid) 'bidDash': bidDash.name,
        if (askColor != _askColor) 'askColor': askColor,
        if (askWidth != 1) 'askWidth': askWidth,
        if (askDash != LineDash.dashed) 'askDash': askDash.name,
        if (_ownStyles.isNotEmpty)
          'styles': {
            for (final MapEntry(:key, :value) in _ownStyles)
              key.name: value.toJson()
          },
      };

  Iterable<MapEntry<ChartType, SeriesStyle>> get _ownStyles =>
      styles.entries.where((e) => e.value != const SeriesStyle());

  /// Throws [FormatException] for missing keys, bad colours or sizes. Keys
  /// added in v0.2 may be missing (v0.1 themes): they then come from [light]
  /// or [dark], whichever matches the background's brightness. Missing
  /// switches have their defaults.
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

    bool flag(String key, bool fallback) =>
        j[key] == null ? fallback : readField<bool>(j, key);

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
      showGrid: flag('showGrid', true),
      showPriceLine: flag('showPriceLine', true),
      showCountdown: flag('showCountdown', true),
      showSpread: flag('showSpread', true),
      showEvents: flag('showEvents', true),
      showTitle: flag('showTitle', true),
      showOhlc: flag('showOhlc', true),
      showChange: flag('showChange', false),
      showIndicatorValues: flag('showIndicatorValues', true),
      showPeriods: flag('showPeriods', false),
      periodColor: colorOr('periodColor', _periodColor),
      periodWidth: numOr('periodWidth', 1, 0.5, 10),
      periodDash: j['periodDash'] == null
          ? LineDash.dashed
          : readEnum(j, 'periodDash', LineDash.values),
      bidColor: j['bidColor'] == null ? null : colorOr('bidColor', 0),
      bidWidth: numOr('bidWidth', 1, 0.5, 10),
      bidDash: j['bidDash'] == null
          ? LineDash.solid
          : readEnum(j, 'bidDash', LineDash.values),
      askColor: colorOr('askColor', _askColor),
      askWidth: numOr('askWidth', 1, 0.5, 10),
      askDash: j['askDash'] == null
          ? LineDash.dashed
          : readEnum(j, 'askDash', LineDash.values),
      styles: j['styles'] == null
          ? const {}
          : {
              // Types that only a newer version knows are left out.
              for (final MapEntry(:key, :value)
                  in readField<Map<String, Object?>>(j, 'styles').entries)
                for (final type in ChartType.values)
                  if (type.name == key)
                    type: value is Map<String, Object?>
                        ? SeriesStyle.fromJson(value)
                        : throw FormatException('bad style of "$key"')
            },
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
        showGrid,
        showPriceLine,
        showCountdown,
        showSpread,
        showEvents,
        showTitle,
        showOhlc,
        showChange,
        showIndicatorValues,
        showPeriods,
        periodColor,
        periodWidth,
        periodDash,
        bidColor ?? '',
        bidWidth,
        bidDash,
        askColor,
        askWidth,
        askDash,
        for (final type in ChartType.values) styleOf(type),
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
