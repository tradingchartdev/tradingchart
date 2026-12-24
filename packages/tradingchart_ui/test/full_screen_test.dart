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

  testDesktop('a double click on the chart, and three ways back',
      (tester) async {
    await t.open(tester, null, symbol: 'AAA');
    final before = tester.getRect(find.byType(TradingChart));
    final c = t.chart(tester, 0);
    for (final back in [
      () => twice(tester, empty(tester, 0)),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.tap(button('Leave full screen')),
    ]) {
      await twice(tester, empty(tester, 0));
      expect(c.maximizedPane, PaneLayout.mainId);
      expect(tester.getRect(find.byType(TradingChart)), Offset.zero & wide);
      expect(find.byType(DrawingToolbar), findsNothing);
      await back();
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.maximizedPane, isNull);
      expect(tester.getRect(find.byType(TradingChart)), before);
      expect(button('Leave full screen'), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testDesktop("an indicator's pane, of one of two charts", (tester) async {
    await t.open(tester, 'c1,1', symbol: 'AAA');
    final c = t.chart(tester, 1)..addIndicator(Rsi(14));
    await tester.pump();
    final box = tester.getRect(find.byType(TradingChart).at(1));
    final id = c.panes.panes.last.id;
    await twice(tester, Offset(box.right - 70, box.bottom - 30));
    expect(c.maximizedPane, id);
    expect(tester.getRect(find.byType(TradingChart)), Offset.zero & wide);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(TradingChart), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a double tap on a phone', (tester) async {
    await t.open(tester, null, symbol: 'AAA', size: phone);
    await twice(tester, empty(tester, 0));
    expect(tester.getRect(find.byType(TradingChart)), Offset.zero & phone);
    expect(find.byType(ChartBottomBar), findsNothing);
    await tester.binding.handlePopRoute(); // the back button
    await tester.pump();
    expect(find.byType(ChartBottomBar), findsOneWidget);
  });
}
