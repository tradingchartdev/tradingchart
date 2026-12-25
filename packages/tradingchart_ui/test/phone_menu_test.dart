import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/panel.dart';

import 'helpers.dart';
import 'split_helpers.dart';

void main() {
  for (final (label, last) in [
    ('More', 'Object tree'),
    ('Chart type', 'Baseline')
  ]) {
    testWidgets('$label on a phone: half the screen, scrolls, has a cross',
        (tester) async {
      final t = SplitTester();
      await t.open(tester, null, symbol: 'AAA', size: phone);
      Future<void> open() async {
        await tester.tap(button(label));
        await tester.pumpAndSettle();
      }

      await open();
      final menu = find.byType(UiMenu);
      expect(tester.getRect(menu).top, greaterThan(phone.height * 0.45));

      await tester.scrollUntilVisible(find.text(last), 80,
          scrollable:
              find.descendant(of: menu, matching: find.byType(Scrollable)));
      expect(find.text(last).hitTestable(), findsOneWidget);

      await tester.tap(button('Close').last);
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
