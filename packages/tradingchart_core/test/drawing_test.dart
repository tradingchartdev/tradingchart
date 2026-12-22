import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

Map<String, Object?> roundTrip(Map<String, Object?> j) =>
    jsonDecode(jsonEncode(j)) as Map<String, Object?>;

void main() {
  const full = Drawing(
    id: 'd1',
    tool: 'trendLine',
    paneId: 'pane_1',
    anchors: [(time: 1000.0, price: 1.5), (time: 2000.0, price: 2.5)],
    style: DrawingStyle(
      lineColor: 0xFF00FF00,
      lineWidth: 3,
      dash: LineDash.dashed,
      fillColor: 0x2200FF00,
      textColor: 0xFFFFFFFF,
      textSize: 12,
      extendStart: true,
      extendEnd: true,
    ),
    props: {
      'levels': [0.5, 0.618]
    },
    locked: true,
    hidden: true,
    visibleOn: [TimeframeRange(TimeframeUnit.minutes, 1, 15)],
    z: 3,
  );

  test('round trips through JSON', () {
    final j = roundTrip(full.toJson());
    expect(Drawing.fromJson(j).toJson(), j);
    expect(j['pane'], 'pane_1');
    expect(j['anchors'], [
      [1000.0, 1.5],
      [2000.0, 2.5]
    ]);
  });

  test('missing optional keys take defaults', () {
    final d = Drawing.fromJson({
      'id': 'a',
      'tool': 'trendLine',
      'anchors': [
        [1, 2]
      ]
    });
    expect(d.paneId, PaneLayout.mainId);
    expect(d.anchors, [(time: 1.0, price: 2.0)]);
    expect(d.style.toJson(), const DrawingStyle().toJson());
    expect(d.props, isEmpty);
    expect(d.locked, isFalse);
    expect(d.hidden, isFalse);
    expect(d.visibleOn, isEmpty);
    expect(d.z, 0);
  });

  test('hostile JSON throws FormatException', () {
    Map<String, Object?> base() => {
          'id': 'a',
          'tool': 't',
          'anchors': [
            [1, 2]
          ]
        };
    for (final bad in <Object?>[
      'x',
      {'tool': 't', 'anchors': []},
      {'id': 'a', 'anchors': []},
      {
        ...base(),
        'anchors': [
          [1]
        ]
      },
      {
        ...base(),
        'anchors': [
          ['1', 2]
        ]
      },
      {...base(), 'anchors': 'none'},
      {
        ...base(),
        'style': {'lineWidth': 0}
      },
      {
        ...base(),
        'style': {'textSize': 200}
      },
      {
        ...base(),
        'style': {'dash': 'wavy'}
      },
      {
        ...base(),
        'style': {'lineColor': 'red'}
      },
      {...base(), 'style': 'blue'},
      {
        ...base(),
        'props': [1]
      },
      {...base(), 'locked': 'yes'},
      {...base(), 'z': 1.5},
      {
        ...base(),
        'visibleOn': [
          {'unit': 'x', 'from': 1, 'to': 2}
        ]
      },
      {
        ...base(),
        'visibleOn': [
          {'unit': 'm', 'from': 0, 'to': 2}
        ]
      },
      {
        ...base(),
        'visibleOn': [
          {'unit': 'm', 'from': 5, 'to': 2}
        ]
      },
    ]) {
      expect(() => Drawing.fromJson(bad), throwsFormatException,
          reason: '$bad');
    }
  });

  test('visibleOn picks intervals', () {
    expect(full.visibleFor(const Duration(minutes: 5)), isTrue);
    expect(full.visibleFor(const Duration(minutes: 15)), isTrue);
    expect(full.visibleFor(const Duration(hours: 1)), isFalse);
    expect(full.visibleFor(null), isTrue);
    expect(
        full.copyWith(visibleOn: const []).visibleFor(const Duration(days: 1)),
        isTrue);
    expect(
        const TimeframeRange(TimeframeUnit.days, 1, 1)
            .contains(const Duration(days: 1)),
        isTrue);
  });

  test('copyWith keeps id and tool', () {
    final d = full.copyWith(
        paneId: 'main',
        anchors: const [(time: 5.0, price: 6.0)],
        locked: false,
        z: 9);
    expect(d.id, 'd1');
    expect(d.tool, 'trendLine');
    expect(d.paneId, 'main');
    expect(d.anchors.single, (time: 5.0, price: 6.0));
    expect(d.locked, isFalse);
    expect(d.hidden, isTrue);
    expect(d.z, 9);
  });
}
