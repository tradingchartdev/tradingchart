import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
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
      'Settings',
      'Bring to front',
      'Send to back',
      'Lock',
      'Hide',
      'Delete'
    ]);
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
    expect(menu(tester), [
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
