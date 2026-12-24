import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';
import 'terminal_helpers.dart';

void main() {
  late SplitTester t;
  setUp(() => t = SplitTester());

  const line = Drawing(
      id: 'x', tool: 'horizontalLine', anchors: [(time: 0, price: 100)]);

  testDesktop('initialLayout: copies of the first chart', (tester) async {
    await t.open(tester, 'r1,2', symbol: 'BBB');
    expect(t.titles(tester), ['BBB', 'BBB', 'BBB']);
    expect(find.byType(TradingChart), findsNWidgets(3));
    expect(t.source.calls.length, greaterThanOrEqualTo(3));
    expect(t.source.live.where((l) => l.$2.hasListener), hasLength(3));
    expect(t.errors, isEmpty);
  });

  testDesktop('each chart shows its own bars, whatever answers first',
      (tester) async {
    t
      ..source = TestSource(ids: five)
      ..save('r2,3', five);
    await t.open(tester, null);
    expect(t.source.calls.map((c) => c.id), five);
    for (final c in t.source.calls.reversed.toList()) {
      c.answer.complete(run(50, price: 100.0 * (five.indexOf(c.id) + 1)));
      await settle(tester);
    }
    for (var i = 0; i < 5; i++) {
      expect(t.chart(tester, i).bars.close(0), closeTo(100.0 * (i + 1), 2));
    }
    expect(t.titles(tester), five);
  });

  testDesktop('fewer charts, or the end, while things are loading',
      (tester) async {
    t
      ..source = TestSource(ids: five)
      ..save('r2,3', five);
    await t.open(tester, null);
    await t.layout(tester, 'c1,1');
    expect(find.byType(TradingChart), findsNWidgets(2));
    for (final c in t.source.calls.toList()) {
      c.answer.complete(run(50));
      await settle(tester);
    }
    expect(t.source.live.where((l) => l.$2.hasListener), hasLength(2));
    expect(tester.takeException(), isNull);
    // Back again: the same symbols, loaded anew.
    await t.layout(tester, 'r2,3');
    expect(t.titles(tester), five);
    await tester.pumpWidget(const SizedBox());
    for (final c in t.source.calls) {
      if (!c.answer.isCompleted) c.answer.complete(run(50));
    }
    await settle(tester);
    expect(t.source.live.where((l) => l.$2.hasListener), isEmpty);
    expect(tester.takeException(), isNull);
    expect(t.errors, isEmpty);
  });

  testDesktop('one symbol fails, the others work', (tester) async {
    t
      ..source = TestSource(ids: five)
      ..save('r2,2', ['AAA', 'BBB', 'CCC', 'DDD']);
    await t.open(tester, null);
    for (final c in t.source.calls.toList()) {
      c.id == 'BBB' ? c.answer.completeError('no') : c.answer.complete(run(50));
    }
    await settle(tester);
    expect(find.text('Could not load BBB'), findsOneWidget);
    expect(t.errors, ['no']);
    expect(t.chart(tester, 2).bars.length, 50);
    final asked = t.source.calls.length;
    await tester.tap(button('Retry'));
    await settle(tester);
    expect(t.source.calls, hasLength(asked + 1));
    expect(t.source.calls.last.id, 'BBB');
    t.source.calls.last.answer.complete(run(50));
    await settle(tester);
    expect(t.chart(tester, 1).bars.length, 50);
    expect(t.titles(tester), ['AAA', 'BBB', 'CCC', 'DDD']);
  });

  testDesktop('a symbol the source no longer has', (tester) async {
    t.save('c1,1', ['GONE', 'BBB']);
    await t.open(tester, null);
    expect(t.titles(tester), ['AAA', 'BBB'], reason: 'the first of the list');
  });

  testDesktop('the buttons are about the active chart', (tester) async {
    t.save('c1,1', ['AAA', 'BBB']);
    await t.open(tester, null);
    expect(t.scaffold(tester).title, 'AAA');
    await t.press(tester, 1);
    expect(t.scaffold(tester).title, 'BBB');
    await tester.tap(find.byKey(const ValueKey('watch CCC')));
    await settle(tester);
    expect(t.titles(tester), ['AAA', 'CCC']);
    await tester.tap(button('1h'));
    await settle(tester);
    expect(t.chart(tester, 0).interval, const Duration(minutes: 1));
    expect(t.chart(tester, 1).interval, const Duration(hours: 1));
    await tester.tap(button('Chart type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Area'));
    await tester.pumpAndSettle();
    expect(t.chart(tester, 0).chartType, ChartType.candles);
    expect(t.chart(tester, 1).chartType, ChartType.area);
    // The colours are for all.
    t.chart(tester, 1).theme = ChartTheme.light;
    await tester.pump();
    expect(t.chart(tester, 0).theme, ChartTheme.light);
    t.chart(tester, 0).theme = ChartTheme.dark;
    await tester.pump();
    expect(t.chart(tester, 1).theme, ChartTheme.dark);
  });

  testDesktop('a press on another chart also does its work', (tester) async {
    t.save('c1,1', ['AAA', 'BBB']);
    await t.open(tester, null);
    t.chart(tester, 0).magnet = MagnetMode.strong;
    final before = t.chart(tester, 1).viewport.value.rightIndex;
    await tester.dragFrom(t.middle(tester, 1), const Offset(80, 0),
        kind: PointerDeviceKind.mouse);
    await settle(tester);
    expect(t.chart(tester, 1).viewport.value.rightIndex, lessThan(before - 5));
    expect(t.scaffold(tester).title, 'BBB');
    expect(t.chart(tester, 1).magnet, MagnetMode.strong);
  });

  testDesktop('a right click opens the menu of that chart', (tester) async {
    t.save('c1,1', ['AAA', 'BBB']);
    await t.open(tester, null);
    await tester.tapAt(t.middle(tester, 1),
        buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.byType(UiMenu), findsOneWidget);
    expect(t.scaffold(tester).title, 'BBB');
  });

  testDesktop('a chosen tool goes along', (tester) async {
    t.save('r1,2', ['AAA', 'BBB', 'BBB']);
    await t.open(tester, null);
    t.chart(tester, 0).startDrawing('trendLine');
    await tester.pump();
    await tester.tapAt(t.middle(tester, 1));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(t.middle(tester, 1) + const Offset(60, 20));
    await settle(tester);
    expect(t.chart(tester, 0).activeTool, isNull);
    expect([for (var i = 0; i < 3; i++) t.drawn(tester, i).length], [0, 1, 1]);
    // A text tool, and a tap that is over before the next frame.
    t.chart(tester, 1).startDrawing('text');
    await tester.pump();
    await tester.tapAt(t.middle(tester, 0));
    await tester.pumpAndSettle();
    expect(t.drawn(tester, 0), hasLength(1));
    expect(find.byType(UiPanelBody), findsOneWidget);
  });

  testDesktop('tools of the app work in all charts', (tester) async {
    final c = TradingChartController();
    c.drawingTools = DrawingToolRegistry([const _Mine()]);
    t.save('c1,1', ['AAA', 'BBB']);
    await t.open(tester, null, controller: c);
    expect(t.chart(tester, 0), same(c));
    t.chart(tester, 1).startDrawing('mine');
  });

  testDesktop('undo belongs to a chart', (tester) async {
    t.save('c1,1', ['AAA', 'AAA']);
    await t.open(tester, null);
    final a = t.chart(tester, 0), b = t.chart(tester, 1);
    a.addDrawing(line);
    await tester.pump();
    expect(t.drawn(tester, 1), ['x']);
    expect((a.canUndo, b.canUndo), (true, false));
    b.addIndicator(Rsi(14));
    b.addDrawing(Drawing(
        id: 'own',
        tool: 'horizontalLine',
        paneId: b.panes.panes.last.id,
        anchors: const [(time: 0, price: 50)]));
    await tester.pump();
    expect(a.canUndo, isTrue, reason: 'nothing changed for it');
    b.removeDrawing('x');
    await tester.pump();
    expect(t.drawn(tester, 0), isEmpty);
    expect((a.canUndo, b.canUndo), (false, true));
    b.undo();
    await tester.pump();
    expect(t.drawn(tester, 0), ['x']);
  });

  testDesktop('drawings of 2 charts with one id come back', (tester) async {
    t.save('c1,1', ['AAA', 'AAA']);
    await t.open(tester, null);
    for (final (i, price) in [(0, 30.0), (1, 70.0)]) {
      final c = t.chart(tester, i)..addIndicator(Rsi(14));
      c.addDrawing(Drawing(
          id: 'd1',
          tool: 'horizontalLine',
          paneId: c.panes.panes.last.id,
          anchors: [(time: 0, price: price)]));
      await tester.pump();
    }
    // On the price, with the id the other chart uses in its pane.
    t.chart(tester, 1)
      ..removeDrawing('d1')
      ..addDrawing(const Drawing(
          id: 'd1', tool: 'horizontalLine', anchors: [(time: 0, price: 100)]))
      ..addDrawing(Drawing(
          id: 'd2',
          tool: 'horizontalLine',
          paneId: t.chart(tester, 1).panes.panes.last.id,
          anchors: const [(time: 0, price: 80)]));
    await tester.pump();
    List<double> prices(int i) => [
          for (final d in t.chart(tester, i).drawings.value.drawings)
            d.anchors.single.price
        ]..sort();
    expect(prices(0), [30, 100]);
    expect(prices(1), [80, 100]);
    await t.restart(tester);
    expect(t.errors, isEmpty);
    expect(prices(0), [30, 100]);
    expect(prices(1), [80, 100]);
    expect(t.storage.values.keys,
        containsAll(['drawings/AAA', 'paneDrawings/1/AAA']));
  });

  testDesktop('failed reads with several charts lose nothing', (tester) async {
    t.save('c1,1,1', ['AAA', 'BBB', 'AAA']);
    final flaky = FlakyStorage()..values.addAll(t.storage.values);
    String set(String id) => jsonEncode(DrawingSet([
          Drawing(
              id: id,
              tool: 'horizontalLine',
              anchors: const [(time: 0, price: 1)])
        ]));
    flaky.values['drawings/AAA'] = set('a');
    flaky.values['drawings/BBB'] = set('b');
    final before = {...flaky.values};
    flaky.fails = 99;
    await t.open(tester, 'c1,1,1', store: flaky);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    flaky.fails = 0;
    t.chart(tester, 0).addDrawing(line);
    await tester.pump();
    t.chart(tester, 2).theme = ChartTheme.light;
    await tester.pump(const Duration(seconds: 1));
    for (final k in before.keys) {
      expect(flaky.values[k], before[k], reason: k);
    }
  });

  for (final early in [false, true]) {
    testDesktop('old drawings that could be read later are kept, early: $early',
        (tester) async {
      t.save('c1,1', ['AAA', 'BBB']);
      final s = KeyFlaky()..values.addAll(t.storage.values);
      s.values['drawings/AAA'] = jsonEncode(const DrawingSet([
        Drawing(
            id: 'old', tool: 'horizontalLine', anchors: [(time: 0, price: 1)])
      ]));
      s.bad = 'drawings/AAA';
      await t.open(tester, null, store: s);
      await wait(tester, 2500);
      expect(t.chart(tester, 0).bars.length, greaterThan(0));
      expect(t.drawn(tester, 0), isEmpty);
      await t.press(tester, 1);
      if (!early) s.bad = null;
      await tester.tap(find.byKey(const ValueKey('watch AAA')));
      await settle(tester);
      if (early) {
        // chart 1 still tries to read
        t.chart(tester, 0).addDrawing(line);
        await tester.pump();
        s.bad = null;
        await wait(tester, 2000);
      } else {
        expect(t.drawn(tester, 1), ['old']);
        t.chart(tester, 0).addDrawing(line);
        await wait(tester, 1500);
      }
      await wait(tester, 600);
      expect(
          s.values['drawings/AAA'], allOf(contains('"old"'), contains('"x"')));
      expect(t.drawn(tester, 0), ['old', 'x']);
      expect(t.drawn(tester, 1), ['old', 'x']);
    });
  }

  testDesktop('drawn while nothing could be read, then read', (tester) async {
    t.save('c1,1', ['AAA', 'BBB']);
    final s = KeyFlaky()..values.addAll(t.storage.values);
    s.values['drawings/AAA'] = jsonEncode(const DrawingSet([
      Drawing(id: 'x', tool: 'horizontalLine', anchors: [(time: 0, price: 1)])
    ]));
    s.bad = 'drawings/AAA';
    await t.open(tester, null, store: s);
    await wait(tester, 2500);
    t.chart(tester, 0).addDrawing(line);
    await wait(tester, 600);
    s.bad = null;
    await t.press(tester, 1);
    await tester.tap(find.byKey(const ValueKey('watch AAA')));
    await wait(tester, 600);
    expect(t.drawn(tester, 0), ['x', 'x-2']);
    expect(s.values['drawings/AAA'], contains('"x-2"'));
  });

  testDesktop('drawings in panes of one chart leave the others alone',
      (tester) async {
    t.save('c1,1', ['AAA', 'BBB']);
    t.storage.values['paneDrawings/1/AAA'] = jsonEncode(const DrawingSet([
      Drawing(
          id: 'p',
          tool: 'horizontalLine',
          paneId: 'pane9',
          anchors: [(time: 0, price: 1)])
    ]));
    await t.open(tester, null);
    t.chart(tester, 0).addDrawing(line);
    await t.press(tester, 1);
    await tester.tap(find.byKey(const ValueKey('watch AAA')));
    await wait(tester, 300);
    expect(t.drawn(tester, 1), ['x', 'p']);
    expect(t.drawn(tester, 0), ['x']);
    expect(t.chart(tester, 0).canUndo, isTrue);
  });

  for (final pane in [false, true]) {
    testDesktop('drawn on chart 2 before its drawings were read, pane: $pane',
        (tester) async {
      t.save('c1,1', ['BBB', 'AAA']);
      final key = pane ? 'paneDrawings/1/AAA' : 'drawings/AAA';
      final s = KeyFlaky()..values.addAll(t.storage.values);
      Drawing at(String id, String paneId) => Drawing(
          id: id,
          tool: 'horizontalLine',
          paneId: paneId,
          anchors: const [(time: 0, price: 1)]);
      final paneId = pane ? 'pane9' : PaneLayout.mainId;
      s.values[key] = jsonEncode(DrawingSet([at('old', paneId)]));
      s.bad = key;
      await t.open(tester, null, store: s);
      await wait(tester, 2500);
      final c = t.chart(tester, 1);
      var id = PaneLayout.mainId;
      if (pane) {
        c.addIndicator(Rsi(14));
        id = c.panes.panes.last.id;
      }
      c.addDrawing(at('new', id));
      await wait(tester, 700);
      await t.press(tester, 1);
      await tester.tap(find.byKey(const ValueKey('watch CCC')));
      await wait(tester, 700);
      await tester.tap(find.byKey(const ValueKey('watch AAA')));
      await wait(tester, 1000);
      s.bad = null;
      await wait(tester, 1800);
      expect(t.drawn(tester, 1), ['old', 'new']);
      expect(s.values[key], allOf(contains('"old"'), contains('"new"')));
    });
  }

  testDesktop('everything is back after a restart', (tester) async {
    t.save('r2,2', ['AAA', 'BBB', 'CCC', 'DDD']);
    await t.open(tester, null);
    await tester.drag(
        find.byKey(const ValueKey('line null 0')), const Offset(0, 60));
    await t.press(tester, 2);
    t.chart(tester, 2)
      ..addIndicator(Rsi(14))
      ..chartType = ChartType.line;
    t.chart(tester, 3).addIndicator(Ema(9));
    await tester.tap(find.byKey(const ValueKey('maximize')));
    await settle(tester);
    expect(find.byType(TradingChart), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    final looks = [for (var i = 2; i < 4; i++) t.looks()[i]];
    await t.restart(tester);
    expect(find.byType(TradingChart), findsOneWidget);
    expect(t.scaffold(tester).title, 'CCC');
    expect(t.source.live, hasLength(1), reason: 'only the one on the screen');
    await tester.tap(find.byKey(const ValueKey('maximize')));
    await settle(tester);
    expect(t.titles(tester), ['AAA', 'BBB', 'CCC', 'DDD']);
    await tester.pump(const Duration(milliseconds: 500));
    expect([for (var i = 2; i < 4; i++) t.looks()[i]], looks);
    expect(t.chart(tester, 2).chartType, ChartType.line);
    expect(
        tester.getSize(find.byType(TradingChart).at(0)).height,
        greaterThan(
            tester.getSize(find.byType(TradingChart).at(2)).height + 90));
    expect(t.errors, isEmpty);
  });

  testDesktop('fewer charts and more again', (tester) async {
    t.save('r2,2', ['AAA', 'BBB', 'CCC', 'DDD']);
    await t.open(tester, null);
    t.chart(tester, 3).addIndicator(Rsi(14));
    await t.press(tester, 3);
    await t.layout(tester, 'c1,1');
    expect(t.scaffold(tester).title, 'AAA', reason: 'the active one is gone');
    expect(t.source.live.where((l) => l.$2.hasListener), hasLength(2));
    await t.press(tester, 1);
    await t.layout(tester, 'r2,3');
    expect(t.titles(tester), ['AAA', 'BBB', 'CCC', 'DDD', 'BBB']);
    expect(t.chart(tester, 3).indexOfIndicator(Rsi(14).id),
        greaterThanOrEqualTo(0));
    expect(tester.takeException(), isNull);
  });

  testDesktop('a look that cannot be used costs one chart', (tester) async {
    t.save('c1,1', ['AAA', 'BBB']);
    await t.open(tester, null);
    t.chart(tester, 0).addIndicator(Rsi(14));
    t.chart(tester, 1).addIndicator(Ema(33));
    t.chart(tester, 0).theme = ChartTheme.light;
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    final text = t.storage.values['terminal']!.replaceAll('"ema"', '"gone"');
    t.storage.values['terminal'] = text;
    await t.open(tester, null);
    expect(t.errors, hasLength(1));
    expect(t.storage.values['terminal.bad'], text);
    expect(t.titles(tester), ['AAA', 'BBB']);
    expect(t.chart(tester, 0).indicatorCount, 2);
    expect(t.chart(tester, 1).theme, ChartTheme.light);
  });

  group('sync of symbol and interval', () {
    testDesktop('picking goes to all', (tester) async {
      t.save('c1,1', ['AAA', 'BBB']);
      await t.open(tester, null);
      await t.press(tester, 1);
      await t.sync(tester, 'Symbol');
      expect(t.titles(tester), ['BBB', 'BBB'], reason: 'at once');
      await tester.tap(find.byKey(const ValueKey('watch CCC')));
      await settle(tester);
      expect(t.titles(tester), ['CCC', 'CCC']);
      await tester.tap(button('1h'));
      await settle(tester);
      expect(t.chart(tester, 0).interval, const Duration(minutes: 1));
      await t.sync(tester, 'Interval');
      expect(t.chart(tester, 0).interval, const Duration(hours: 1));
      await tester.tap(button('1D'));
      await settle(tester);
      expect(t.chart(tester, 0).interval, const Duration(days: 1));
      await tester.pump(const Duration(milliseconds: 500));
      expect(t.state().recent.take(3), ['CCC', 'BBB', 'AAA']);
    });

    testDesktop('charts that come back, and hidden ones', (tester) async {
      t.save('r2,2', ['AAA', 'BBB', 'CCC', 'DDD']);
      await t.open(tester, null, size: phone);
      expect(t.source.live, hasLength(1));
      await t.sync(tester, 'Symbol');
      await tester.tap(find.byKey(const ValueKey('chart 2')));
      await settle(tester);
      expect(t.scaffold(tester).title, 'AAA');
      await t.layout(tester, 'c1,1');
      await tester.tap(button('Instruments'));
      await tester.pumpAndSettle();
      await tester.tap(button('Symbol search'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('symbol EEE')));
      await tester.pumpAndSettle();
      await t.layout(tester, 'r2,2');
      await tester.tap(find.byKey(const ValueKey('chart 3')));
      await settle(tester);
      expect(t.scaffold(tester).title, 'EEE');
    });
  });

  testWidgets('phone: the charts share the screen', (tester) async {
    for (final (text, n) in [('r1,1', 2), ('c1,1', 2), ('r1,2', 3)]) {
      t = SplitTester()..save(text, five);
      await t.open(tester, null, size: phone);
      expect(find.byType(TradingChart), findsNWidgets(n), reason: text);
      expect(find.byKey(const ValueKey('chart 1')), findsNothing);
      expect(t.source.live, hasLength(n), reason: 'all have live prices');
      expect(t.titles(tester), five.take(n));
      await t.press(tester, 1);
      expect(t.scaffold(tester).title, 'BBB');
      final max = find.byKey(const ValueKey('maximize'));
      expect(tester.getSize(max).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(max).height, greaterThanOrEqualTo(28));
      await tester.tap(max);
      await settle(tester);
      expect(find.byType(TradingChart), findsOneWidget);
      expect(t.titles(tester), ['BBB']);
      await tester.tap(max);
      await settle(tester);
      expect(find.byType(TradingChart), findsNWidgets(n));
      expect(tester.takeException(), isNull);
    }
  },
      variant: const TargetPlatformVariant(
          {TargetPlatform.iOS, TargetPlatform.android}));

  testDesktop('the app puts its own things over each chart', (tester) async {
    t.save('c1,1', five);
    final pressed = <(String?, TradingChartController)>[];
    await t.open(tester, null,
        chartOverlay: (context, c, symbol) => Stack(children: [
              Positioned(
                  left: 0,
                  bottom: 0,
                  child: UiButton(
                      label: 'Buy ${symbol?.id}',
                      showLabel: true,
                      onTap: () => pressed.add((symbol?.id, c)))),
              const Align(
                  alignment: Alignment.bottomRight,
                  child: SizedBox(key: ValueKey('corner'), width: 9, height: 9))
            ]));
    // Clear of the axes.
    final chart = tester.getRect(find.byType(TradingChart).first);
    expect(
        tester.getRect(find.byKey(const ValueKey('corner')).first).bottomRight,
        TradingChart.axisInsets.deflateRect(chart).bottomRight);
    final view = t.chart(tester, 1).viewport.value;
    await tester.tap(button('Buy BBB'));
    await settle(tester);
    expect(pressed, [('BBB', t.chart(tester, 1))]);
    expect(t.scaffold(tester).title, 'BBB', reason: 'its chart is active now');
    expect(t.chart(tester, 1).viewport.value, view);
    // Where it is empty the chart gets the touches.
    await tester.dragFrom(t.middle(tester, 1), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(t.chart(tester, 1).viewport.value, isNot(view));
  });

  testDesktop('the app puts its own items in the menu of a drawing',
      (tester) async {
    t.save('c1,1', five);
    final chosen = <(String?, TradingChartController, String)>[];
    await t.open(tester, null,
        drawingMenu: (context, c, symbol, d) => [
              UiMenuItem('My tool',
                  onTap: () => chosen.add((symbol?.id, c, d.id)))
            ]);
    final c = t.chart(tester, 1), at = t.middle(tester, 1);
    c.startDrawing('horizontalLine');
    await tester.tapAt(at);
    await settle(tester);
    final id = c.selectedDrawing!;
    // By a right click, and from the three dots of the style bar.
    await tester.tapAt(at,
        buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(tester.widget<UiRow>(find.byType(UiRow).first).label, 'My tool');
    await tester.tap(find.text('My tool'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(DrawingStyleBar), matching: button('More')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My tool'));
    await tester.pumpAndSettle();
    expect(chosen, [('BBB', c, id), ('BBB', c, id)]);
  });

  testDesktop('the menu of a chart, with the items of the app', (tester) async {
    t.save('c1,1', five);
    final chosen = <(String?, double?)>[];
    await t.open(tester, null,
        chartMenu: (context, c, symbol, price) => [
              UiMenuItem('My item',
                  onTap: () => chosen.add((symbol?.id, price)))
            ]);
    final c = t.chart(tester, 1), at = t.middle(tester, 1);
    await tester.tapAt(at,
        buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(tester.widget<UiRow>(find.byType(UiRow).first).label, 'My item');
    await tester.tap(find.text('My item'));
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(find.byType(TradingChart).at(1)).dy;
    expect(chosen, [('BBB', c.yToPrice(at.dy - top))]);
    expect(chosen.single.$2, isNotNull);
  });

  testDesktop('the menu of an indicator, with the items of the app',
      (tester) async {
    t.save('c1,1', five);
    final chosen = <(String?, String)>[];
    final edited = <String>[];
    await t.open(tester, null,
        onIndicatorEdit: (i) => i is Rsi ? () => edited.add(i.id) : null,
        indicatorMenu: (context, c, symbol, i) => [
              UiMenuItem('My tool', onTap: () => chosen.add((symbol?.id, i.id)))
            ]);
    final c = t.chart(tester, 1), rsi = Rsi(3);
    c.addIndicator(rsi);
    await settle(tester);
    final title = find.text(rsi.title);
    await tester.tap(find.text('{ }'));
    expect(edited, [rsi.id]);
    List<String> menu() => [
          for (final r in tester.widgetList<UiRow>(find.descendant(
              of: find.byType(UiMenu), matching: find.byType(UiRow))))
            r.label
        ];
    Future<void> choose(String what) async {
      await tester.tap(find.text(what));
      await tester.pumpAndSettle();
    }

    await tester.tapAt(tester.getCenter(title),
        buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(menu(), [
      'My tool',
      'Object tree',
      'Lock scale',
      'Hide',
      'Delete',
      'Settings',
    ]);
    await choose('My tool');
    expect(chosen, [('BBB', rsi.id)]);

    // A finger holds the title.
    for (final (what, done) in [
      ('Lock scale', () => c.panes.paneOf(rsi.id)!.scale.locked),
      ('Unlock scale', () => !c.panes.paneOf(rsi.id)!.scale.locked),
      ('Hide', () => c.panes.paneOf(rsi.id)!.hidden.contains(rsi.id)),
      ('Show', () => c.panes.paneOf(rsi.id)!.hidden.isEmpty),
      ('Delete', () => c.indexOfIndicator(rsi.id) < 0),
    ]) {
      await tester.longPress(title);
      await tester.pumpAndSettle();
      await choose(what);
      expect(done(), isTrue, reason: what);
    }
    expect(c.crosshair.value, isNull);
  });

  testWidgets('a drawer under the watchlist: drag, scroll, saved',
      (tester) async {
    final drawer = ListView(children: [
      for (var i = 0; i < 40; i++) SizedBox(height: 30, child: Text('event $i'))
    ]);
    const footer = SizedBox(key: ValueKey('footer'), height: 50);
    final bar = find.byKey(const ValueKey('drawer bar'));
    double height() => tester.getSize(find.byWidget(drawer)).height;
    Future<void> open() =>
        t.open(tester, null, watchlistDrawer: drawer, watchlistFooter: footer);
    await open();
    expect(height(), 200);
    expect(tester.getRect(find.byWidget(drawer)).bottom,
        tester.getRect(find.byKey(const ValueKey('footer'))).top);

    await tester.drag(bar, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(height(), 300);
    await tester.drag(find.byWidget(drawer), const Offset(0, -90));
    await tester.pumpAndSettle();
    expect(find.text('event 0'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    t.source = live();
    await open();
    expect(height(), 300);

    // Never over the whole list, and never away.
    await tester.drag(bar, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WatchlistPanel)).height, 120);
    await tester.drag(bar, const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(height(), 0);
    expect(bar.hitTestable(), findsOneWidget);
    await tester.tap(bar);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(bar);
    await tester.pumpAndSettle();
    expect(height(), 200);

    // A phone on its side.
    await t.open(tester, null,
        size: const Size(740, 200),
        watchlistDrawer: drawer,
        watchlistFooter: footer);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the app puts its own things under the watchlist',
      (tester) async {
    var taps = 0;
    for (final size in [wide, phone]) {
      await t.open(tester, null,
          size: size,
          watchlistFooter:
              UiButton(label: 'Broker', showLabel: true, onTap: () => taps++));
      if (size == phone) {
        await tester.tap(button('Instruments'));
        await tester.pumpAndSettle();
      }
      final list = tester.getRect(find.byType(WatchlistPanel));
      final own = tester.getRect(button('Broker'));
      expect(own.top, greaterThanOrEqualTo(list.bottom));
      expect(own.left, lessThan(list.center.dx));
      expect(list.height, greaterThan(200));
      await tester.tap(button('Broker'));
      await tester.pumpAndSettle();
    }
    expect(taps, 2);
  });

  testWidgets('phone: another chart takes the crosshair away', (tester) async {
    t.save('r1,1', five);
    await t.open(tester, null, size: phone);
    await tester.longPressAt(t.middle(tester, 0));
    await tester.pump();
    expect(t.chart(tester, 0).crosshair.value, isNotNull);
    await t.press(tester, 1);
    expect(t.chart(tester, 0).crosshair.value, isNull);
    expect(t.chart(tester, 1).crosshair.value, isNull);
  });

  testWidgets('phone: a finger can drag the line between two charts',
      (tester) async {
    t.save('r1,1', ['AAA', 'BBB']);
    await t.open(tester, null, size: phone);
    final chart = find.byType(TradingChart).first;
    final before = tester.getRect(chart);
    // Beside the line, as fingers are.
    await tester.dragFrom(
        before.bottomCenter - const Offset(0, 7), const Offset(0, 100));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getRect(chart).height, closeTo(before.height + 100, 25));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testDesktop('a narrow window: 4 charts take turns, with a button for each',
      (tester) async {
    t.save('r2,2', ['AAA', 'BBB', 'CCC', 'DDD']);
    await t.open(tester, null, size: phone);
    expect(find.byType(TradingChart), findsOneWidget);
    expect(find.byKey(const ValueKey('maximize')), findsNothing);
    expect(find.text('3 CCC'), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('chart 3'))).height,
        greaterThanOrEqualTo(43));
    final c = t.controllerOf(tester);
    await tester.tap(find.byKey(const ValueKey('chart 3')));
    await settle(tester);
    expect(t.scaffold(tester).title, 'CCC');
    expect(t.source.live, hasLength(2), reason: 'loaded when first shown');
    // Back: at once, with its bars.
    final asked = t.source.calls.length;
    await tester.tap(find.byKey(const ValueKey('chart 1')));
    await tester.pump();
    expect(t.controllerOf(tester), same(c));
    expect(c.bars.length, greaterThan(0));
    expect(t.source.calls, hasLength(asked));
  });

  testWidgets('phones and tablets: 3 charts at most', (tester) async {
    for (final size in [wide, phone]) {
      t = SplitTester()..save('c1,1', five);
      await t.open(tester, null, size: size);
      await t.layout(tester, 'c1,1,1');
      expect(t.scaffold(tester).title, 'AAA');
      await tester.pump(const Duration(milliseconds: 500));
      expect(t.state().layout.text, 'c1,1,1');
      for (final text in ['r2,2', 'r2,3']) {
        await t.layout(tester, text);
        expect(find.textContaining('browser on a computer'), findsOneWidget);
        await tester.tap(button('OK'));
        await tester.pumpAndSettle();
        expect(find.textContaining('browser on a computer'), findsNothing);
        await tester.tap(button('Close').last);
        await tester.pumpAndSettle();
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(t.state().layout.text, 'c1,1,1');
    }
  },
      variant: const TargetPlatformVariant(
          {TargetPlatform.iOS, TargetPlatform.android}));

  testWidgets('5 charts saved on a computer, opened on a tablet',
      (tester) async {
    t.save('r2,3', five, active: 1);
    await t.open(tester, null);
    expect(t.titles(tester), ['AAA', 'BBB', 'CCC']);
    expect(t.scaffold(tester).title, 'BBB');
    expect(t.source.live, hasLength(3));
    t.chart(tester, 0).addIndicator(Rsi(14));
    await tester.pump(const Duration(milliseconds: 500));
    expect([for (final c in t.state().charts) c.symbol], five,
        reason: 'the others are kept');
    expect(t.state().layout.text, 'r2,3', reason: 'for the computer');
    expect(t.state().active, 1);
    await t.layout(tester, 'c1,1');
    await tester.pump(const Duration(milliseconds: 500));
    expect(t.state().layout.text, 'c1,1');
    t.storage = MemoryStorage();
    await t.open(tester, 'r2,3', symbol: 'BBB');
    expect(find.byType(TradingChart), findsNWidgets(3));
  });

  testDesktop('wide, phone and wide again', (tester) async {
    t.save('c1,1', ['AAA', 'BBB']);
    await t.open(tester, null);
    final a = t.chart(tester, 0), b = t.chart(tester, 1);
    a.viewport.value = const ChartViewport(rightIndex: 60);
    final asked = t.source.calls.length;
    tester.view.physicalSize = phone;
    await settle(tester);
    expect([t.chart(tester, 0), t.chart(tester, 1)], [same(a), same(b)]);
    tester.view.physicalSize = wide;
    await settle(tester);
    expect([t.chart(tester, 0), t.chart(tester, 1)], [same(a), same(b)]);
    expect(a.viewport.value.rightIndex, 60);
    expect(t.source.calls, hasLength(asked));
    expect(tester.takeException(), isNull);
  });

  testDesktop('keys go to the active chart', (tester) async {
    t.save('c1,1', ['AAA', 'BBB']);
    await t.open(tester, null);
    for (final i in [0, 1]) {
      t.chart(tester, i).addDrawing(line);
    }
    await tester.tap(find.text('BBB  1m'));
    await settle(tester);
    expect(t.scaffold(tester).title, 'BBB');
    t.chart(tester, 0).select('x');
    t.chart(tester, 1).select('x');
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    expect(t.drawn(tester, 0), ['x']);
    expect(t.drawn(tester, 1), isEmpty);
    // Typing opens the search for it.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('symbol CCC')));
    await tester.pumpAndSettle();
    expect(t.titles(tester), ['AAA', 'CCC']);
  });

  testDesktop('small windows and big letters', (tester) async {
    for (final (text, size, scale) in const [
      ('r1,1,1,1,1', Size(400, 300), 2.0),
      ('r1,1,1,1,1', Size(700, 200), 2.0),
      ('r1,1,1,1,1', Size(700, 110), 1.0),
      ('c1,1,1,1,1', Size(600, 300), 2.0),
      ('c1,4', Size(620, 260), 3.0),
    ]) {
      t = SplitTester()
        ..source = (TestSource(ids: five)..barsError = 'no')
        ..save(text, five);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await t.open(tester, null, size: size);
      expect(tester.takeException(), isNull, reason: '$text $size $scale');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testDesktop('another source', (tester) async {
    t.save('c1,1', ['AAA', 'BBB']);
    await t.open(tester, null);
    t.chart(tester, 1).addIndicator(Rsi(14));
    final old = t.source;
    t.rebuild(() => t.source = live(['BBB', 'ZZZ']));
    await settle(tester);
    expect(old.live.where((l) => l.$2.hasListener), isEmpty);
    expect(t.titles(tester), ['BBB', 'BBB']);
    expect(t.chart(tester, 1).indicatorCount, 2);
    expect(t.errors, isEmpty);
  });

  testDesktop('back from the background: all charts fill up', (tester) async {
    t.save('c1,1', ['AAA', 'BBB']);
    await t.open(tester, null);
    final asked = t.source.calls.length;
    for (final s in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(tester);
    expect(t.source.calls, hasLength(asked + 2));
  });

  testDesktop('goldens', (tester) async {
    for (final (name, size) in [('wide', wide), ('phone', phone)]) {
      t = SplitTester()..save('r1,2', ['AAA', 'BBB', 'CCC'], active: 1);
      await t.open(tester, null, size: size);
      await tester.pump(const Duration(seconds: 1));
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/split_$name.png'));
    }
  });
}

final class _Mine extends DrawingTool {
  const _Mine();
  @override
  String get type => 'mine';
  @override
  int get anchorCount => 1;
  @override
  List<Shape> build(Drawing d, PaneSpace s) => const [];
}
