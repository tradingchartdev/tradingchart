import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  final tools = DrawingToolRegistry.standard();
  final bars = BarSeries()
    ..setAll([
      for (final t in [0, 1000, 2000, 3000])
        Bar(time: t, open: 1, high: 1, low: 1, close: 1)
    ]);
  final space = PaneSpace(
    bars: bars,
    viewport: const ChartViewport(barSpacing: 10, rightIndex: 3),
    width: 100,
    scale: const PriceScale(top: 0, bottom: 100, min: 0, max: 10),
    interval: 1000,
  );
  Drawing d(String tool, List<Anchor> anchors) =>
      Drawing(id: tool, tool: tool, anchors: anchors);

  test('standard registry and minimum anchors', () {
    expect(tools.types,
        containsAll(['trendLine', 'horizontalLine', 'rectangle', 'polyline']));
    expect(tools['trendLine']!.minAnchors, 2);
    expect(tools['horizontalLine']!.minAnchors, 1);
    expect(tools['polyline']!.anchorCount, -1);
    expect(tools['polyline']!.minAnchors, 2);
    expect(tools['nope'], isNull);
  });

  test('register replaces a tool of the same type', () {
    final r = DrawingToolRegistry([const TrendLineTool()])
      ..register(const PolylineTool());
    expect(r.types, ['trendLine', 'polyline']);
  });

  test('reference tools build their shapes', () {
    // time 0 -> x 65, time 2000 -> x 85; price 10 -> y 0, price 0 -> y 100.
    final t = tools['trendLine']!.build(
        Drawing(
            id: 't',
            tool: 'trendLine',
            anchors: const [(time: 0, price: 10), (time: 2000, price: 0)],
            style: const DrawingStyle(extendEnd: true)),
        space);
    final seg = t.single as Segment;
    expect(seg.a, (x: 65.0, y: 0.0));
    expect(seg.b, (x: 85.0, y: 100.0));
    expect(seg.extendStart, isFalse);
    expect(seg.extendEnd, isTrue);

    final h = tools['horizontalLine']!
        .build(d('horizontalLine', const [(time: 1000, price: 5)]), space)
        .single as Segment;
    expect(h.a.y, 50);
    expect(h.b.y, 50);
    expect(h.extendStart && h.extendEnd, isTrue);

    final r = tools['rectangle']!.build(
        d('rectangle', const [(time: 0, price: 10), (time: 2000, price: 0)]),
        space);
    const corners = [
      (x: 65.0, y: 0.0),
      (x: 85.0, y: 0.0),
      (x: 85.0, y: 100.0),
      (x: 65.0, y: 100.0)
    ];
    expect((r[0] as FillShape).points, corners);
    expect((r[1] as Polygon).points, corners);

    final p = tools['polyline']!.build(
        d('polyline', const [
          (time: 0, price: 0),
          (time: 1000, price: 5),
          (time: 2000, price: 10)
        ]),
        space);
    expect((p.single as Polyline).points,
        [(x: 65.0, y: 100.0), (x: 75.0, y: 50.0), (x: 85.0, y: 0.0)]);
  });

  test('round trips; unknown tools come back unchanged', () {
    final gizmo = {
      'id': 'g',
      'tool': 'gizmo',
      'anchors': 'not checked',
      'extra': [1, 2]
    };
    final json = {
      'type': 'drawings',
      'version': 1,
      'drawings': [
        d('trendLine', const [(time: 0, price: 1), (time: 1, price: 2)])
            .toJson(),
        gizmo,
      ],
    };
    final s = DrawingSet.fromJson(jsonDecode(jsonEncode(json)), tools);
    expect(s.drawings.single.id, 'trendLine');
    expect(s.unknown.single, gizmo);
    expect(jsonDecode(jsonEncode(s.toJson())), json);
  });

  test('hostile JSON throws FormatException', () {
    Map<String, Object?> set(List<Object?> drawings) =>
        {'type': 'drawings', 'version': 1, 'drawings': drawings};
    final line = d('trendLine', const []).toJson();
    for (final bad in <Object?>[
      'x',
      {'type': 'template', 'version': 1, 'drawings': []},
      {'type': 'drawings', 'version': 2, 'drawings': []},
      {'type': 'drawings', 'version': 1},
      set([1]),
      set([line, line]),
      set([
        line,
        {'id': 'trendLine', 'tool': 'gizmo'}
      ]),
      set([
        {'tool': 'gizmo'}
      ]),
      set([
        {'id': 'x', 'tool': 'trendLine', 'anchors': 3}
      ]),
    ]) {
      expect(() => DrawingSet.fromJson(bad, tools), throwsFormatException,
          reason: '$bad');
    }
  });

  test('withDrawing, without, byId, hasId', () {
    final a = d('trendLine', const []);
    var s = const DrawingSet([], [
      {'id': 'u', 'tool': 'gizmo'}
    ]).withDrawing(a);
    expect(s.drawings, [a]);
    final b = a.copyWith(z: 5);
    s = s.withDrawing(b);
    expect(s.drawings.single.z, 5);
    expect(s.byId('trendLine'), b);
    expect(s.hasId('u'), isTrue);
    expect(s.hasId('v'), isFalse);
    s = s.without('trendLine');
    expect(s.drawings, isEmpty);
    expect(s.unknown.length, 1);
  });
}
