import 'dart:math' as math;

import '../bar_series.dart';
import '../json.dart';
import '../model/pane_layout.dart';

/// A point on the chart: time (UTC ms, may lie between or beyond the bars)
/// and price.
typedef Anchor = ({double time, double price});

/// The bar whose [high] or low an anchor was put on: that [price], and the
/// bar's length in ms. It started at the anchor's time.
typedef AnchorBar = ({bool high, double price, int length});

/// How a drawing's lines are stroked.
enum LineDash { solid, dashed, dotted }

/// Colours, widths and text of one drawing. Immutable.
final class DrawingStyle {
  const DrawingStyle({
    this.lineColor = 0xFF2962FF,
    this.lineWidth = 2,
    this.dash = LineDash.solid,
    this.fillColor = 0x332962FF,
    this.textColor = 0xFF2962FF,
    this.textSize = 14,
    this.extendStart = false,
    this.extendEnd = false,
  });

  /// Missing keys take the defaults. Throws [FormatException] for wrong
  /// types, a line width outside 0.5..20 or a text size outside 6..96.
  factory DrawingStyle.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('style must be a JSON object');
    }
    const d = DrawingStyle();
    T opt<T>(String key, T fallback) =>
        json[key] == null ? fallback : readField<T>(json, key);
    final s = DrawingStyle(
      lineColor: opt('lineColor', d.lineColor),
      lineWidth:
          json['lineWidth'] == null ? d.lineWidth : readNum(json, 'lineWidth'),
      dash: json['dash'] == null
          ? d.dash
          : readEnum(json, 'dash', LineDash.values),
      fillColor: opt('fillColor', d.fillColor),
      textColor: opt('textColor', d.textColor),
      textSize:
          json['textSize'] == null ? d.textSize : readNum(json, 'textSize'),
      extendStart: opt('extendStart', d.extendStart),
      extendEnd: opt('extendEnd', d.extendEnd),
    );
    if (!(s.lineWidth >= 0.5 && s.lineWidth <= 20)) {
      throw FormatException('bad lineWidth ${s.lineWidth}');
    }
    if (!(s.textSize >= 6 && s.textSize <= 96)) {
      throw FormatException('bad textSize ${s.textSize}');
    }
    return s;
  }

  DrawingStyle copyWith({
    int? lineColor,
    double? lineWidth,
    LineDash? dash,
    int? fillColor,
    int? textColor,
    double? textSize,
    bool? extendStart,
    bool? extendEnd,
  }) =>
      DrawingStyle(
        lineColor: lineColor ?? this.lineColor,
        lineWidth: lineWidth ?? this.lineWidth,
        dash: dash ?? this.dash,
        fillColor: fillColor ?? this.fillColor,
        textColor: textColor ?? this.textColor,
        textSize: textSize ?? this.textSize,
        extendStart: extendStart ?? this.extendStart,
        extendEnd: extendEnd ?? this.extendEnd,
      );

  final int lineColor;
  final double lineWidth;
  final LineDash dash;
  final int fillColor;
  final int textColor;
  final double textSize;

  /// Continue a line past its first / last anchor to the pane's edge.
  final bool extendStart;
  final bool extendEnd;

  Map<String, Object?> toJson() => {
        'lineColor': lineColor,
        'lineWidth': lineWidth,
        'dash': dash.name,
        'fillColor': fillColor,
        'textColor': textColor,
        'textSize': textSize,
        'extendStart': extendStart,
        'extendEnd': extendEnd,
      };
}

/// Units of [TimeframeRange], with their JSON codes.
enum TimeframeUnit {
  seconds('s', 1000),
  minutes('m', 60000),
  hours('h', 3600000),
  days('D', 86400000),
  weeks('W', 604800000),
  months('M', 2592000000); // 30 days

  const TimeframeUnit(this.code, this.ms);

  final String code;
  final int ms;
}

