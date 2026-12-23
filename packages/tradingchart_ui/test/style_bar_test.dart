import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'drawing_helpers.dart';
import 'helpers.dart';

void main() {
  late TradingChartController c;
  setUp(() => c = TradingChartController()..setBars(sampleBars(300)));

  var builds = 0;
  Future<void> pump(WidgetTester tester, {Size size = wide}) => pumpUi(
          tester,
          Stack(children: [
            Positioned.fill(child: TradingChart(controller: c)),
            Positioned.fill(
              child: UiFloat(child: DrawingStyleBar(controller: c)),
            ),
          ]),
          size: size, translate: (s) {
        if (s == 'Delete') builds++; // a button of the bar
        return s;
      });

  Future<void> select(WidgetTester tester, String type) async {
    c.addDrawing(sample(c, type));
    c.select('a');
    await tester.pump();
  }

  testWidgets('shows for a selection only', (tester) async {
    await pump(tester);
    expect(button('Delete'), findsNothing);
    await select(tester, 'trendLine');
    expect(button('Delete'), findsOneWidget);
    await tester.tap(button('Delete'));
    await tester.pump();
    expect(c.drawings.value.drawings, isEmpty);
    expect(button('Delete'), findsNothing);
  });

  test('parts a tool uses', () {
    Set<StylePart> parts(String type) =>
        stylePartsOf(c.drawingTools[type]!, sample(c, type), c.bars);
    expect(parts('trendLine'),
        {StylePart.line, StylePart.stroke, StylePart.extend});
    expect(parts('rectangle'),
        containsAll([StylePart.line, StylePart.fill, StylePart.stroke]));
    expect(parts('rectangle'), isNot(contains(StylePart.text)));
    expect(parts('text'), {StylePart.text, StylePart.textSize});
    expect(parts('highlighter'), contains(StylePart.line));
    expect(parts('highlighter'), isNot(contains(StylePart.fill)));
  });

  testWidgets('a width is one undo step', (tester) async {
    await pump(tester);
    await select(tester, 'trendLine');
    await tester.tap(button('Line style'));
    await tester.pumpAndSettle();
    expect(button('Line width 20'), findsNothing);
    await tester.tap(button('Line width 4'));
    expect(c.drawings.value.byId('a')!.style.lineWidth, 4);
    await tester.tap(button('Dashed'));
    expect(c.drawings.value.byId('a')!.style.dash, LineDash.dashed);
    c
      ..undo()
      ..undo();
    expect(c.drawings.value.byId('a')!.style.lineWidth, 2);
  });

  testWidgets('wide lines for the highlighter', (tester) async {
    await pump(tester);
    await select(tester, 'highlighter');
    await tester.tap(button('Line style'));
    await tester.pumpAndSettle();
    await tester.tap(button('Line width 2'));
    await tester.pumpAndSettle();
    await tester.tap(button('Line width 10'));
    expect(c.drawings.value.byId('a')!.style.lineWidth, 10);
  });

  testWidgets('colour, lock, front, back, hide', (tester) async {
    await pump(tester);
    await select(tester, 'trendLine');
    c.addDrawing(sample(c, 'ray', id: 'b'));
    await tester.tap(button('Line colour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('swatch 8')));
    await tester.tapAt(const Offset(5, 600));
    await tester.pumpAndSettle();
    Drawing a() => c.drawings.value.byId('a')!;
    expect(a().style.lineColor, uiSwatches[8]);
    await tester.tap(button('Lock'));
    await tester.pump();
    expect(a().locked, isTrue);
    expect(tester.widget<UiButton>(button('Delete')).onTap, isNull);
    await tester.tap(button('Unlock'));
    await tester.pump();
    c.lockAll = true;
    await tester.pump();
    expect(tester.widget<UiButton>(button('Delete')).onTap, isNull);
    c.lockAll = false;
    await tester.tap(button('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visual order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bring to front'));
    await tester.pumpAndSettle();
    expect(a().z, greaterThan(c.drawings.value.byId('b')!.z));
    await tester.tap(button('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide'));
    await tester.pumpAndSettle();
    expect((a().hidden, c.selectedDrawing), (true, null));
  });

  testWidgets('dragging the bar moves it, not the chart, and it stays inside',
      (tester) async {
    await pump(tester);
    await select(tester, 'trendLine');
    final view = c.viewport.value;
    final before = tester.getTopLeft(button('Delete'));
    await tester.drag(
        find.byKey(const ValueKey('drag bar')), const Offset(-100, 200));
    await tester.pump();
    final moved = tester.getTopLeft(button('Delete')) - before;
    expect(moved.dx, closeTo(-100, 1));
    expect(moved.dy, closeTo(200, 1));
    expect(c.viewport.value, view);
    await tester.drag(
        find.byKey(const ValueKey('drag bar')), const Offset(5000, 5000));
    await tester.pump();
    tester.view.physicalSize = const Size(700, 400);
    await tester.pump();
    final r = tester.getRect(find.byType(DrawingStyleBar));
    expect(r.right, lessThanOrEqualTo(700));
    expect(r.bottom, lessThanOrEqualTo(400));
  });

  testWidgets('drawing drags, pans and ticks do not rebuild it',
      (tester) async {
    await pump(tester);
    await select(tester, 'horizontalLine');
    builds = 0;
    c.beginDrag();
    for (var i = 0; i < 20; i++) {
      c.dragDrawing(c.drawings.value.byId('a')!.copyWith(
          anchors: [(time: c.bars.time(250), price: 100.0 + i / 10)]));
      c.viewport.value = c.viewport.value.pan(3);
      c.updateLast(c.bars[299]);
      await tester.pump();
    }
    expect(builds, 0);
    c.endDrag();
  });

  testWidgets('another symbol: an open colour picker closes', (tester) async {
    await pump(tester);
    await select(tester, 'trendLine');
    await tester.tap(button('Line colour'));
    await tester.pumpAndSettle();
    final next = DrawingSet([sample(c, 'trendLine')]); // same id
    c.setDrawings(next);
    await tester.pumpAndSettle();
    expect(find.byType(UiColorPicker), findsNothing);
    expect(c.drawings.value, same(next));
    expect(tester.takeException(), isNull);
  });

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('golden: style bar $name', (tester) async {
      await pump(tester, size: size);
      await select(tester, 'rectangle');
      await tester.tap(button('Line style'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/style_bar_$name.png'));
    });
  }
}
