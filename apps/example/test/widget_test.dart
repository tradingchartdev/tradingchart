import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_example/demo_source.dart';
import 'package:tradingchart_example/main.dart' as app;
import 'package:tradingchart_ui/tradingchart_ui.dart';

void main() {
  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is UiButton && w.label == label);
  TradingChartController chart(WidgetTester tester) =>
      tester.widget<TradingChart>(find.byType(TradingChart).first).controller;
  String title(WidgetTester tester) => tester
      .widget<TradingChartScaffold>(find.byType(TradingChartScaffold))
      .title;

  /// Not pumpAndSettle: the prices never settle.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> start(WidgetTester tester) async {
    app.main();
    await settle(tester);
  }

  testWidgets('starts with live prices', (tester) async {
    await start(tester);
    expect(title(tester), 'AURORA');
    final c = chart(tester);
    final before = c.bars.close(c.bars.length - 1);
    await tester.pump(const Duration(seconds: 1));
    expect(c.bars.close(c.bars.length - 1), isNot(before));
    final other = tester
        .widget<TradingChart>(find.byType(TradingChart).last)
        .controller
        .bars;
    expect(other, isNot(same(c.bars)));
    expect(other.close(other.length - 1), c.bars.close(c.bars.length - 1));
    expect(find.textContaining('%'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox()); // cancels the streams
  });

  testWidgets('search, open, add', (tester) async {
    await start(tester);
    await tester.tap(button('Symbol search'));
    await settle(tester);
    await tester.enterText(find.byType(EditableText), 'falcon');
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('symbol FALCON')));
    await settle(tester);
    expect(title(tester), 'FALCON');
    await tester.tap(button('Add symbol'));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('symbol FALCON')));
    await settle(tester);
    await tester.tap(button('Close').last);
    await settle(tester);
    expect(find.byKey(const ValueKey('watch FALCON')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('watch COMET')));
    await settle(tester);
    expect(title(tester), 'COMET');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('compare', (tester) async {
    await start(tester);
    await tester.tap(button('Compare'));
    await settle(tester);
    await tester.enterText(find.byType(EditableText), 'falcon');
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('symbol FALCON')));
    await settle(tester);
    await tester.tap(button('Close').last);
    await settle(tester);
    final c = chart(tester);
    expect(c.comparison.series.single.id, 'FALCON');
    expect(c.comparedBars('FALCON').length, greaterThan(100));
    expect(c.panes.main.scale.mode, ScaleMode.percent);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('replay', (tester) async {
    await start(tester);
    await tester.tap(button('Replay'));
    await settle(tester);
    final c = chart(tester);
    final box = tester.getRect(find.byType(TradingChart).first);
    await tester.tapAt(Offset(box.left + 40, box.center.dy));
    await settle(tester);
    final shown = c.bars.length;
    expect(c.replayTime, isNotNull);
    expect(shown, lessThan(c.loadedBars.length));
    await tester.tap(button('Step forward'));
    await settle(tester);
    expect(c.bars.length, shown + 1);
    await tester.tap(button('Replay menu')); // little room: a menu
    await settle(tester);
    await tester.tap(find.text('Close replay'));
    await settle(tester);
    expect(c.replayTime, isNull);
    expect(c.bars.length, c.loadedBars.length);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('built timeframes', (tester) async {
    await start(tester);
    await tester.tap(button('1h'));
    await tester.pump(const Duration(seconds: 5));
    final bars = chart(tester).bars;
    expect(bars.length, greaterThan(100));
    for (var i = 0; i < bars.length; i++) {
      expect(bars.time(i) % 3600000, 0);
    }
    await tester.pumpWidget(const SizedBox());
  });

  test('the days go on from the minutes', () async {
    final source = DemoSource(clock: () => DateTime.utc(2026, 12, 22, 10, 30));
    expect(source.symbols, hasLength(40));
    expect(source.categories, hasLength(4));
    for (final s in source.symbols) {
      final minutes = await source.bars(s, source.timeframes[0]);
      final days = await source.bars(s, source.timeframes[1]);
      expect(days.last.close, minutes.last.close);
      expect(days.last.time, DateTime.utc(2026, 12, 22).millisecondsSinceEpoch);
      for (var i = 1; i < days.length; i++) {
        expect(days[i].time - days[i - 1].time, 86400000);
        expect(days[i].low, greaterThan(0));
      }
    }
  });
}
