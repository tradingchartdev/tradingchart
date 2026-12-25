import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';
import 'terminal_helpers.dart';

void main() {
  late SymbolOpener opener;
  late TestSource source;
  setUp(() {
    opener = SymbolOpener();
    source = TestSource(timeframesText: ['1', '15'], data: (id, t) => run(50));
  });
  tearDown(() => opener.dispose());

  Future<void> show(WidgetTester tester, {ChartLayout? layout}) async {
    await pumpUi(
        tester,
        TradingTerminal(
            source: source,
            opener: opener,
            initialSymbol: 'AAA',
            initialTimeframe: Timeframe.minutes(1),
            initialLayout: layout));
    await settle(tester);
  }

  (String, String) last() => (source.calls.last.id, source.calls.last.t.text);

  testDesktop('shows a symbol, again and again', (tester) async {
    await show(tester);
    opener.open('BBB', timeframe: Timeframe.minutes(15));
    await settle(tester);
    expect(last(), ('BBB', '15'));
    opener.open('CCC'); // the bars stay
    await settle(tester);
    expect(last(), ('CCC', '15'));
    opener.open('BBB', timeframe: Timeframe.minutes(15));
    await settle(tester);
    expect(last(), ('BBB', '15'));
    final asked = source.calls.length;
    opener
      ..open('ZZZ') // the source does not know it
      ..open('BBB', timeframe: Timeframe.seconds(7)); // nor these bars
    await settle(tester);
    expect(source.calls, hasLength(asked));
    expect(tester.takeException(), isNull);
  });

  testDesktop('a wish from before it is there', (tester) async {
    opener.open('CCC', timeframe: Timeframe.minutes(15));
    await show(tester);
    expect(last(), ('CCC', '15'));
    // Only once: another terminal opens as usual.
    await tester.pumpWidget(const SizedBox());
    await show(tester);
    expect(last(), ('AAA', '1'));
  });

  testDesktop('a chart that has it already is only made active',
      (tester) async {
    await show(tester, layout: ChartLayout.menu[2]!.first);
    opener.open('BBB');
    await settle(tester);
    final asked = source.calls.length;
    opener.open('AAA'); // the other one still shows it
    await settle(tester);
    expect(source.calls, hasLength(asked));
    opener.open('CCC'); // so this goes there, and BBB stays
    await settle(tester);
    opener.open('BBB');
    await settle(tester);
    expect(source.calls, hasLength(asked + 1));
  });
}
