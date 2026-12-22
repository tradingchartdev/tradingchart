import 'package:tradingchart_core/tradingchart_core.dart';

import 'legend.dart';

/// A symbol that is compared with the chart's own, as a line of its closes.
/// Immutable.
final class ComparedSeries {
  const ComparedSeries(
      {required this.id,
      String? name,
      required this.color,
      this.width = 2,
      this.hidden = false,
      this.note,
      this.canRetry = false})
      : name = name ?? id;

  /// Throws [FormatException] for anything that is not one.
  factory ComparedSeries.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('compared symbol must be a JSON object');
    }
    final id = readField<String>(json, 'symbol'),
        width = readNum(json, 'width');
    if (id.isEmpty) throw const FormatException('compared symbol without id');
    if (!(width >= 1 && width <= 4)) {
      throw FormatException('"width" must be 1 to 4, got $width');
    }
    return ComparedSeries(
        id: id,
        color: readInt(json, 'color'),
        width: width,
        hidden: readField<bool>(json, 'hidden'));
  }

  final String id;

  /// What the legend shows. Default: [id].
  final String name;

  /// ARGB.
  final int color;

  /// 1 to 4.
  final double width;
  final bool hidden;

  /// Shown in place of the value, such as an error.
  final String? note;

  /// A button to try again after the [note].
  final bool canRetry;

  ComparedSeries copyWith(
          {String? name, int? color, double? width, bool? hidden}) =>
      ComparedSeries(
          id: id,
          name: name ?? this.name,
          color: color ?? this.color,
          width: width ?? this.width,
          hidden: hidden ?? this.hidden,
          note: note,
          canRetry: canRetry);

  /// With another [note], or without one.
  ComparedSeries noted(String? note, {bool canRetry = false}) => ComparedSeries(
      id: id,
      name: name,
      color: color,
      width: width,
      hidden: hidden,
      note: note,
      canRetry: canRetry);

  /// Without the name and the note, which come anew with the bars.
  Map<String, Object?> toJson() =>
      {'symbol': id, 'color': color, 'width': width, 'hidden': hidden};
}

/// All that a chart compares. Immutable: every change makes another one.
final class Comparison {
  const Comparison({this.series = const [], this.scaleBefore});

  /// Broken entries, equal ids and those after the fifth are left out;
  /// [onError] hears of the broken ones. Throws [FormatException] for
  /// anything but a map.
  factory Comparison.fromJson(Object? json,
      {void Function(Object error, StackTrace stack)? onError}) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('compare must be a JSON object');
    }
    T? read<T>(T? Function() parse) {
      try {
        return parse();
      } on FormatException catch (e, s) {
        onError?.call(e, s);
        return null;
      }
    }

    final series = <String, ComparedSeries>{};
    final all = read(() => json['symbols'] == null
        ? null
        : readField<List<Object?>>(json, 'symbols'));
    for (final e in all ?? const <Object?>[]) {
      final s = read(() => ComparedSeries.fromJson(e));
      if (s != null && series.length < maxSeries) {
        series.putIfAbsent(s.id, () => s);
      }
    }
    return Comparison(
        series: List.unmodifiable(series.values),
        scaleBefore: read(() => json['scaleBefore'] == null
            ? null
            : readEnum(json, 'scaleBefore', ScaleMode.values)));
  }

  static const maxSeries = 5;

  /// Bottom to top.
  final List<ComparedSeries> series;

  /// The main pane's scale before the first one was added, while that made it
  /// percent. It comes back after the last one is removed.
  final ScaleMode? scaleBefore;

  Map<String, Object?> toJson() => {
        'symbols': [for (final s in series) s.toJson()],
        if (scaleBefore != null) 'scaleBefore': scaleBefore!.name,
      };
}

/// A change as text: `+1.25%`, `-0.40%`, `+12.35K%`.
String changeText(double percent) {
  final text = formatCompact(percent);
  if (text == '-0.00') return '0.00%';
  return '${percent > 0 && text != '0.00' ? '+' : ''}$text%';
}

/// The closes of [own] at the bars of [main]: at bar i that of the last one
/// that starts at or before the middle of i. NaN before the first. Ask for
/// bars from [first] on, never for an earlier one than before.
double Function(int i) closesAt(
    BarData main, BarData own, double step, int first) {
  final half = step / 2, from = main.time(first) + half;
  var lo = 0, hi = own.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    own.time(mid) <= from ? lo = mid + 1 : hi = mid;
  }
  var j = lo - 1;
  return (i) {
    final t = main.time(i) + half;
    while (j + 1 < own.length && own.time(j + 1) <= t) {
      j++;
    }
    return j < 0 ? double.nan : own.close(j);
  };
}
