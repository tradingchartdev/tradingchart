import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

void main() {
  late TradingChartController c;
  late List<int> picked;
  final bars = sampleBars(500);

  Future<void> show(WidgetTester tester,
      {bool picking = true, void Function(Offset, String?)? onMenu}) async {
    picked = [];
    await tester.pumpWidget(host(TradingChart(
        controller: c,
        onPickBar: picking ? picked.add : null,
        onContextMenu: onMenu)));
  }

  setUp(() {
    c = TradingChartController(volume: false)..setBars(bars);
    addTearDown(c.dispose);
  });

  double xOf(int i) => c.viewport.value.indexToX(i.toDouble(), 736);

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('a $kind press picks the bar under it', (tester) async {
      c.addIndicator(Osc());
      await show(tester);
      await tester.tapAt(Offset(xOf(450), 100), kind: kind);
      expect(picked, [bars[450].time]);
      // In the indicator's pane, right of the last bar, and twice quickly.
      await tester.tapAt(Offset(xOf(440), 350), kind: kind);
      await tester.tapAt(Offset(xOf(502), 100), kind: kind);
      await tester.tapAt(Offset(xOf(502), 100), kind: kind);
      expect(picked.skip(1), [bars[440].time, bars[499].time, bars[499].time]);
      expect(c.viewport.value.rightIndex, 504);
    });
  }

  testWidgets('pan, pinch, long press, axes, dividers and right click do not',
      (tester) async {
    c.addIndicator(Osc());
    var menus = 0;
    await show(tester, onMenu: (_, __) => menus++);
    await tester.dragFrom(const Offset(400, 100), const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(c.viewport.value.rightIndex, lessThan(504), reason: 'it pans');

    final a = await tester.startGesture(const Offset(300, 100), pointer: 11);
    final b = await tester.startGesture(const Offset(400, 100), pointer: 12);
    await b.moveTo(const Offset(500, 100));
    await a.up();
    await b.up();
    expect(c.viewport.value.barSpacing, greaterThan(8), reason: 'it zooms');

    final long = await tester.startGesture(const Offset(300, 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.crosshair.value, isNotNull);
    await long.up();

    await tester.tapAt(const Offset(770, 100));
    await tester.tapAt(const Offset(300, 390));
    final weights = [for (final p in c.panes.panes) p.weight];
    final divider = tester.getSize(find.byType(TradingChart)).height;
    expect(divider, 400);
    for (var y = 200.0; y < 370; y += 2) {
      await tester.dragFrom(Offset(300, y), const Offset(0, 40),
          kind: PointerDeviceKind.mouse);
      if (c.panes.panes.first.weight != weights.first) break;
    }
    expect(c.panes.panes.first.weight, isNot(weights.first));
    await tester.tapAt(const Offset(300, 100),
        kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
    expect(menus, 1);
    expect(picked, isEmpty);
  });

  testWidgets('nothing is drawn or selected', (tester) async {
    const at = Offset(400, 100);
    await show(tester);
    c.setDrawings(DrawingSet([
      Drawing(
          id: 'd',
          tool: 'horizontalLine',
          anchors: [anchorAt(c, at)],
          style: const DrawingStyle()),
    ]));
    await tester.pump();
    await tester.tapAt(at);
    expect(picked, hasLength(1));
    expect(c.selectedDrawing, null);
    c.startDrawing('horizontalLine');
    await tester.tapAt(const Offset(300, 200));
    expect(picked, hasLength(2));
    expect(c.drawings.value.drawings.length, 1);
    c.cancelDrawing();

    await show(tester, picking: false);
    await tester.pump(const Duration(seconds: 1));
    await tester.tapAt(at);
    expect(c.selectedDrawing, 'd', reason: 'as always without onPickBar');
  });

  testWidgets('without bars nothing is picked', (tester) async {
    c.setBars([]);
    await show(tester);
    await tester.tapAt(const Offset(300, 100));
    expect(picked, isEmpty);
    expect(tester.takeException(), null);
  });
}