/// Bar intervals from [from] to [to] [unit]s, both included.
final class TimeframeRange {
  const TimeframeRange(this.unit, this.from, this.to);

  /// Throws [FormatException] unless `1 <= from <= to`.
  factory TimeframeRange.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('timeframe range must be a JSON object');
    }
    final code = readField<String>(json, 'unit');
    final unit = TimeframeUnit.values.firstWhere((u) => u.code == code,
        orElse: () => throw FormatException('unknown unit "$code"'));
    final r = TimeframeRange(unit, readInt(json, 'from'), readInt(json, 'to'));
    if (!(r.from >= 1 && r.from <= r.to)) {
      throw FormatException('bad range ${r.from}..${r.to}');
    }
    return r;
  }

  final TimeframeUnit unit;
  final int from;
  final int to;

  bool contains(Duration interval) {
    final ms = interval.inMilliseconds;
    // A month is 28 to 31 days long.
    final isMonth = unit == TimeframeUnit.months;
    const day = Duration.millisecondsPerDay;
    return ms >= from * (isMonth ? 28 * day : unit.ms) &&
        ms <= to * (isMonth ? 31 * day : unit.ms);
  }

  Map<String, Object?> toJson() => {'unit': unit.code, 'from': from, 'to': to};
}

/// One drawing: a tool, its anchors and its look. Immutable; the controller
/// keeps the current set.
final class Drawing {
  const Drawing({
    required this.id,
    required this.tool,
    this.name,
    this.paneId = PaneLayout.mainId,
    required this.anchors,
    this.anchorBars = const [],
    this.style = const DrawingStyle(),
    this.props = const {},
    this.locked = false,
    this.hidden = false,
    this.visibleOn = const [],
    this.z = 0,
  });

