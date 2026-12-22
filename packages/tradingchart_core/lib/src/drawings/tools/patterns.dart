import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../shape.dart';
import 'helpers.dart';

/// Named points joined by lines.
const patternTools = <DrawingTool>[
  FunctionTool('xabcd', 5, _xabcd),
  FunctionTool('cypher', 5, _cypher),
  FunctionTool('headAndShoulders', 7, _headAndShoulders),
  FunctionTool('abcd', 4, _abcd),
  FunctionTool('trianglePattern', 4, _triangle),
  FunctionTool('threeDrives', 7, _threeDrives),
  FunctionTool('elliottImpulse', 6, _impulse),
  FunctionTool('elliottCorrection', 4, _correction),
  FunctionTool('elliottTriangle', 6, _waveTriangle),
  FunctionTool('elliottDoubleCombo', 4, _doubleCombo),
  FunctionTool('elliottTripleCombo', 6, _tripleCombo),
];

/// A leg between two points, by index.
typedef _Leg = (int, int);

/// The path through as many anchors as [names], a name at each ('' for none),
/// [fills] by index and the price [ratios] of a leg to another, each written
/// on a dashed line [on].
List<Shape> _named(Drawing d, PaneSpace s, List<String> names,
    {List<List<int>> fills = const [],
    List<({_Leg on, _Leg leg, _Leg to})> ratios = const []}) {
  final p = pixels(d, s, names.length);
  double size(_Leg l) => (d.anchors[l.$2].price - d.anchors[l.$1].price).abs();
  final shown = [
    for (final r in ratios)
      if (size(r.to) > 0)
        (a: p[r.on.$1], b: p[r.on.$2], value: size(r.leg) / size(r.to))
  ];
  return [
    for (final f in fills) FillShape([for (final i in f) p[i]]),
    Polyline(p),
    for (final r in shown) Segment(r.a, r.b, dash: LineDash.dashed),
    for (var i = 0; i < names.length; i++)
      if (names[i] != '')
        label(offset(p[i], 0, _isPeak(p, i) ? -14 : 14), names[i]),
    for (final r in shown) label(middle(r.a, r.b), r.value.toStringAsFixed(3)),
  ];
}

/// Whether point [i] is above the middle of its neighbours.
bool _isPeak(List<Pt> p, int i) {
  final before = p[i > 0 ? i - 1 : i + 1].y;
  final after = p[i < p.length - 1 ? i + 1 : i - 1].y;
  return p[i].y < (before + after) / 2;
}

const _xabcdNames = ['X', 'A', 'B', 'C', 'D'];
const _xabcdFills = [
  [0, 1, 2],
  [2, 3, 4]
];

List<Shape> _xabcd(Drawing d, PaneSpace s) =>
    _named(d, s, _xabcdNames, fills: _xabcdFills, ratios: const [
      (on: (0, 2), leg: (1, 2), to: (0, 1)),
      (on: (1, 3), leg: (2, 3), to: (1, 2)),
      (on: (2, 4), leg: (3, 4), to: (2, 3)),
      (on: (0, 4), leg: (1, 4), to: (0, 1)),
    ]);

List<Shape> _cypher(Drawing d, PaneSpace s) =>
    _named(d, s, _xabcdNames, fills: _xabcdFills, ratios: const [
      (on: (0, 2), leg: (1, 2), to: (0, 1)),
      (on: (0, 3), leg: (0, 3), to: (0, 1)),
      (on: (2, 4), leg: (3, 4), to: (0, 3)),
    ]);

List<Shape> _abcd(Drawing d, PaneSpace s) => _named(d, s, const [
      'A',
      'B',
      'C',
      'D'
    ], ratios: const [
      (on: (0, 2), leg: (1, 2), to: (0, 1)),
      (on: (1, 3), leg: (2, 3), to: (1, 2)),
    ]);

/// The neckline runs through the third and fifth point.
List<Shape> _headAndShoulders(Drawing d, PaneSpace s) => [
      ..._named(d, s, const [
        '',
        'Left shoulder',
        '',
        'Head',
        '',
        'Right shoulder',
        ''
      ], fills: const [
        [0, 1, 2],
        [2, 3, 4],
        [4, 5, 6]
      ]),
      Segment(s.toPixel(d.anchors[2]), s.toPixel(d.anchors[4]),
          extendStart: true, extendEnd: true, dash: LineDash.dashed),
    ];

List<Shape> _threeDrives(Drawing d, PaneSpace s) => _named(d, s, const [
      '',
      '1',
      '',
      '2',
      '',
      '3',
      ''
    ], ratios: const [
      (on: (1, 3), leg: (2, 3), to: (1, 2)),
      (on: (3, 5), leg: (4, 5), to: (3, 4)),
    ]);

/// Lines through the first and third, and second and fourth point, up to
/// where they meet when that lies ahead.
List<Shape> _triangle(Drawing d, PaneSpace s) {
  final [a, b, c, e] = pixels(d, s, 4);
  final ux = c.x - a.x, uy = c.y - a.y, vx = e.x - b.x, vy = e.y - b.y;
  final cross = ux * vy - uy * vx;
  final t = ((b.x - a.x) * vy - (b.y - a.y) * vx) / cross;
  final u = ((b.x - a.x) * uy - (b.y - a.y) * ux) / cross;
  final ahead = t.isFinite && u.isFinite && t >= 1 && u >= 1;
  return [
    ..._named(d, s, const ['A', 'B', 'C', 'D']),
    Segment(a, ahead ? between(a, c, t) : c),
    Segment(b, ahead ? between(a, c, t) : e),
  ];
}

List<Shape> _impulse(Drawing d, PaneSpace s) =>
    _named(d, s, const ['(0)', '(1)', '(2)', '(3)', '(4)', '(5)']);

List<Shape> _correction(Drawing d, PaneSpace s) =>
    _named(d, s, const ['(0)', '(A)', '(B)', '(C)']);

List<Shape> _waveTriangle(Drawing d, PaneSpace s) =>
    _named(d, s, const ['(0)', '(A)', '(B)', '(C)', '(D)', '(E)']);

List<Shape> _doubleCombo(Drawing d, PaneSpace s) =>
    _named(d, s, const ['(0)', '(W)', '(X)', '(Y)']);

List<Shape> _tripleCombo(Drawing d, PaneSpace s) =>
    _named(d, s, const ['(0)', '(W)', '(X)', '(Y)', '(X)', '(Z)']);
