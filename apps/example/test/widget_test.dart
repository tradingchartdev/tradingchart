import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';
import 'package:tradingchart_example/feed.dart';
import 'package:tradingchart_example/main.dart';

void main() {
  testWidgets('example runs with live ticks', (tester) async {
    await tester.pumpWidget(ExampleApp(feed: FakeFeed()));
    await tester.pump();
    expect(find.byType(TradingChart), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Template JSON'));
    await tester.pump();
    // not pumpAndSettle: the feed timer never settles
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('"type": "template"'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // cancels the feed
  });

  test('mergeTick updates the open bar and starts new ones', () {
    const last = Bar(time: 60000, open: 1, high: 2, low: 1, close: 1.5);
    expect(
      mergeTick(last, 90000, 3, 60000),
      const Bar(time: 60000, open: 1, high: 3, low: 1, close: 3, volume: 1),
    );
    expect(mergeTick(last, 30000, 0.5, 60000).time, 60000); // late tick
    expect(
      mergeTick(last, 125000, 4, 60000),
      const Bar(time: 120000, open: 4, high: 4, low: 4, close: 4, volume: 1),
    );
  });

  testWidgets('menus switch chart type and price scale', (tester) async {
    await tester.pumpWidget(ExampleApp(feed: FakeFeed()));
    await tester.pump();
    await tester.tap(find.byTooltip('Chart type'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('line'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byTooltip('Price scale'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('log'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byTooltip('Indicators'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('SMA 50'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(10, 10)); // closes the Indicators menu
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byTooltip('Draw'));
    await tester.pump(const Duration(milliseconds: 500));
    for (final type in DrawingToolRegistry.standard().types) {
      expect(find.text(type), findsOneWidget);
    }
    await tester.tap(find.text('trendLine'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox()); // cancels the feed
  });
}
