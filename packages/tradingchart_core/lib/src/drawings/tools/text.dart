import 'dart:math' as math;

import '../drawing.dart';
import '../drawing_tool.dart';
import '../pane_space.dart';
import '../props.dart';
import '../shape.dart';
import 'helpers.dart';

const _boxed = DrawingStyle(textColor: 0xFFFFFFFF);
const _text = {'text': 'Text'};

/// Texts and marks. The text is `props['text']`; boxes take the line colour.
const textTools = <DrawingTool>[
  FunctionTool('text', 1, _plain, props: _text),
  FunctionTool('anchoredText', 1, _plain, props: _text, paneFixed: true),
  FunctionTool('note', 1, _note, defaultStyle: _boxed, props: _text),
  FunctionTool('callout', 2, _callout, defaultStyle: _boxed, props: _text),
  FunctionTool('priceLabel', 1, _priceLabel, defaultStyle: _boxed),
  FunctionTool('flag', 1, _flag),
  FunctionTool('signpost', 1, _signpost, defaultStyle: _boxed, props: _text),
  FunctionTool('balloon', 1, _balloon, defaultStyle: _boxed, props: _text),
];

String _textOf(Drawing d) => textProp(d, 'text', 'Text');

List<Shape> _plain(Drawing d, PaneSpace s) =>
    [TextShape(s.toPixel(d.anchors[0]), _textOf(d), size: d.style.textSize)];

TextShape _box(Drawing d, Pt at, String text) => TextShape(at, text,
    size: d.style.textSize,
    align: ShapeTextAlign.center,
    background: argbWithAlpha(d.style.lineColor, 0xFF),
    padding: 8);

/// The box with its bottom edge [gap] px above [p], however many lines.
TextShape _boxAbove(Drawing d, Pt p, double gap) {
  final text = _textOf(d);
  final height = textBox(TextShape(p, text, size: d.style.textSize));
  return _box(
      d, offset(p, 0, -gap - 4 - (height.bottom - height.top) / 2), text);
}

/// A dot on the anchor, joined to the text above it.
List<Shape> _note(Drawing d, PaneSpace s) {
  final p = s.toPixel(d.anchors[0]);
  return [
    FillShape(ellipsePoints(p, 4, 4), color: d.style.lineColor),
    Segment(p, offset(p, 0, -20)),
    _boxAbove(d, p, 20),
  ];
}

List<Shape> _callout(Drawing d, PaneSpace s) {
  final [tip, at] = pixels(d, s, 2);
  return [
    Segment(tip, at),
    FillShape(ellipsePoints(tip, 3, 3), color: d.style.lineColor),
    _box(d, at, _textOf(d)),
  ];
}

List<Shape> _priceLabel(Drawing d, PaneSpace s) {
  final p = s.toPixel(d.anchors[0]);
  final text = s.formatPrice(d.anchors[0].price);
  return [
    ..._tail(d, p, 14),
    _box(d, offset(p, 0, -14 - d.style.textSize * 0.6), text),
  ];
}

/// A triangle from the anchor up into a box [height] px above it.
List<Shape> _tail(Drawing d, Pt p, double height) => [
      FillShape([p, offset(p, -7, -height), offset(p, 7, -height)],
          color: argbWithAlpha(d.style.lineColor, 0xFF)),
    ];

List<Shape> _balloon(Drawing d, PaneSpace s) {
  final p = s.toPixel(d.anchors[0]);
  return [..._tail(d, p, 14), _boxAbove(d, p, 12)];
}

List<Shape> _flag(Drawing d, PaneSpace s) {
  final p = s.toPixel(d.anchors[0]);
  return [
    Segment(p, offset(p, 0, -28)),
    FillShape([
      offset(p, 0, -28),
      offset(p, 18, -28),
      offset(p, 13, -22),
      offset(p, 18, -16),
      offset(p, 0, -16),
    ], color: d.style.lineColor),
  ];
}

List<Shape> _signpost(Drawing d, PaneSpace s) {
  final p = s.toPixel(d.anchors[0]);
  return [Segment(p, offset(p, 0, -60)), _boxAbove(d, p, 60)];
}

/// The icon tool: `props['name']` is one of [iconNames], `props['size']` its
/// side in pixels. Drawn as paths, no font or image.
const iconTool =
    FunctionTool('icon', 1, _icon, props: {'name': 'star', 'size': 24});

/// The built-in icons.
final List<String> iconNames = List.unmodifiable(_icons.keys);

