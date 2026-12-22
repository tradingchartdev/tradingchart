import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../props.dart';
import '../shape.dart';
import 'helpers.dart';

const _levels = [
  (0.25, false),
  (0.382, false),
  (0.5, true),
  (0.618, false),
  (0.75, false),
  (1.0, true),
];

/// A median line from a handle through the middle of the second and third
/// anchor, with parallel lines at levels: 1 passes through those anchors.
const pitchforkTools = <DrawingTool>[
  FunctionTool('pitchfork', 3, _andrews, levels: _levels),
  FunctionTool('schiffPitchfork', 3, _schiff, levels: _levels),
  FunctionTool('modifiedSchiffPitchfork', 3, _modifiedSchiff, levels: _levels),
  FunctionTool('insidePitchfork', 3, _inside, levels: _levels),
];

List<Shape> _andrews(Drawing d, PaneSpace s) => _fork(d, s, (a, b) => a);

List<Shape> _schiff(Drawing d, PaneSpace s) =>
    _fork(d, s, (a, b) => (x: a.x, y: (a.y + b.y) / 2));

List<Shape> _modifiedSchiff(Drawing d, PaneSpace s) => _fork(d, s, middle);

List<Shape> _inside(Drawing d, PaneSpace s) => _fork(d, s, middle, reach: 0.5);

/// [handle]: where the median starts. [reach]: how far level 1 is, as a
/// share of the way to the second and third anchor.
List<Shape> _fork(Drawing d, PaneSpace s, Pt Function(Pt a, Pt b) handle,
    {double reach = 1}) {
  final [a, b, c] = pixels(d, s, 3);
  final from = handle(a, b), m = middle(b, c);
  final length = distance(from, m);
  if (!(length > 1e-6)) return const [];
  // Far enough to leave the pane from wherever the fork starts.
  final far =
      (m.x.abs() + m.y.abs() + (s.width + s.bottom - s.top) * 2) / length;
  final dx = (m.x - from.x) * far, dy = (m.y - from.y) * far;
  final levels = levelsProp(d, _levels);
  return [
    for (final l in levels) ...[
      FillShape([
        between(m, b, l.value * reach),
        offset(between(m, b, l.value * reach), dx, dy),
        offset(between(m, c, l.value * reach), dx, dy),
        between(m, c, l.value * reach),
      ], color: argbWithAlpha(l.color, 0x18)),
    ],
    Segment(from, m, extendEnd: true),
    for (final l in levels)
      for (final side in [b, c])
        () {
          final p = between(m, side, l.value * reach);
          return Segment(p, offset(p, m.x - from.x, m.y - from.y),
              extendEnd: true, color: l.color);
        }(),
    Segment(b, c),
    if (from != a) Segment(a, b, dash: LineDash.dotted),
  ];
}
