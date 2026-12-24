import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';

void main() {
  late SplitTester t;
  setUp(() => t = SplitTester());

  Future<void> twice(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(at);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// A place at the right of chart [i] where no bars are.
  Offset empty(WidgetTester tester, int i) =>
      tester.getRect(find.byType(TradingChart).at(i)).topRight +
      const Offset(-70, 60);

  /// The button in the corner of pane [i].
  Finder corner([int i = 0]) => find.byType(LegendCorners).at(i);

  testDesktop('a double click hides the other panes, the tools stay',
      (tester) async {
    await t.open(tester, null, symbol: 'AAA');
    final c = t.chart(tester, 0);
    await twice(tester, empty(tester, 0));
    expect(c.maximizedPane, isNull, reason: 'there is only one');
    c.addIndicator(Rsi(14));
    await tester.pump();
    final box = tester.getRect(find.byType(TradingChart));
    final rsi = Offset(box.right - 70, box.bottom - 30);
    for (final (at, pane) in [
      (empty(tester, 0), PaneLayout.mainId),
      (rsi, c.panes.panes.last.id),
    ]) {
      await twice(tester, at);
      expect(c.maximizedPane, pane);
      expect(c.fullScreen, isFalse);
      expect(tester.getRect(find.byType(TradingChart)), box);
      expect(find.byType(DrawingToolbar), findsOneWidget);
      expect(corner(), findsOneWidget);
      await twice(tester, at);
      expect(c.maximizedPane, isNull);
    }
    expect(tester.takeException(), isNull);
  });

  testDesktop('the button in the corner, and three ways back', (tester) async {
    await t.open(tester, null, symbol: 'AAA');
    final before = tester.getRect(find.byType(TradingChart));
    for (final back in [
      () => twice(tester, empty(tester, 0)),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.tap(corner()),
    ]) {
      await tester.tap(corner());
      await tester.pump();
      expect(tester.getRect(find.byType(TradingChart)), Offset.zero & wide);
      expect(find.byType(DrawingToolbar), findsNothing);
      await tester.pump(const Duration(milliseconds: 400));
      await back();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.getRect(find.byType(TradingChart)), before);
    }
    expect(tester.takeException(), isNull);
  });

  testDesktop("an indicator's pane, of one of two charts", (tester) async {
    await t.open(tester, 'c1,1', symbol: 'AAA');
    final c = t.chart(tester, 1)..addIndicator(Rsi(14));
    await tester.pump();
    await tester.tap(corner(2));
    await tester.pump();
    expect(c.maximizedPane, c.panes.panes.last.id);
    expect(tester.getRect(find.byType(TradingChart)), Offset.zero & wide);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(TradingChart), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('full screen on a phone', (tester) async {
    await t.open(tester, null, symbol: 'AAA', size: phone);
    await tester.tap(corner());
    await tester.pump();
    expect(tester.getRect(find.byType(TradingChart)), Offset.zero & phone);
    expect(find.byType(ChartBottomBar), findsNothing);
    await tester.binding.handlePopRoute(); // the back button
    await tester.pump();
    expect(find.byType(ChartBottomBar), findsOneWidget);
  });
}
