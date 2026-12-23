import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/visible_on.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'drawing_helpers.dart';
import 'helpers.dart';

void main() {
  late TradingChartController c;
  setUp(() {
    c = TradingChartController()
      ..setBars(sampleBars(300))
      ..addIndicator(Ema(20));
    c
      ..addIndicator(Sma(9), newPane: true)
      ..addDrawing(sample(c, 'trendLine'))
      ..addDrawing(sample(c, 'ray', id: 'b').copyWith(z: 1))
      ..addDrawing(sample(c, 'rectangle', id: 'c').copyWith(z: 2));
  });

  late BuildContext page;
  Future<void> open(WidgetTester tester, {Size size = wide}) async {
    await pumpUi(tester, Builder(builder: (context) {
      page = context;
      return TradingChart(
          controller: c,
          onContextMenu: (at, id) =>
              showChartMenu(page, controller: c, at: at, drawingId: id));
    }), size: size);
  }

  Future<void> openTree(WidgetTester tester, {Size size = wide}) async {
    await open(tester, size: size);
    showObjectTree(page, controller: c);
    await tester.pumpAndSettle();
  }

  Finder item(String id) => find.byKey(ValueKey('object $id'));
  Finder inItem(String id, String label) =>
      find.descendant(of: item(id), matching: button(label));
  List<String> order(WidgetTester tester, List<String> ids) => [...ids]
    ..sort((a, b) =>
        tester.getTopLeft(item(a)).dy.compareTo(tester.getTopLeft(item(b)).dy));
  Drawing d(String id) => c.drawings.value.byId(id)!;
  List<String> stack() => [
        for (final d in [
          ...c.drawings.value.drawings
        ]..sort((a, b) => a.z.compareTo(b.z)))
          d.id
      ];

  Future<void> drag(WidgetTester tester, String id, double dy) async {
    final g = await tester.startGesture(tester.getCenter(find.descendant(
        of: item(id), matching: find.byKey(const ValueKey('reorder')))));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(0, dy / 10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 400));
    await g.up();
    await tester.pumpAndSettle();
  }

  testWidgets('top first, pane by pane', (tester) async {
    await openTree(tester);
    const ids = ['a', 'b', 'c', 'volume', 'ema_20_close', 'sma_9_close'];
    expect(order(tester, ids),
        ['c', 'b', 'a', 'ema_20_close', 'volume', 'sma_9_close']);
  });

  testWidgets('hide, lock, delete, select, rename', (tester) async {
    await openTree(tester);
    await tester.tap(inItem('a', 'Hide'));
    await tester.tap(inItem('a', 'Lock'));
    await tester.pump();
    expect((d('a').hidden, d('a').locked), (true, true));
    expect(tester.widget<UiButton>(inItem('a', 'Delete')).onTap, isNull);
    await tester.tap(inItem('ema_20_close', 'Hide'));
    await tester.pump();
    expect(c.panes.main.hidden, {'ema_20_close'});
    await tester.tap(inItem('sma_9_close', 'Delete'));
    await tester.pump();
    expect(c.panes.panes, hasLength(1));
    await tester.tap(find.text('Rectangle'));
    await tester.pump();
    expect(c.selectedDrawing, 'c');
    await tester.tap(inItem('b', 'Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), ' Support ');
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    expect(d('b').name, 'Support');
    expect(find.text('Support'), findsOneWidget);
    await tester.tap(inItem('b', 'Delete'));
    await tester.pump();
    expect(c.drawings.value.byId('b'), isNull);
  });

  testWidgets('dragging a drawing restacks it in one undo step',
      (tester) async {
    await openTree(tester);
    final step =
        tester.getTopLeft(item('b')).dy - tester.getTopLeft(item('c')).dy;
    await drag(tester, 'a', -2.2 * step);
    expect(stack(), ['b', 'c', 'a']);
    c.undo();
    expect(stack(), ['a', 'b', 'c']);
    // Dropped in the next pane: stays in its own, at the bottom.
    await tester.pumpAndSettle();
    await drag(tester, 'c', 9 * step);
    expect(stack(), ['c', 'a', 'b']);
    expect(d('c').paneId, PaneLayout.mainId);
  });

  testWidgets('dragging an indicator moves it, also to another pane',
      (tester) async {
    await openTree(tester);
    final step =
        tester.getTopLeft(item('b')).dy - tester.getTopLeft(item('c')).dy;
    await drag(tester, 'volume', -1.1 * step);
    expect(c.panes.main.indicatorIds, ['ema_20_close', 'volume']);
    await drag(tester, 'sma_9_close', -5 * step);
    expect(c.panes.panes, hasLength(1));
    expect(c.panes.main.indicatorIds.last, 'sma_9_close');
  });

  testWidgets('ticks and another symbol keep it open', (tester) async {
    await openTree(tester);
    c.updateLast(c.bars[299]);
    await tester.pump();
    c.setDrawings(DrawingSet([sample(c, 'text', id: 'n')]));
    await tester.pumpAndSettle();
    expect(item('n'), findsOneWidget);
    expect(item('a'), findsNothing);
  });

  Future<void> rightClick(WidgetTester tester, Offset at) async {
    await tester.tapAt(at,
        buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  List<String> menu(WidgetTester tester) =>
      [for (final r in tester.widgetList<UiRow>(find.byType(UiRow))) r.label];

  testWidgets('right click on a drawing', (tester) async {
    await open(tester);
    showChartMenu(page,
        controller: c, at: const Offset(300, 300), drawingId: 'b');
    await tester.pumpAndSettle();
    expect(c.selectedDrawing, 'b');
    expect(menu(tester), [
      'Template',
      'Visual order',
      'Visibility on intervals',
      'Object tree',
      'Clone',
      'Copy',
      'Lock',
      'Hide',
      'Delete',
      'Settings',
    ]);
    await tester.tap(find.text('Visual order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bring to front'));
    await tester.pumpAndSettle();
    expect(stack().last, 'b');
    showChartMenu(page,
        controller: c, at: const Offset(300, 300), drawingId: 'b');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(button('OK'), findsOneWidget);
  });

  Future<void> choose(WidgetTester tester, String id, List<String> path) async {
    showChartMenu(page,
        controller: c, at: const Offset(300, 300), drawingId: id);
    await tester.pumpAndSettle();
    for (final p in path) {
      await tester.tap(find.text(p));
      await tester.pumpAndSettle();
    }
  }

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('drawing menu: lock, clone, copy, intervals ($name)',
        (tester) async {
      await open(tester, size: size);
      await choose(tester, 'a', ['Lock']);
      expect(d('a').locked, isTrue);
      await choose(tester, 'a', ['Unlock']);
      expect(d('a').locked, isFalse);
      await choose(tester, 'a', ['Clone']);
      expect(c.drawings.value.drawings, hasLength(4));
      expect(d(c.selectedDrawing!).tool, 'trendLine');
      await choose(tester, 'a', ['Copy']);
      showChartMenu(page, controller: c, at: const Offset(300, 300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(c.drawings.value.drawings, hasLength(5));

      c.interval = const Duration(hours: 4);
      const on = 'Visibility on intervals';
      bool shows(Duration i) => d('a').visibleFor(i);
      await choose(tester, 'a', [on, 'Current interval and above']);
      expect(shows(const Duration(hours: 4)), isTrue);
      expect(shows(const Duration(days: 7)), isTrue);
      expect(shows(const Duration(hours: 1)), isFalse);
      await choose(tester, 'a', [on, 'Current interval and below']);
      expect(shows(const Duration(minutes: 5)), isTrue);
      expect(shows(const Duration(days: 1)), isFalse);
      await choose(tester, 'a', [on, 'Current interval only']);
      expect(shows(const Duration(hours: 1)), isFalse);
      await choose(tester, 'a', [on, 'All intervals']);
      expect(d('a').visibleOn, isEmpty);
      await choose(tester, 'a', [on, 'Custom']);
      expect(find.text('All timeframes'), findsOneWidget);
    });
  }

  testWidgets('every interval is in its own ranges', (tester) async {
    for (final i in const [
      Duration(seconds: 1),
      Duration(seconds: 90),
      Duration(minutes: 1),
      Duration(minutes: 90),
      Duration(hours: 1),
      Duration(hours: 4),
      Duration(days: 1),
      Duration(days: 7),
      Duration(days: 28),
      Duration(days: 30),
      Duration(days: 31),
      Duration(days: 90),
      Duration(days: 365),
    ]) {
      bool holds(List<TimeframeRange> r, Duration i) => [
            for (final x in r) TimeframeRange.fromJson(x.toJson())
          ].any((r) => r.contains(i));
      final up = rangesAt(i, above: true), down = rangesAt(i, below: true);
      expect(holds(rangesAt(i), i), isTrue, reason: '$i');
      expect(holds(up, i) && holds(down, i), isTrue, reason: '$i');
      expect(holds(rangesAt(i), i * 2), isFalse, reason: '$i');
      expect(holds(down, i * 2), isFalse, reason: '$i');
      if (i.inSeconds > 1) {
        expect(holds(up, i ~/ 2), isFalse, reason: '$i');
        expect(holds(down, const Duration(seconds: 1)), isTrue, reason: '$i');
      }
    }
  });

  testWidgets('drawing templates: save, load on another one, delete',
      (tester) async {
    await open(tester);
    c.updateDrawing(d('a').copyWith(
        style: d('a').style.copyWith(lineColor: 0xFF00FF00, lineWidth: 4)));
    await choose(tester, 'a', ['Template', 'Save as template']);
    await tester.enterText(find.byType(EditableText), 'Green');
    await tester.pump();
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();

    c.addDrawing(sample(c, 'trendLine', id: 'n'));
    final at = d('n').anchors;
    await choose(tester, 'n', ['Template', 'Green']);
    expect((d('n').style.lineColor, d('n').style.lineWidth), (0xFF00FF00, 4));
    expect(d('n').anchors, at);
    await choose(tester, 'b', ['Template']);
    expect(find.text('Green'), findsNothing, reason: 'of another tool');
    Navigator.of(page).pop();
    await tester.pumpAndSettle();

    final prefs = UiTheme.prefsOf(page);
    expect(
        ChartUiPrefs.fromJson(jsonDecode(jsonEncode(prefs.value.toJson())))
            .drawingTemplates
            .single
            .name,
        'Green');
    await choose(tester, 'n', ['Template']);
    await tester.tap(button('Delete Green'));
    await tester.pumpAndSettle();
    await tester.tap(button('Delete'));
    await tester.pumpAndSettle();
    expect(prefs.value.drawingTemplates, isEmpty);
  });

  testWidgets('a template keeps the text of a drawing', (tester) async {
    c.addDrawing(sample(c, 'text', id: 't')
        .copyWith(props: {...sample(c, 'text').props, 'text': 'one'}));
    c.addDrawing(sample(c, 'text', id: 'u')
        .copyWith(props: {...sample(c, 'text').props, 'text': 'two'}));
    await open(tester);
    await choose(tester, 't', ['Template', 'Save as template']);
    await tester.enterText(find.byType(EditableText), 'Note');
    await tester.pump();
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    await choose(tester, 'u', ['Template', 'Note']);
    expect(d('u').props['text'], 'two');
  });

  testWidgets('right click locks the scale of a pane', (tester) async {
    await open(tester);
    c.addIndicator(Rsi(14));
    await tester.pumpAndSettle();
    final id = c.panes.panes.last.id;
    Future<void> choose(String what) async {
      showChartMenu(page,
          controller: c, at: const Offset(300, 300), paneId: id);
      await tester.pumpAndSettle();
      await tester.tap(find.text(what));
      await tester.pumpAndSettle();
    }

    await choose('Lock scale');
    expect(c.panes.panes.last.scale.locked, isTrue);
    expect(c.panes.main.scale.locked, isFalse);
    await choose('Reset the price scale');
    expect(c.panes.panes.last.scale.locked, isTrue);
    await choose('Unlock scale');
    expect(c.panes.panes.last.scale.locked, isFalse);
  });

  testWidgets('right click on the empty chart', (tester) async {
    c.setDrawings(DrawingSet([
      sample(c, 'horizontalLine').copyWith(anchors: [(time: 0, price: 100)])
    ]));
    await open(tester);
    c.setScale(PaneLayout.mainId,
        const PriceScaleSettings(auto: false, min: 1, max: 2, inverted: true));
    c.viewport.value = c.viewport.value.pan(500);
    await tester.pump();
    await rightClick(tester, const Offset(300, 300));
    // 'Paste' is there once a drawing was copied, in any chart.
    expect(menu(tester).where((l) => l != 'Paste'), [
      'Scroll to the last bar',
      'Reset the price scale',
      'Hide all drawings',
      'Delete all drawings'
    ]);
    await tester.tap(find.text('Scroll to the last bar'));
    await tester.pumpAndSettle();
    expect(c.viewport.value.rightIndex, greaterThan(299));
    await rightClick(tester, const Offset(300, 300));
    await tester.tap(find.text('Reset the price scale'));
    await tester.pumpAndSettle();
    expect(
        (c.panes.main.scale.auto, c.panes.main.scale.inverted), (true, true));
    await rightClick(tester, const Offset(300, 600));
    await tester.tap(find.text('Delete all drawings'));
    await tester.pumpAndSettle();
    await tester.tap(button('Delete'));
    await tester.pumpAndSettle();
    expect(c.drawings.value.drawings, isEmpty);
  });

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('golden: object tree $name', (tester) async {
      await openTree(tester, size: size);
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/object_tree_$name.png'));
    });
  }
}