List<Shape> _icon(Drawing d, PaneSpace s) {
  final p = s.toPixel(d.anchors[0]);
  final k = numProp(d, 'size', 24).clamp(8, 400) / 24;
  final icon = _icons[textProp(d, 'name', 'star')] ?? _icons['star']!;
  List<Pt> place(List<Pt> pts) =>
      [for (final q in pts) (x: p.x + q.x * k, y: p.y + q.y * k)];
  return [
    for (final f in icon.fills) FillShape(place(f), color: d.style.lineColor),
    for (final l in icon.lines) Polyline(place(l)),
  ];
}

typedef _Icon = ({List<List<Pt>> fills, List<List<Pt>> lines});

/// Points from x, y pairs around the icon's centre, within 11 px.
List<Pt> _pts(List<double> v) =>
    [for (var i = 0; i < v.length; i += 2) (x: v[i], y: v[i + 1])];

_Icon _filled(List<double> v) => (fills: [_pts(v)], lines: const []);
_Icon _lined(List<List<double>> v) =>
    (fills: const [], lines: [for (final l in v) _pts(l)]);

List<Pt> _round(double x, double y, double r,
        {double start = 0, double sweep = 2 * math.pi}) =>
    ellipsePoints((x: x, y: y), r, r, start: start, sweep: sweep);

/// [n] points around the centre, alternating between two radii.
List<Pt> _starPoints(int n, double outer, double inner) => [
      for (var i = 0; i < n * 2; i++)
        () {
          final a = -math.pi / 2 + i * math.pi / n;
          final r = i.isEven ? outer : inner;
          return (x: r * math.cos(a), y: r * math.sin(a));
        }()
    ];

List<Pt> _turned(List<Pt> pts, int quarters) => [
      for (final p in pts)
        switch (quarters) {
          1 => (x: -p.y, y: p.x),
          2 => (x: -p.x, y: -p.y),
          _ => (x: p.y, y: -p.x),
        }
    ];

final _arrow = _pts([0, -10, 9, 0, 4, 0, 4, 10, -4, 10, -4, 0, -9, 0]);

final _icons = <String, _Icon>{
  'arrowUp': (fills: [_arrow], lines: const []),
  'arrowDown': (fills: [_turned(_arrow, 2)], lines: const []),
  'arrowLeft': (fills: [_turned(_arrow, 3)], lines: const []),
  'arrowRight': (fills: [_turned(_arrow, 1)], lines: const []),
  'star': (fills: [_starPoints(5, 11, 4.5)], lines: const []),
  'heart': (
    fills: [
      [
        ..._round(-5, -4, 5, start: math.pi * 0.8, sweep: math.pi * 1.2),
        ..._round(5, -4, 5, start: math.pi, sweep: math.pi * 1.2),
        (x: 0, y: 10),
      ]
    ],
    lines: const []
  ),
  'check': _lined([
    [-9, 0, -3, 7, 9, -7]
  ]),
  'cross': _lined([
    [-8, -8, 8, 8],
    [-8, 8, 8, -8]
  ]),
  'plus': _lined([
    [0, -9, 0, 9],
    [-9, 0, 9, 0]
  ]),
  'minus': _lined([
    [-9, 0, 9, 0]
  ]),
  'circle': (fills: [_round(0, 0, 10)], lines: const []),
  'square': _filled([-9, -9, 9, -9, 9, 9, -9, 9]),
  'diamond': _filled([0, -11, 9, 0, 0, 11, -9, 0]),
  'triangle': _filled([0, -10, 10, 8, -10, 8]),
  'flag': (
    fills: [
      _pts([-6, -10, 9, -6, -6, -1])
    ],
    lines: [
      _pts([-6, -10, -6, 10])
    ]
  ),
  'bell': (
    fills: [
      [
        ..._round(0, -3, 6, start: math.pi, sweep: math.pi),
        ..._pts([6, 3, 9, 6, -9, 6, -6, 3]),
      ],
      _round(0, 8, 2),
    ],
    lines: const []
  ),
  'bolt': _filled([3, -11, -7, 2, -1, 2, -3, 11, 7, -2, 1, -2]),
  'warning': _lined([
    [0, -10, 10, 8, -10, 8, 0, -10],
    [0, -4, 0, 2],
    [0, 5, 0, 5.1]
  ]),
  'question': (
    fills: const [],
    lines: [
      [
        ..._round(0, -4, 5, start: math.pi, sweep: math.pi * 1.3),
        ..._pts([0, 2, 0, 5]),
      ],
      _pts([0, 9, 0, 9.1]),
    ]
  ),
  'thumbUp': (
    fills: [
      _pts([-10, 0, -6, 0, -6, 10, -10, 10]),
      _pts([-4, 0, 0, -10, 3, -9, 3, -2, 10, -2, 8, 10, -4, 10]),
    ],
    lines: const []
  ),
};
