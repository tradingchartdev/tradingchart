import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/drawings.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

void main() {
  Drawing d(String id, [String pane = PaneLayout.mainId, double price = 1]) =>
      Drawing(
          id: id,
          tool: 'horizontalLine',
          paneId: pane,
          anchors: [(time: 0, price: price)]);
  Map<String, Object?> unknown(String id, [String? pane]) =>
      {'id': id, 'tool': 'later', if (pane != null) 'paneId': pane, 'extra': 7};
  List<String> ids(DrawingSet s) => [
        for (final x in s.drawings) x.id,
        for (final r in s.unknown) r['id']! as String
      ];

  /// As it comes back after a restart.
  DrawingSet saved(DrawingSet s) => DrawingSet.fromJson(
      jsonDecode(jsonEncode(s)), DrawingToolRegistry.standard());

  test('split and join', () {
    final all = DrawingSet([
      d('a'),
      d('b', 'rsi'),
      d('c')
    ], [
      unknown('u'),
      unknown('v', PaneLayout.mainId),
      unknown('w', 'rsi'),
    ]);
    final parts = splitDrawings(all);
    expect(ids(parts.price), ['a', 'c', 'u', 'v']);
    expect(ids(parts.panes), ['b', 'w']);
    final back = joinDrawings(parts.price, parts.panes);
    expect(ids(back), ['a', 'c', 'b', 'u', 'v', 'w']);
    expect(ids(saved(back)).toSet(), ids(all).toSet());
  });

  test('two charts used one id', () {
    final joined = joinDrawings(
        DrawingSet([d('d1'), d('d1-2')], [unknown('u')]),
        DrawingSet([
          d('d1', 'rsi', 30),
          d('d1-3', 'rsi'),
          d('u', 'rsi')
        ], [
          unknown('d1-2', 'rsi'),
        ]));
    expect(ids(joined).toSet(), hasLength(7));
    expect(ids(joined).take(2), ['d1', 'd1-2'], reason: 'the shared ones stay');
    final renamed = joined.drawings[2];
    expect((renamed.id, renamed.paneId, renamed.anchors.single.price),
        ('d1-4', 'rsi', 30));
    expect(joined.unknown.last['extra'], 7);
    expect(ids(saved(joined)), ids(joined));
    // Again and again: nothing gets lost.
    final parts = splitDrawings(joined);
    expect(ids(joinDrawings(parts.price, parts.panes)), ids(joined));
  });

  test('empty', () {
    const none = DrawingSet();
    expect(ids(joinDrawings(none, none)), isEmpty);
    expect(ids(splitDrawings(none).panes), isEmpty);
  });
}
