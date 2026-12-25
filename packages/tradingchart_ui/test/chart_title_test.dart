import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/chart_parts.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';
import 'terminal_helpers.dart';

void main() {
  Future<void> open(WidgetTester tester, String? layout,
      {Size size = wide}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(RouteSettings s, WidgetBuilder b) =>
          PageRouteBuilder<T>(settings: s, pageBuilder: (c, _, __) => b(c)),
      home: TradingTerminal(
        source: live()
          ..symbols = [
            SymbolInfo(id: 'AAA', name: 'AAA · LONG', exchange: 'Exchange One'),
            SymbolInfo(id: 'BBB'),
          ],
        storage: MemoryStorage(),
        initialSymbol: 'AAA',
        initialTimeframe: Timeframe.minutes(1),
        initialLayout: layout == null ? null : ChartLayout.parse(layout),
        watchlistMark: (s) =>
            s.id == 'AAA' ? (name: 'AAA', mark: const SizedBox()) : null,
        exchangeLogoBuilder: (s) =>
            s.id == 'AAA' ? const SizedBox(key: Key('exchange')) : null,
        clock: () => DateTime.utc(2026, 12, 1, 3, 20),
      ),
    ));
    await settle(tester);
  }

  for (final size in const [wide, phone]) {
    testWidgets('one chart says what it shows, ${size.width} wide',
        (tester) async {
      await open(tester, null, size: size);
      final title = find.byType(ChartTitle);
      expect(
          find.descendant(
              of: title, matching: find.text('AAA · 1m · Exchange One')),
          findsOneWidget);
      expect(
          find.descendant(
              of: title, matching: find.byKey(const Key('exchange'))),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testDesktop('several charts say it in their headers', (tester) async {
    await open(tester, 'c1,1');
    expect(find.byType(ChartTitle), findsNothing);
    expect(find.text('AAA  1m  Exchange One'), findsWidgets);
  });
}
