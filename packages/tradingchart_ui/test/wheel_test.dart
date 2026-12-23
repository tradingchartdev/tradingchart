import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';

void main() {
  var items = ['a', 'b', 'c', 'd', 'e'];
  var at = 1, taps = 0;
  final picked = <String>[];
  late StateSetter update;
  setUp(() {
    items = ['a', 'b', 'c', 'd', 'e'];
    at = 1;
    taps = 0;
    picked.clear();
  });

  Future<void> pump(WidgetTester tester) => pumpUi(tester, Center(
        child: StatefulBuilder(builder: (context, set) {
          update = set;
          return UiButton(
              label: 'Pick',
              onTap: () => taps++,
              child: UiWheel.labels(
                  labels: items,
                  index: at,
                  onPicked: (i) => set(() {
                        at = i;
                        picked.add(items[i]);
                      })));
        }),
      ));

  double fromCentre(WidgetTester tester, String s) =>
      (tester.getCenter(find.text(s)).dy -
              tester.getCenter(find.byType(UiWheel)).dy)
          .abs();

  testWidgets('a drag picks once, when it stops', (tester) async {
    await pump(tester);
    expect(fromCentre(tester, 'b'), lessThan(1));
    final g = await tester.startGesture(tester.getCenter(find.byType(UiWheel)));
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(0, -9));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(picked, isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
    await g.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(picked, hasLength(1));
    expect(picked.single, isIn(['c', 'd', 'e']));
    expect(fromCentre(tester, picked.single), lessThan(1));
    expect(taps, 0);
  });

  testWidgets('a tap is the button\'s', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(UiWheel));
    await tester.pumpAndSettle();
    expect((taps, picked.length), (1, 0));
  });

  testWidgets('the mouse wheel turns it', (tester) async {
    await pump(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(tester.getCenter(find.byType(UiWheel)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 24)));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(picked, ['c']);
    // However far a mouse says that one click goes.
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(picked, ['c', 'd']);
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -100)));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(picked, ['c', 'd', 'c']);
  });

  testWidgets('follows what is chosen elsewhere, without picking',
      (tester) async {
    await pump(tester);
    update(() => at = 4);
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(fromCentre(tester, 'e'), lessThan(1));
    // One less before it: the same one stays.
    update(() {
      items = ['b', 'c', 'd', 'e'];
      at = 3;
    });
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(fromCentre(tester, 'e'), lessThan(1));
    update(() {
      items = ['e'];
      at = 0;
    });
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(fromCentre(tester, 'e'), lessThan(1));
    expect(picked, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('going away in the middle of a turn', (tester) async {
    await pump(tester);
    await tester.drag(find.byType(UiWheel), const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(picked, isEmpty);
  });
}