  /// Throws [FormatException] for anything that is not a valid drawing. The
  /// tool is not checked here (see [DrawingSet.fromJson]).
  factory Drawing.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('drawing must be a JSON object');
    }
    bool flag(String key) =>
        json[key] == null ? false : readField<bool>(json, key);
    return Drawing(
      id: readField<String>(json, 'id'),
      tool: readField<String>(json, 'tool'),
      name: json['name'] == null ? null : readField<String>(json, 'name'),
      paneId: json['pane'] == null
          ? PaneLayout.mainId
          : readField<String>(json, 'pane'),
      anchors: [
        for (final a in readField<List<Object?>>(json, 'anchors')) _anchor(a)
      ],
      anchorBars: json['bars'] == null
          ? const []
          : [
              for (final b in readField<List<Object?>>(json, 'bars'))
                b == null ? null : _anchorBar(b)
            ],
      style: json['style'] == null
          ? const DrawingStyle()
          : DrawingStyle.fromJson(json['style']),
      props: json['props'] == null
          ? const {}
          : readField<Map<String, Object?>>(json, 'props'),
      locked: flag('locked'),
      hidden: flag('hidden'),
      visibleOn: json['visibleOn'] == null
          ? const []
          : [
              for (final r in readField<List<Object?>>(json, 'visibleOn'))
                TimeframeRange.fromJson(r)
            ],
      z: json['z'] == null ? 0 : readInt(json, 'z'),
    );
  }

  final String id;

  /// [DrawingTool.type] of the tool that draws it.
  final String tool;

  /// The user's own name for it, if any.
  final String? name;
  final String paneId;
  final List<Anchor> anchors;

  /// For each anchor the bar it is on; null, or missing: none that is known.
  final List<AnchorBar?> anchorBars;
  final DrawingStyle style;

  /// Tool-specific settings (fib levels, text, ...), plain JSON values.
  final Map<String, Object?> props;
  final bool locked;
  final bool hidden;

  /// Intervals it shows on; empty means all.
  final List<TimeframeRange> visibleOn;

  /// Stacking order: higher is drawn later (on top).
  final int z;

  /// Whether it shows on bars of [interval] (always when unknown).
  bool visibleFor(Duration? interval) =>
      visibleOn.isEmpty ||
      interval == null ||
      visibleOn.any((r) => r.contains(interval));

  /// This drawing on [bars] of [interval] ms. An anchor on the high or low of
  /// a longer bar moves to the bar within it that made that price; it stays
  /// where [bars] do not go back so far.
  // ponytail: looks through the bars at each call; keep the result if a chart
  // ever has hundreds of such drawings.
  Drawing onBars(BarData bars, double interval) {
    if (bars.isEmpty) return this;
    List<Anchor>? moved;
    for (var i = 0; i < math.min(anchors.length, anchorBars.length); i++) {
      final on = anchorBars[i], a = anchors[i];
      if (on == null || interval >= on.length || bars.time(0) > a.time) {
        continue;
      }
      int? best;
      for (var k = bars.countUntil(a.time - 1);
          k < bars.length && bars.time(k) < a.time + on.length;
          k++) {
        final v = on.high ? bars.high(k) : -bars.low(k);
        // The bar may have gone further after the anchor was put there.
        final there = v >= (on.high ? on.price : -on.price);
        if (there ||
            best == null ||
            v > (on.high ? bars.high(best) : -bars.low(best))) {
          best = k;
        }
        if (there) break;
      }
      if (best == null || bars.time(best) == a.time) continue;
      (moved ??= [...anchors])[i] = (time: bars.time(best), price: a.price);
    }
    return moved == null ? this : copyWith(anchors: moved);
  }

  /// An empty [name] clears it. Anchors that change lose their [anchorBars],
  /// unless those are given too.
  Drawing copyWith({
    String? name,
    String? paneId,
    List<Anchor>? anchors,
    List<AnchorBar?>? anchorBars,
    DrawingStyle? style,
    Map<String, Object?>? props,
    bool? locked,
    bool? hidden,
    List<TimeframeRange>? visibleOn,
    int? z,
  }) =>
      Drawing(
        id: id,
        tool: tool,
        name: name == null ? this.name : (name.isEmpty ? null : name),
        paneId: paneId ?? this.paneId,
        anchors: anchors ?? this.anchors,
        anchorBars: anchorBars ??
            (anchors == null || this.anchorBars.isEmpty
                ? this.anchorBars
                : [
                    for (final (i, a) in anchors.indexed)
                      i < this.anchorBars.length && a == this.anchors[i]
                          ? this.anchorBars[i]
                          : null
                  ]),
        style: style ?? this.style,
        props: props ?? this.props,
        locked: locked ?? this.locked,
        hidden: hidden ?? this.hidden,
        visibleOn: visibleOn ?? this.visibleOn,
        z: z ?? this.z,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'tool': tool,
        if (name != null) 'name': name,
        'pane': paneId,
        'anchors': [
          for (final a in anchors) [a.time, a.price]
        ],
        if (anchorBars.any((b) => b != null))
          'bars': [
            for (final b in anchorBars)
              b == null ? null : [b.high ? 'high' : 'low', b.price, b.length]
          ],
        'style': style.toJson(),
        'props': props,
        'locked': locked,
        'hidden': hidden,
        'visibleOn': [for (final r in visibleOn) r.toJson()],
        'z': z,
      };
}

AnchorBar _anchorBar(Object? b) {
  if (b case [final String side && ('high' || 'low'), final num p, final int l]
      when p.isFinite && l > 0) {
    return (high: side == 'high', price: p.toDouble(), length: l);
  }
  throw const FormatException('an anchor bar is ["high" or "low", price, ms]');
}

Anchor _anchor(Object? a) {
  if (a is List<Object?> && a.length == 2) {
    final t = a[0], p = a[1];
    if (t is num && p is num && t.isFinite && p.isFinite) {
      return (time: t.toDouble(), price: p.toDouble());
    }
  }
  throw const FormatException('an anchor is [time, price], finite numbers');
}
