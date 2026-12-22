import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'drawing_helpers.dart';
import 'helpers.dart';

/// Things that go wrong around open panels, small screens and other apps.
void main() {
  TradingChartController chart() =>
      TradingChartController()..setBars(sampleBars(300));

  Widget app(Widget home) => WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(RouteSettings s, WidgetBuilder b) =>
            PageRouteBuilder<T>(settings: s, pageBuilder: (c, _, __) => b(c)),
        home: home,
      );
  void size(WidgetTester tester, Size s) {
    tester.view
      ..physicalSize = s
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  final panels = find.byWidgetPredicate((w) => w is UiPanelBody || w is UiMenu);

  testWidgets('another symbol closes "Delete all" and the chart menu',
      (tester) async {
    final c = chart();
    c.addDrawing(sample(c, 'trendLine'));
    late BuildContext page;
    await pumpUi(tester, Builder(builder: (context) {
      page = context;
      return const SizedBox.expand();
    }));
    askDeleteAll(page, c);
    await tester.pumpAndSettle();
    c.setDrawings(DrawingSet([sample(c, 'ray')]));
    await tester.pumpAndSettle();
    expect(panels, findsNothing);
    expect(c.drawings.value.drawings, hasLength(1));
    showChartMenu(page, controller: c, at: const Offset(100, 100));
    await tester.pumpAndSettle();
    c.setDrawings(DrawingSet([sample(c, 'text')]));
    await tester.pumpAndSettle();
    expect(panels, findsNothing);
  });

  for (final what in ['swapped', 'removed']) {
    testWidgets('panels close when the controller is $what', (tester) async {
      size(tester, wide);
      final a = chart(), b = chart();
      addTearDown(b.dispose);
      a.addDrawing(sample(a, 'trendLine'));
      final home = ValueNotifier<Widget>(
          TradingChartScaffold(controller: a, title: 'A'));
      await tester.pumpWidget(app(ValueListenableBuilder(
          valueListenable: home, builder: (_, w, __) => w)));
      a.select('a');
      await tester.pumpAndSettle();
      for (final open in ['Settings', 'Object tree', 'Indicators']) {
        home.value = TradingChartScaffold(controller: a, title: 'A');
        await tester.pumpAndSettle();
        await tester.tap(button(open));
        await tester.pumpAndSettle();
        if (open == 'Settings') {
          await tester.tap(button('Dashed'));
          await tester.tap(button('Line colour').last);
          await tester.pumpAndSettle();
        }
        expect(panels, findsWidgets);
        home.value = what == 'swapped'
            ? TradingChartScaffold(controller: b, title: 'B')
            : const SizedBox();
        await tester.pumpAndSettle();
        expect(panels, findsNothing, reason: open);
        expect(a.drawings.value.byId('a')!.style.dash, LineDash.solid);
      }
      a.dispose();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final (screen, keyboard) in [
    (const Size(844, 390), 210.0),
    (const Size(667, 375), 200.0)
  ]) {
    testWidgets('landscape $screen with the keyboard: the field shows',
        (tester) async {
      final c = chart();
      c.addDrawing(sample(c, 'text'));
      late BuildContext page;
      await pumpUi(tester, Builder(builder: (context) {
        page = context;
        return const SizedBox.expand();
      }), size: screen);
      showDrawingSettings(page,
          controller: c, id: 'a', tab: DrawingSettingsTab.text);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'Hel');
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      final bottom = screen.height - keyboard;
      final field = find.byType(UiTextField);
      final seen = tester.getRect(field).intersect(tester.getRect(find
          .ancestor(of: field, matching: find.byType(SingleChildScrollView))
          .first));
      expect(seen.height, greaterThan(60));
      expect(seen.bottom, lessThanOrEqualTo(bottom));
      final edit = tester.state<EditableTextState>(find.byType(EditableText));
      expect(edit.widget.focusNode.hasFocus, isTrue); // still typing
      expect(button('OK').hitTestable(), findsOneWidget);
      await tester.tap(button('OK'));
      await tester.pumpAndSettle();
      expect(c.drawings.value.byId('a')!.props['text'], 'Hel');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('placing bar at text scale 2 on 320 px', (tester) async {
    final c = chart()..startDrawing('xabcd');
    await pumpUi(tester,
        Center(child: SizedBox(width: 304, child: PlacingBar(controller: c))),
        size: const Size(320, 568), textScale: 2);
    expect(tester.takeException(), isNull);
    await tester.tap(button('Cancel'));
    expect(c.activeTool, isNull);
    c.startDrawing('polyline');
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('decimals in a whole number are refused with a message',
      (tester) async {
    final c = chart()..addIndicator(Ema(20));
    late BuildContext page;
    await pumpUi(tester, Builder(builder: (context) {
      page = context;
      return const SizedBox.expand();
    }));
    // A factory that casts, as people write them.
    final cast = IndicatorRegistry({'ema': (j) => Ema(j['period']! as int)});
    for (final registry in [IndicatorRegistry(), cast]) {
      showIndicatorSettings(page,
          controller: c, id: 'ema_20_close', registry: registry);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), '2.5');
      await tester.pump();
      expect(find.byKey(const ValueKey('refused')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    expect(c.indexOfIndicator('ema_20_close'), isNonNegative);
  });

  testWidgets('keys work before the chart is clicked', (tester) async {
    size(tester, wide);
    final c = chart();
    await tester.pumpWidget(app(TradingChartScaffold(controller: c)));
    await tester.pumpAndSettle();
    await tester.tap(button('Lines'));
    expect(c.activeTool, 'trendLine');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(c.activeTool, isNull);
  });

  testWidgets('right click menu, then a wider window, then Settings',
      (tester) async {
    size(tester, phone);
    final c = chart();
    c.addDrawing(sample(c, 'trendLine'));
    await tester.pumpWidget(app(TradingChartScaffold(controller: c)));
    await tester.pumpAndSettle();
    tester.widget<TradingChart>(find.byType(TradingChart)).onContextMenu!(
        const Offset(100, 200), 'a');
    await tester.pumpAndSettle();
    tester.view.physicalSize = wide;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(button('OK'), findsOneWidget);
  });

  testWidgets("the app's own tools and its placed callback", (tester) async {
    size(tester, wide);
    final c = chart();
    c.drawingTools.register(FunctionTool('mine', 1,
        (d, s) => [TextShape(s.toPixel(d.anchors[0]), 'x', size: 12)]));
    final placed = <String>[];
    await tester.pumpWidget(app(TradingChartScaffold(
      controller: c,
      families: const [
        ...toolFamilies,
        (name: 'Mine', tools: ['mine'])
      ],
      onDrawingPlaced: (d) => placed.add(d.tool),
    )));
    await tester.pumpAndSettle();
    await tester.tap(button('Mine'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(TradingChart)));
    await tester.pumpAndSettle();
    expect(placed, ['mine']);
  });

  testWidgets('the style bar starts clear of the legend', (tester) async {
    size(tester, const Size(800, 600));
    final c = chart();
    c.addDrawing(sample(c, 'trendLine'));
    await tester.pumpWidget(app(TradingChartScaffold(
        controller: c, leftBuilder: (_, __) => const SizedBox())));
    await tester.pumpAndSettle();
    c.select('a');
    await tester.pumpAndSettle();
    final chartBox = tester.getRect(find.byType(TradingChart));
    final bar = tester.getRect(find.byType(DrawingStyleBar));
    expect(chartBox.right - bar.right, inInclusiveRange(60, 90)); // the axis
  });
}
