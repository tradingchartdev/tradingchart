import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

Drawing line(String id) => Drawing(
    id: id,
    tool: 'trendLine',
    anchors: const [(time: 0.0, price: 1.0), (time: 60000.0, price: 2.0)]);

void main() {
  testWidgets('callbacks fire on committed edits and on selection',
      (tester) async {
    final c = TradingChartController()..setBars(sampleBars(500));
    final sets = <DrawingSet>[];
    final selections = <String?>[];
    await tester.pumpWidget(host(TradingChart(
        controller: c,
        onDrawingsChanged: sets.add,
        onSelectionChanged: selections.add)));
    c.setDrawings(DrawingSet([line('a')]));
    expect(sets, isEmpty);
    c.addDrawing(line('b'));
    expect(sets.single.byId('b'), isNotNull);
    c.beginDrag();
    c.dragDrawing(line('b').copyWith(z: 3));
    expect(sets.length, 1);
    c.endDrag();
    expect(sets.length, 2);
    c.select('b');
    c.select(null);
    expect(selections, ['b', null]);
  });

  testWidgets('a new controller takes the callbacks over', (tester) async {
    final a = TradingChartController()..setBars(sampleBars(500));
    final b = TradingChartController()..setBars(sampleBars(500));
    final sets = <DrawingSet>[];
    await tester.pumpWidget(
        host(TradingChart(controller: a, onDrawingsChanged: sets.add)));
    await tester.pumpWidget(
        host(TradingChart(controller: b, onDrawingsChanged: sets.add)));
    a.addDrawing(line('x'));
    expect(sets, isEmpty);
    b.addDrawing(line('y'));
    expect(sets.length, 1);
  });
}
