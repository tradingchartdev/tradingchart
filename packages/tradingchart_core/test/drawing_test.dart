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

  test('name: saved when set, cleared by an empty one', () {
    expect(full.toJson().containsKey('name'), isFalse);
    final named = full.copyWith(name: 'Weekly high');
    expect(Drawing.fromJson(roundTrip(named.toJson())).name, 'Weekly high');
    expect(named.copyWith(z: 1).name, 'Weekly high');
    expect(named.copyWith(name: '').name, isNull);
    expect(() => Drawing.fromJson({...full.toJson(), 'name': 3}),
        throwsFormatException);
  });

  test('a month has 28 to 31 days', () {
    const m = TimeframeRange(TimeframeUnit.months, 1, 1);
    expect(m.contains(const Duration(days: 28)), isTrue);
    expect(m.contains(const Duration(days: 31)), isTrue);
    expect(m.contains(const Duration(days: 7)), isFalse);
    expect(m.contains(const Duration(days: 59)), isFalse); // two months
  });

  test('style copyWith changes only what it is given', () {
    const s = DrawingStyle(lineWidth: 3, extendEnd: true);
    expect(s.copyWith().toJson(), s.toJson());
    final t = s.copyWith(
        lineColor: 1,
        lineWidth: 4,
        dash: LineDash.dotted,
        fillColor: 2,
        textColor: 3,
        textSize: 20,
        extendStart: true,
        extendEnd: false);
    expect(t.toJson(), {
      'lineColor': 1,
      'lineWidth': 4.0,
      'dash': 'dotted',
      'fillColor': 2,
      'textColor': 3,
      'textSize': 20.0,
      'extendStart': true,
      'extendEnd': false,
    });
  });

  group('an anchor on a longer bar', () {
    const m = 60000;
    // Four hours of 15 minute bars from 08:00; the high is at 10:45, the low
    // at 09:30.
    BarSeries small({double late = 0}) => BarSeries()
      ..setAll([
        for (var i = 0; i < 32; i++)
          Bar(
              time: 480 * m + i * 15 * m,
              open: 100,
              high: i == 11 ? 110 : (i == 14 && late > 0 ? late : 101),
              low: i == 6 ? 90 : 99,
              close: 100)
      ]);
    final Anchor top = (time: 480.0 * m, price: 110);
    Drawing on(AnchorBar? bar, [Anchor? a]) => Drawing(
        id: 'd',
        tool: 'trendLine',
        anchors: [a ?? top, (time: 720.0 * m, price: 100)],
        anchorBars: [bar, null]);
    const high = (high: true, price: 110.0, length: 240 * m);
    double at(Drawing d, BarData bars, [int minutes = 15]) =>
        d.onBars(bars, minutes * 60000.0).anchors.first.time / m;

    test('goes to the bar that made its high or low', () {
      expect(at(on(high), small()), 645);
      expect(at(on((high: false, price: 90, length: 240 * m)), small()), 570);
      final moved = on(high).onBars(small(), 15.0 * m);
      expect(moved.anchors.first.price, 110);
      expect(moved.anchors.last, on(high).anchors.last);
    });

    test('a price that went further later does not take it along', () {
      expect(at(on(high), small(late: 120)), 645);
    });

    test('a high that no bar has: the highest', () {
      expect(at(on((high: true, price: 111, length: 240 * m)), small()), 645);
    });

    test('stays on bars as long, on bars that begin later and without one', () {
      expect(at(on(high), small(), 240), 480);
      expect(at(on(null), small()), 480);
      expect(at(on(high, (time: 470.0 * m, price: 110)), small()), 470);
      expect(at(on(high), BarSeries()), 480);
    });

    test('is saved, and forgotten when the anchor changes', () {
      final d = on(high);
      final read = Drawing.fromJson(jsonDecode(jsonEncode(d.toJson())));
      expect(read.anchorBars, [high, null]);
      expect(on(null).toJson().containsKey('bars'), isFalse);
      expect(d.copyWith(anchors: [top, top]).anchorBars, [high, null]);
      expect(d.copyWith(anchors: [(time: 1, price: 110), top]).anchorBars.first,
          isNull);
      for (final bad in [
        ['up', 1, 1],
        ['high', 1, 0],
        'x'
      ]) {
        expect(
            () => Drawing.fromJson({
                  ...d.toJson(),
                  'bars': [bad]
                }),
            throwsFormatException);
      }
    });
  });
}
