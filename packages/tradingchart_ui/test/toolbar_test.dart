import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';

void main() {
  test('every tool is in one family and has a name', () {
    final all = [for (final f in toolFamilies) ...f.tools];
    expect(all.toSet().length, all.length);
    expect(all.toSet(), DrawingToolRegistry.standard().types.toSet());
    for (final t in all) {
      expect(toolName(t), isNot(t), reason: t);
    }
    expect(all.map(toolName).toSet().length, all.length);
  });

  late TradingChartController c;
  late ValueNotifier<ChartUiPrefs> prefs;
  setUp(() {
    c = TradingChartController()..setBars(sampleBars(300));
    prefs = ValueNotifier(const ChartUiPrefs());
  });

  Future<void> pump(WidgetTester tester,
          {Size size = wide, List<ToolFamily> families = toolFamilies}) =>
      pumpUi(
          tester,
          Align(
              alignment: size.width < 600
                  ? Alignment.bottomCenter
                  : Alignment.centerRight,
              child: DrawingToolbar(
                  controller: c,
                  prefs: prefs,
                  families: families,
                  axis: size.width < 600 ? Axis.horizontal : Axis.vertical)),
          size: size);

  testWidgets('icons of all tools', (tester) async {
    await pumpUi(
        tester,
        Wrap(spacing: 14, runSpacing: 14, children: [
          for (final f in toolFamilies)
            for (final t in f.tools)
              ToolIcon(c.drawingTools[t]!,
                  color: const Color(0xFFD0D4DC), size: 66),
        ]),
        size: const Size(960, 660));
    expect(tester.takeException(), isNull);
    await expectLater(
        find.byType(WidgetsApp), matchesGoldenFile('goldens/tool_icons.png'));
  });

  testWidgets('a family starts its last tool; the list picks another',
      (tester) async {
    await pump(tester);
    await tester.tap(button('Lines'));
    expect(c.activeTool, 'trendLine');
    await tester.pump();
    await tester.tap(button('Lines'));
    expect(c.activeTool, isNull);
    await tester.tapAt(tester.getCenter(button('Lines')),
        kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ray'));
    await tester.pumpAndSettle();
    expect(find.text('Ray'), findsNothing);
    expect(c.activeTool, 'ray');
    expect(prefs.value.lastTools, {'Lines': 'ray'});
    c.cancelDrawing();
    await tester.pump();
    await tester.tap(button('Lines'));
    expect(c.activeTool, 'ray');
    await tester.pump();
    await tester.tap(button('Pointer'));
    expect(c.activeTool, isNull);
  });

  testWidgets('the arrow and a long press open the list too', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('more Fibonacci')));
    await tester.pumpAndSettle();
    expect(find.text('Fib retracement'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.longPress(button('Fibonacci'));
    await tester.pumpAndSettle();
    expect(find.text('Fib retracement'), findsOneWidget);
  });

  testWidgets('stars put tools on the bar', (tester) async {
    await pump(tester);
    await tester.longPress(button('Lines'));
    await tester.pumpAndSettle();
    await tester.tap(button('Add to favourites').first);
    await tester.pump();
    expect(prefs.value.favoriteTools, ['trendLine']);
    expect(find.text('Trend line'), findsOneWidget); // still open
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(button('Trend line'));
    expect(c.activeTool, 'trendLine');
  });

  testWidgets('a saved favourite that no longer exists is skipped',
      (tester) async {
    prefs.value = const ChartUiPrefs(
        favoriteTools: ['gone', 'ray'], lastTools: {'Lines': 'gone'});
    await pump(tester);
    await tester.tap(button('Lines'));
    expect(c.activeTool, 'trendLine');
    expect(tester.takeException(), isNull);
  });

  testWidgets('toggles match the controller', (tester) async {
    await pump(tester);
    await tester.tap(button('Magnet: off'));
    expect(c.magnet, MagnetMode.weak);
    await tester.pump();
    await tester.tap(button('Magnet: weak'));
    await tester.pump();
    await tester.tap(button('Magnet: strong'));
    expect(c.magnet, MagnetMode.off);
    await tester.tap(button('Keep drawing'));
    await tester.tap(button('Lock all drawings'));
    await tester.tap(button('Hide all drawings'));
    expect((c.stayInDrawingMode, c.lockAll, c.hideAll), (true, true, true));
  });

  testWidgets('delete all asks first and can be undone', (tester) async {
    await pump(tester);
    expect(
        tester.widget<UiButton>(button('Delete all drawings')).onTap, isNull);
    c.addDrawing(Drawing(
        id: 'a',
        tool: 'horizontalLine',
        anchors: [(time: c.bars.time(5), price: 100)]));
    await tester.pump();
    await tester.tap(button('Delete all drawings'));
    await tester.pumpAndSettle();
    await tester.tap(button('Cancel'));
    await tester.pumpAndSettle();
    expect(c.drawings.value.drawings, hasLength(1));
    await tester.tap(button('Delete all drawings'));
    await tester.pumpAndSettle();
    await tester.tap(button('Delete'));
    await tester.pumpAndSettle();
    expect(c.drawings.value.drawings, isEmpty);
    c.undo();
    expect(c.drawings.value.drawings, hasLength(1));
  });

  testWidgets('all of it is reachable on a low screen', (tester) async {
    await pump(tester, size: const Size(1000, 300));
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(button('Delete all drawings'), 100,
        scrollable: find.byType(Scrollable).first);
    expect(button('Delete all drawings').hitTestable(), findsOneWidget);
  });

  testWidgets('phone: a family opens its list', (tester) async {
    await pump(tester, size: phone);
    await tester.tap(button('Lines'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ray'));
    await tester.pumpAndSettle();
    expect(c.activeTool, 'ray');
  });

  testWidgets("an app's own family and tool", (tester) async {
    c.drawingTools.register(FunctionTool('mine', 2, (d, s) => const []));
    await pump(tester, families: [
      ...toolFamilies,
      (name: 'My tools', tools: ['mine'])
    ]);
    await tester.scrollUntilVisible(button('My tools'), 100,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(button('My tools'));
    expect(c.activeTool, 'mine');
  });

  testWidgets('placing bar: progress, finish, cancel', (tester) async {
    await pumpUi(tester, Center(child: PlacingBar(controller: c)));
    expect(button('Cancel'), findsNothing);
    c.startDrawing('xabcd');
    await tester.pump();
    c
      ..placeAnchor((time: c.bars.time(10), price: 100), 'main')
      ..placeAnchor((time: c.bars.time(20), price: 101), 'main');
    await tester.pump();
    expect(find.text('2 of 5'), findsOneWidget);
    expect(button('Finish'), findsNothing);
    await tester.tap(button('Cancel'));
    await tester.pump();
    expect(c.activeTool, isNull);
    c.startDrawing('polyline');
    c.placeAnchor((time: c.bars.time(10), price: 100), 'main');
    await tester.pump();
    expect(tester.widget<UiButton>(button('Finish')).onTap, isNull);
    c.placeAnchor((time: c.bars.time(20), price: 101), 'main');
    await tester.pump();
    await tester.tap(button('Finish'));
    expect(c.drawings.value.drawings.single.tool, 'polyline');
  });

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('golden: toolbar $name', (tester) async {
      prefs.value = const ChartUiPrefs(favoriteTools: ['fibRetracement']);
      await pump(tester, size: size);
      await tester.longPress(button('Patterns'));
      await tester.pumpAndSettle();
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/toolbar_$name.png'));
    });
  }
}
