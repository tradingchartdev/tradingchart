import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

/// A line between charts. [band] null: between the rows (or columns) [at] and
/// `at + 1`; else between two charts in row (or column) [band]. A [vertical]
/// one moves sideways.
typedef LayoutLine = ({int? band, int at, Rect rect, bool vertical});

/// How up to [maxCharts] charts share the screen: rows with a number of
/// charts in each, or columns with a number of charts in each. Immutable.
@immutable
final class ChartLayout {
  const ChartLayout._(this.rows, this.counts, this.outer, this.inner);

  /// `r2,3`: two rows, with 2 and 3 charts. `c1,2`: two columns, with 1 and 2.
  /// All sizes are equal. Throws [FormatException].
  factory ChartLayout.parse(String text) {
    final counts = _text.hasMatch(text)
        ? [for (final n in text.substring(1).split(',')) int.parse(n)]
        : const <int>[];
    final total = counts.fold(0, (a, b) => a + b);
    if (total < 1 || total > maxCharts) {
      throw FormatException('not a layout: "$text"');
    }
    return ChartLayout._(text[0] == 'r' || total == 1, counts,
        _even(counts.length), [for (final n in counts) _even(n)]);
  }

  /// Throws [FormatException].
  factory ChartLayout.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('layout must be a JSON object');
    }
    final l = ChartLayout.parse(readField<String>(json, 'layout'));
    final inner = readField<List<Object?>>(json, 'inner');
    if (inner.length != l.counts.length) {
      throw const FormatException('"inner" does not fit the layout');
    }
    return ChartLayout._(
        l.rows, l.counts, _weights(json['outer'], l.counts.length), [
      for (final (i, n) in l.counts.indexed) _weights(inner[i], n),
    ]);
  }

  static final _text = RegExp(r'^[rc][1-9](,[1-9])*$');
  static const maxCharts = 5;

  /// Pixels between two charts.
  static const gap = 4.0;

  /// The smallest a chart gets by dragging.
  static const _min = 80.0;

  static final single = ChartLayout.parse('r1');

  /// What the layout menu offers, by number of charts.
  static final Map<int, List<ChartLayout>> menu = {
    for (final MapEntry(:key, :value) in const {
      1: 'r1',
      2: 'c1,1 r1,1',
      3: 'c1,1,1 r1,1,1 c1,2 c2,1 r2,1 r1,2',
      4: 'r2,2 r1,1,1,1 c1,1,1,1 c1,3 c3,1 r1,3 r3,1 c1,1,2 c2,1,1 r2,1,1',
      5: 'r1,4 c1,1,1,1,1 r1,1,1,1,1 c1,4 c4,1 r2,3 r3,2 r4,1 c1,1,3 c3,1,1',
    }.entries)
      key: [for (final t in value.split(' ')) ChartLayout.parse(t)],
  };

  static List<double> _even(int n) => List.filled(n, 1);

  static List<double> _weights(Object? json, int n) {
    if (json is! List<Object?> || json.length != n) {
      throw FormatException('not $n sizes: $json');
    }
    return [
      for (final w in json)
        w is num && w.isFinite && w > 0
            ? w.toDouble()
            : throw FormatException('not a size: $w')
    ];
  }

  /// True: rows with charts side by side. False: columns with charts on top
  /// of each other.
  final bool rows;

  /// Charts in each row (or column).
  final List<int> counts;

  /// Shares of the rows (or columns), and of the charts in each.
  final List<double> outer;
  final List<List<double>> inner;

  int get count => counts.fold(0, (a, b) => a + b);
  String get text => '${rows ? 'r' : 'c'}${counts.join(',')}';

  /// Starts and lengths of [weights] on [length] px.
  static List<(double, double)> _split(
      double length, List<double> weights, double gap) {
    final room = math.max(0.0, length - gap * (weights.length - 1));
    final sum = weights.fold(0.0, (a, b) => a + b);
    final out = <(double, double)>[];
    var at = 0.0;
    for (final w in weights) {
      out.add((at, room * w / sum));
      at += out.last.$2 + gap;
    }
    return out;
  }

  Rect _rect((double, double) band, (double, double) part) => rows
      ? Rect.fromLTWH(part.$1, band.$1, part.$2, band.$2)
      : Rect.fromLTWH(band.$1, part.$1, band.$2, part.$2);

  /// Where the charts go, row by row (or column by column).
  List<Rect> rects(Size size, {double gap = 0}) {
    final (across, along) =
        rows ? (size.height, size.width) : (size.width, size.height);
    return [
      for (final (i, band) in _split(across, outer, gap).indexed)
        for (final part in _split(along, inner[i], gap)) _rect(band, part),
    ];
  }

  /// The lines between the charts, for a view with [gap] px between them.
  List<LayoutLine> lines(Size size) {
    final (across, along) =
        rows ? (size.height, size.width) : (size.width, size.height);
    final bands = _split(across, outer, gap);
    return [
      for (final (i, (start, length)) in bands.indexed) ...[
        if (i < bands.length - 1)
          (
            band: null,
            at: i,
            rect: _rect((start + length, gap), (0, along)),
            vertical: !rows
          ),
        for (final (j, (from, part)) in _split(along, inner[i], gap).indexed)
          if (j < counts[i] - 1)
            (
              band: i,
              at: j,
              rect: _rect((start, length), (from + part, gap)),
              vertical: rows
            ),
      ]
    ];
  }

  ChartLayout _with(int? band, List<double> weights) =>
      ChartLayout._(rows, counts, band == null ? weights : outer, [
        for (final (i, w) in inner.indexed) i == band ? weights : w,
      ]);

  /// With line [l] moved [by] px down or to the right, in a view of [size].
  ChartLayout dragged(LayoutLine l, double by, Size size) {
    final weights = l.band == null ? outer : inner[l.band!];
    final parts = _split(l.vertical ? size.width : size.height, weights, gap);
    final a = parts[l.at].$2, b = parts[l.at + 1].$2;
    if (a + b <= 0) return this;
    final next =
        (a + by).clamp(math.min(_min, a), a + b - math.min(_min, b)).toDouble();
    final both = weights[l.at] + weights[l.at + 1];
    return _with(l.band, [
      for (final (i, w) in weights.indexed)
        i == l.at
            ? both * next / (a + b)
            : i == l.at + 1
                ? both * (a + b - next) / (a + b)
                : w
    ]);
  }

  /// With equal sizes along line [l].
  ChartLayout evened(LayoutLine l) => _with(
      l.band, _even(l.band == null ? outer.length : inner[l.band!].length));

  Map<String, Object?> toJson() =>
      {'layout': text, 'outer': outer, 'inner': inner};

  @override
  bool operator ==(Object other) =>
      other is ChartLayout &&
      other.text == text &&
      listEquals(other.outer, outer) &&
      [for (var i = 0; i < inner.length; i++) i]
          .every((i) => listEquals(other.inner[i], inner[i]));

  @override
  int get hashCode => Object.hash(
      text, Object.hashAll(outer), Object.hashAll(inner.map(Object.hashAll)));

  @override
  String toString() => 'ChartLayout($text)';
}
