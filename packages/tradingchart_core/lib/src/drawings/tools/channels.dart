import 'dart:math' as math;

import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../shape.dart';
import 'helpers.dart';

/// Pairs of lines with a fill between them.
const channelTools = <DrawingTool>[
  FunctionTool('parallelChannel', 3, _parallelChannel, props: infoOff),
  FunctionTool('regressionTrend', 2, _regressionTrend),
  FunctionTool('flatTopBottom', 3, _flatTopBottom),
  FunctionTool('disjointChannel', 3, _disjointChannel),
];

List<Shape> _channel(Drawing d, Pt a, Pt b, Pt a2, Pt b2) => [
      FillShape([a, b, b2, a2]),
      for (final (p, q) in [(a, b), (a2, b2)])
        Segment(p, q,
            extendStart: d.style.extendStart, extendEnd: d.style.extendEnd),
    ];

/// The third anchor sets the distance of the second line.
List<Shape> _parallelChannel(Drawing d, PaneSpace s) {
  final [a, b, c] = pixels(d, s, 3);
  final by = shiftThrough(a, b, c);
  return [
    ..._channel(d, a, b, offset(a, by.x, by.y), offset(b, by.x, by.y)),
    Segment(offset(a, by.x / 2, by.y / 2), offset(b, by.x / 2, by.y / 2),
        extendStart: d.style.extendStart,
        extendEnd: d.style.extendEnd,
        dash: LineDash.dashed),
  ];
}

/// The second line is level, at the third anchor's price.
List<Shape> _flatTopBottom(Drawing d, PaneSpace s) {
  final [a, b, c] = pixels(d, s, 3);
  return _channel(d, a, b, (x: a.x, y: c.y), (x: b.x, y: c.y));
}

/// The second line mirrors the first one's slope and ends at the third
/// anchor's price.
List<Shape> _disjointChannel(Drawing d, PaneSpace s) {
  final [a, b, c] = pixels(d, s, 3);
  return _channel(d, a, b, (x: a.x, y: c.y + b.y - a.y), (x: b.x, y: c.y));
}

/// Most bars a regression reads.
const _maxReads = 5000;

/// The least squares line of the closes between the anchors' times, two
/// standard deviations each side, and Pearson's R.
// ponytail: recomputed on each paint; over 5000 bars it samples evenly.
List<Shape> _regressionTrend(Drawing d, PaneSpace s) {
  final i = s.indexOf(d.anchors[0].time), j = s.indexOf(d.anchors[1].time);
  if (!(i.isFinite && j.isFinite)) return const [];
  final n = s.bars.length;
  final first = math.max(0, math.min(i, j).ceil());
  final last = math.min(n - 1, math.max(i, j).floor());
  if (last - first < 1) return const [];
  final step = ((last - first + 1) / _maxReads).ceil();
  var count = 0;
  var sx = 0.0, sy = 0.0, sxx = 0.0, sxy = 0.0, syy = 0.0;
  // Offsets from the first bar and close keep the sums exact.
  final y0 = s.bars.close(first);
  for (var k = first; k <= last; k += step) {
    final x = (k - first).toDouble();
    final y = k == first ? 0.0 : s.bars.close(k) - y0;
    count++;
    sx += x;
    sy += y;
    sxx += x * x;
    sxy += x * y;
    syy += y * y;
  }
  final vx = sxx - sx * sx / count;
  final vy = math.max(0.0, syy - sy * sy / count);
  final cov = sxy - sx * sy / count;
  final slope = cov / vx, base = y0 + (sy - slope * sx) / count;
  final deviation = math.sqrt(math.max(0.0, vy - slope * cov) / count);
  final r = vy == 0 ? 0.0 : cov / math.sqrt(vx * vy);
  Pt at(int k, double off) => (
        x: s.viewport.indexToX(k.toDouble(), s.width),
        y: s.scale.priceToY(base + slope * (k - first) + off)
      );
  final up = deviation * 2;
  return [
    ..._channel(d, at(first, up), at(last, up), at(first, -up), at(last, -up)),
    Segment(at(first, 0), at(last, 0),
        extendStart: d.style.extendStart,
        extendEnd: d.style.extendEnd,
        dash: LineDash.dashed),
    label(offset(at(first, -up), 0, 14), 'R ${r.toStringAsFixed(3)}',
        align: ShapeTextAlign.left),
  ];
}
