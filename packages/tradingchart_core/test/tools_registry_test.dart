import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'drawing_helpers.dart';

/// Saved in users' files: never rename or remove one.
const names = {
  // Lines
  'trendLine', 'ray', 'infoLine', 'extendedLine', 'trendAngle',
  'horizontalLine', 'horizontalRay', 'verticalLine', 'crossLine',
  // Channels
  'parallelChannel', 'regressionTrend', 'flatTopBottom', 'disjointChannel',
  // Pitchforks
  'pitchfork', 'schiffPitchfork', 'modifiedSchiffPitchfork',
  'insidePitchfork',
  // Fibonacci
  'fibRetracement', 'fibExtension', 'fibChannel', 'fibTimeZones',
  'fibSpeedFan', 'fibTrendTime', 'fibCircles', 'fibSpiral', 'fibArcs',
  'fibWedge',
  // Gann
  'gannBox', 'gannSquareFixed', 'gannSquare', 'gannFan',
  // Patterns
  'xabcd', 'cypher', 'headAndShoulders', 'abcd', 'trianglePattern',
  'threeDrives', 'elliottImpulse', 'elliottCorrection', 'elliottTriangle',
  'elliottDoubleCombo', 'elliottTripleCombo',
  // Shapes
  'rectangle', 'rotatedRectangle', 'ellipse', 'circle', 'triangle', 'arc',
  'curve', 'path', 'polyline', 'brush', 'highlighter', 'arrow',
  // Text
  'text', 'anchoredText', 'note', 'callout', 'priceLabel', 'flag',
  'signpost', 'balloon',
  // Measure
  'priceRange', 'dateRange', 'datePriceRange', 'longPosition',
  'shortPosition',
  'icon',
};

void main() {
  final tools = DrawingToolRegistry.standard();

  test('the registry holds the 68 tools', () {
    expect(names.length, 68);
    expect(tools.types.toSet(), names);
  });

  final spaces = {
    'plain': gridSpace(),
    'no bars': gridSpace(bars: gridBars([])),
    'one bar': gridSpace(bars: gridBars([100])),
    for (final mode in [ScaleMode.linear, ScaleMode.log])
      for (final inverted in [false, true])
        '${mode.name} inverted $inverted': gridSpace(
            scale: PriceScale(
                top: 0,
                bottom: 200,
                min: 1,
                max: 1000,
                mode: mode,
                inverted: inverted)),
  };

  List<List<Anchor>> anchorsFor(DrawingTool t) {
    final n = t.anchorCount < 0 ? 5 : t.minAnchors;
    final zigzag = [
      for (var i = 0; i < n; i++) at(5 + i * 4, i.isOdd ? 80 : 20)
    ];
    return [
      zigzag,
      zigzag.reversed.toList(),
      List.filled(n, at(10, 50)),
      [for (var i = 0; i < n; i++) at(10, 20 + i)], // one time
      [for (var i = 0; i < n; i++) at(i * 3, 50)], // one price
      [for (var i = 0; i < n; i++) at(i * 3, i.isOdd ? -40 : 0)],
      [for (var i = 0; i < n; i++) (time: i * 1e15, price: i * 1e300)],
      [
        for (var i = 0; i < n; i++)
          (
            time: i.isOdd ? 1.7e308 : -1.7e308,
            price: i.isOdd ? 1.7e308 : -1.7e308
          )
      ],
    ];
  }

  for (final type in names) {
    final tool = tools[type]!;
    test('$type draws anything without throwing', () {
      final hostile = <Map<String, Object?>>[
        tool.defaultProps,
        const {},
        for (final v in [null, 'x', -1, 1e300, true, const [], const {}])
          {
            for (final k in tool.defaultProps.keys) k: v,
          },
        {
          'levels': [
            for (var i = 0; i < 1000; i++) [i.isOdd ? -1e300 : 1e300, 1, true]
          ],
          'text': 'long ' * 1000,
          'size': -5,
        },
      ];
      for (final MapEntry(key: name, value: plain) in spaces.entries) {
        final space = plain.fixedIf(tool.paneFixed);
        for (final anchors in anchorsFor(tool)) {
          for (final props in hostile) {
            final shapes = buildOf(tool, anchors, space: space, props: props);
            expect(shapes.length, lessThan(2000), reason: name);
            hitTest(shapes, (x: 100, y: 100), 8);
            final box = shapeBounds(shapes);
            if (box != null) {
              expect(box.left.isNaN || box.top.isNaN, isFalse, reason: name);
            }
          }
        }
      }
    });

    test('$type draws something, and the same after saving', () {
      final anchors = tool.paneFixed
          ? const [(time: 0.5, price: 0.5)]
          : anchorsFor(tool).first;
      final d = drawingOf(tool, anchors);
      final json = jsonDecode(jsonEncode(DrawingSet([d]).toJson()));
      final back = DrawingSet.fromJson(json, tools).drawings.single;
      final space = gridSpace().fixedIf(tool.paneFixed);
      String text(Drawing d) => [
            for (final s in drawableShapes(tool.build(d, space)))
              '${s.runtimeType} ${s.color} ${shapeBounds([s])}'
          ].join('\n');
      expect(text(d), isNotEmpty);
      expect(text(back), text(d));
    });
  }
}
